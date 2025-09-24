import 'dart:convert';
import 'dart:async';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../config/api_constants.dart';

class AIFareService {
  static const String baseUrl = ApiConstants.baseUrl;

  // Smart fare prediction with multiple factors
  static Future<Map<String, dynamic>> predictSmartFare({
    required LatLng pickup,
    required LatLng dropoff,
    required DateTime rideTime,
    Map<String, dynamic>? additionalFactors,
    Map<String, dynamic>? routeInfoOverride,
  }) async {
    try {
      // Calculate basic route info or use override from selected route
      final routeInfo =
          routeInfoOverride ?? await _calculateRouteInfo(pickup, dropoff);

      // Get real-time factors
      final trafficLevel = await _getTrafficLevel(pickup, dropoff);
      final demandLevel = await _getDemandLevel(pickup, dropoff, rideTime);
      final weatherImpact = await _getWeatherImpact(pickup, dropoff);
      final timeMultiplier = _calculateTimeMultiplier(rideTime);

      // Calculate AI-enhanced fare
      final baseFare = _calculateBaseFare(
        (routeInfo['distance'] as num).toDouble(),
      );
      final aiFare = _applyAIFactors(
        baseFare: baseFare,
        distance: (routeInfo['distance'] as num).toDouble(),
        duration: (routeInfo['duration'] as num).toDouble(),
        trafficLevel: trafficLevel,
        demandLevel: demandLevel,
        weatherImpact: weatherImpact,
        timeMultiplier: timeMultiplier,
        additionalFactors: additionalFactors,
      );

      // Calculate confidence level
      final confidence = _calculateConfidence(
        trafficLevel: trafficLevel,
        demandLevel: demandLevel,
        weatherImpact: weatherImpact,
      );

      return {
        'base_fare': baseFare,
        'ai_fare': aiFare,
        'confidence': confidence,
        'factors': {
          'distance': routeInfo['distance'],
          'duration': routeInfo['duration'],
          'traffic_level': trafficLevel,
          'demand_level': demandLevel,
          'weather_impact': weatherImpact,
          'time_multiplier': timeMultiplier,
          'traffic_impact': _calculateTrafficImpact(baseFare, trafficLevel),
          'demand_impact': _calculateDemandImpact(baseFare, demandLevel),
          'weather_impact_amount': _calculateWeatherImpact(
            baseFare,
            weatherImpact,
          ),
        },
        'route_info': routeInfo,
        'prediction_time': DateTime.now().toIso8601String(),
      };
    } catch (e) {
      print('❌ Error in AI fare prediction: $e');
      // Fallback to basic fare calculation
      return _getFallbackFare(pickup, dropoff);
    }
  }

  // Quick, synchronous estimate shown instantly while network resolves
  static Map<String, dynamic> quickEstimateFare({
    required double distanceKm,
    required DateTime rideTime,
  }) {
    final baseFare = _calculateBaseFare(distanceKm);
    final trafficLevel = _quickTrafficLevel(rideTime.hour);
    final demandLevel = _quickDemandLevel(rideTime.hour, rideTime.weekday);
    final weatherImpact = _quickWeatherImpact(rideTime.month);
    final timeMultiplier = _calculateTimeMultiplier(rideTime);

    final aiFare = _applyAIFactors(
      baseFare: baseFare,
      distance: distanceKm,
      duration: distanceKm * 2, // rough
      trafficLevel: trafficLevel,
      demandLevel: demandLevel,
      weatherImpact: weatherImpact,
      timeMultiplier: timeMultiplier,
    );

    return {
      'base_fare': baseFare,
      'ai_fare': aiFare,
      'confidence': 0.6,
      'factors': {
        'distance': distanceKm,
        'duration': distanceKm * 2,
        'traffic_level': trafficLevel,
        'demand_level': demandLevel,
        'weather_impact': weatherImpact,
        'traffic_impact': _calculateTrafficImpact(baseFare, trafficLevel),
        'demand_impact': _calculateDemandImpact(baseFare, demandLevel),
        'weather_impact_amount': _calculateWeatherImpact(
          baseFare,
          weatherImpact,
        ),
        'time_multiplier': timeMultiplier,
      },
      'route_info': {'distance': distanceKm, 'duration': distanceKm * 2},
      'prediction_time': DateTime.now().toIso8601String(),
    };
  }

  // Expose distance calculator
  static double distanceKm(LatLng a, LatLng b) {
    return _calculateDistance(a, b);
  }

  static double _quickTrafficLevel(int hour) {
    if ((hour >= 7 && hour <= 9) || (hour >= 17 && hour <= 19)) return 0.6;
    if ((hour >= 10 && hour <= 16) || (hour >= 20 && hour <= 22)) return 0.35;
    return 0.15;
  }

  static double _quickDemandLevel(int hour, int weekday) {
    if (weekday == 6 || weekday == 7) {
      if (hour >= 20 || hour <= 2) return 0.75;
      return 0.55;
    }
    if ((hour >= 7 && hour <= 9) || (hour >= 17 && hour <= 19)) return 0.85;
    if (hour >= 12 && hour <= 14) return 0.65;
    return 0.4;
  }

  static double _quickWeatherImpact(int month) {
    // Rainier season → slight increase
    return (month >= 11 || month <= 3) ? 1.1 : 1.0;
  }

  // Calculate basic route information
  static Future<Map<String, dynamic>> _calculateRouteInfo(
    LatLng pickup,
    LatLng dropoff,
  ) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              'https://maps.googleapis.com/maps/api/directions/json?'
              'origin=${pickup.latitude},${pickup.longitude}'
              '&destination=${dropoff.latitude},${dropoff.longitude}'
              '&key=AIzaSyDUAPMhKz0uqqwkVoWTdwpb0U9QSlpYHqE'
              '&departure_time=now'
              '&traffic_model=best_guess',
            ),
          )
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['routes'] != null && data['routes'].isNotEmpty) {
          final route = data['routes'][0];
          final leg = route['legs'][0];

          return {
            'distance': leg['distance']['value'] / 1000, // Convert to km
            'duration': leg['duration']['value'] / 60, // Convert to minutes
            'traffic_duration':
                leg['duration_in_traffic']?['value'] ??
                leg['duration']['value'],
          };
        }
      }
    } on TimeoutException catch (_) {
      print('⏱️ Directions timeout, using fallback route info');
    } catch (e) {
      print('❌ Error calculating route info: $e');
    }

    // Fallback calculation
    return {
      'distance': _calculateDistance(pickup, dropoff),
      'duration': _calculateDistance(pickup, dropoff) * 2, // Rough estimate
      'traffic_duration': _calculateDistance(pickup, dropoff) * 2.5,
    };
  }

  // Get traffic level (0.0 to 1.0)
  static Future<double> _getTrafficLevel(LatLng pickup, LatLng dropoff) async {
    try {
      // This would integrate with real traffic data
      // For now, using a simplified approach
      final hour = DateTime.now().hour;

      // Peak hours have higher traffic
      if ((hour >= 7 && hour <= 9) || (hour >= 17 && hour <= 19)) {
        return 0.7; // High traffic
      } else if ((hour >= 10 && hour <= 16) || (hour >= 20 && hour <= 22)) {
        return 0.4; // Medium traffic
      } else {
        return 0.1; // Low traffic
      }
    } catch (e) {
      return 0.3; // Default medium traffic
    }
  }

  // Get demand level (0.0 to 1.0)
  static Future<double> _getDemandLevel(
    LatLng pickup,
    LatLng dropoff,
    DateTime rideTime,
  ) async {
    try {
      final hour = rideTime.hour;
      final dayOfWeek = rideTime.weekday;

      // Weekend demand
      if (dayOfWeek == 6 || dayOfWeek == 7) {
        if (hour >= 20 || hour <= 2) {
          return 0.8; // High demand (nightlife)
        }
        return 0.6; // Medium demand
      }

      // Weekday demand
      if ((hour >= 7 && hour <= 9) || (hour >= 17 && hour <= 19)) {
        return 0.9; // Very high demand (commute)
      } else if (hour >= 12 && hour <= 14) {
        return 0.7; // High demand (lunch)
      } else {
        return 0.4; // Medium demand
      }
    } catch (e) {
      return 0.5; // Default medium demand
    }
  }

  // Get weather impact multiplier
  static Future<double> _getWeatherImpact(LatLng pickup, LatLng dropoff) async {
    try {
      // This would integrate with weather API
      // For now, using a simplified approach
      final month = DateTime.now().month;

      // Rainy season impact
      if (month >= 11 || month <= 3) {
        return 1.2; // 20% increase due to weather
      } else {
        return 1.0; // No weather impact
      }
    } catch (e) {
      return 1.0; // Default no impact
    }
  }

  // Calculate time-based multiplier
  static double _calculateTimeMultiplier(DateTime rideTime) {
    final hour = rideTime.hour;

    // Late night premium
    if (hour >= 23 || hour <= 5) {
      return 1.3; // 30% premium
    }

    // Peak hours
    if ((hour >= 7 && hour <= 9) || (hour >= 17 && hour <= 19)) {
      return 1.2; // 20% premium
    }

    return 1.0; // Standard rate
  }

  // Calculate base fare
  static double _calculateBaseFare(double distance) {
    const baseRate = 0.8; // Base rate per km (Lebanon market rate)
    const baseFare = 2.0; // Starting fare

    return baseFare + (distance * baseRate);
  }

  // Apply AI factors to calculate final fare
  static double _applyAIFactors({
    required double baseFare,
    required double distance,
    required double duration,
    required double trafficLevel,
    required double demandLevel,
    required double weatherImpact,
    required double timeMultiplier,
    Map<String, dynamic>? additionalFactors,
  }) {
    // Traffic impact (0-15% increase) - More reasonable for Lebanon
    final trafficImpact = baseFare * (trafficLevel * 0.15);

    // Demand impact (0-20% increase) - More reasonable for Lebanon
    final demandImpact = baseFare * (demandLevel * 0.20);

    // Weather impact (0-10% increase) - More reasonable for Lebanon
    final weatherImpactAmount = baseFare * (weatherImpact - 1.0);

    // Time multiplier
    final timeImpact = baseFare * (timeMultiplier - 1.0);

    // Calculate final AI fare
    final aiFare =
        baseFare +
        trafficImpact +
        demandImpact +
        weatherImpactAmount +
        timeImpact;

    // Ensure minimum fare (lower for Lebanon)
    return aiFare < 3.0 ? 3.0 : aiFare;
  }

  // Calculate confidence level (0.0 to 1.0)
  static double _calculateConfidence({
    required double trafficLevel,
    required double demandLevel,
    required double weatherImpact,
  }) {
    // Higher confidence when we have more reliable data
    double confidence = 0.7; // Base confidence

    // Adjust based on data quality
    if (trafficLevel > 0.5) confidence += 0.1;
    if (demandLevel > 0.5) confidence += 0.1;
    if (weatherImpact != 1.0) confidence += 0.1;

    return confidence > 1.0 ? 1.0 : confidence;
  }

  // Calculate individual factor impacts
  static double _calculateTrafficImpact(double baseFare, double trafficLevel) {
    return baseFare * (trafficLevel * 0.15);
  }

  static double _calculateDemandImpact(double baseFare, double demandLevel) {
    return baseFare * (demandLevel * 0.20);
  }

  static double _calculateWeatherImpact(double baseFare, double weatherImpact) {
    return baseFare * (weatherImpact - 1.0);
  }

  // Calculate distance between two points
  static double _calculateDistance(LatLng pickup, LatLng dropoff) {
    const double earthRadius = 6371; // km

    final lat1 = pickup.latitude * (pi / 180);
    final lat2 = dropoff.latitude * (pi / 180);
    final deltaLat = (dropoff.latitude - pickup.latitude) * (pi / 180);
    final deltaLng = (dropoff.longitude - pickup.longitude) * (pi / 180);

    final a =
        sin(deltaLat / 2) * sin(deltaLat / 2) +
        cos(lat1) * cos(lat2) * sin(deltaLng / 2) * sin(deltaLng / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return earthRadius * c;
  }

  // Fallback fare calculation
  static Map<String, dynamic> _getFallbackFare(LatLng pickup, LatLng dropoff) {
    final distance = _calculateDistance(pickup, dropoff);
    final baseFare = _calculateBaseFare(distance);

    return {
      'base_fare': baseFare,
      'ai_fare': baseFare,
      'confidence': 0.5,
      'factors': {
        'distance': distance,
        'duration': distance * 2,
        'traffic_level': 0.3,
        'demand_level': 0.5,
        'weather_impact': 1.0,
        'time_multiplier': 1.0,
        'traffic_impact': 0.0,
        'demand_impact': 0.0,
        'weather_impact_amount': 0.0,
      },
      'route_info': {
        'distance': distance,
        'duration': distance * 2,
        'traffic_duration': distance * 2.5,
      },
      'prediction_time': DateTime.now().toIso8601String(),
    };
  }
}
