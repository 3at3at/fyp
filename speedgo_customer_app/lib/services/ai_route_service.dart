import 'dart:convert';
import 'dart:async';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';

class AIRouteService {
  static const String googleApiKey = 'AIzaSyDUAPMhKz0uqqwkVoWTdwpb0U9QSlpYHqE';

  // Route optimization with multiple options
  static Future<Map<String, dynamic>> getOptimizedRoutes({
    required LatLng pickup,
    required LatLng dropoff,
    required RoutePreference preference,
    Map<String, dynamic>? additionalOptions,
  }) async {
    try {
      // Get multiple route alternatives
      final routes = await _getRouteAlternatives(pickup, dropoff);

      // Analyze each route
      final analyzedRoutes = await _analyzeRoutes(routes, preference);

      // Sort routes by preference
      final sortedRoutes = _sortRoutesByPreference(analyzedRoutes, preference);

      // Get recommended route
      final recommendedRoute = sortedRoutes.first;

      return {
        'routes': sortedRoutes,
        'recommended_route': recommendedRoute,
        'total_routes': sortedRoutes.length,
        'optimization_time': DateTime.now().toIso8601String(),
      };
    } catch (e) {
      print('❌ Error in AI route optimization: $e');
      return _getFallbackRoute(pickup, dropoff);
    }
  }

  // Get multiple route alternatives from Google Directions
  static Future<List<Map<String, dynamic>>> _getRouteAlternatives(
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
              '&alternatives=true'
              '&key=$googleApiKey'
              '&departure_time=now'
              '&traffic_model=best_guess',
            ),
          )
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final routes = <Map<String, dynamic>>[];

        if (data['routes'] != null) {
          for (int i = 0; i < data['routes'].length; i++) {
            final route = data['routes'][i];
            final leg = route['legs'][0];

            routes.add({
              'route_id': 'route_$i',
              'distance':
                  ((leg['distance']['value'] as num?)?.toDouble() ?? 0.0) /
                  1000, // km
              'duration':
                  ((leg['duration']['value'] as num?)?.toDouble() ?? 0.0) /
                  60, // minutes
              'traffic_duration':
                  (leg['duration_in_traffic']?['value'] as num?)?.toDouble() ??
                  (leg['duration']['value'] as num?)?.toDouble() ??
                  0.0,
              'polyline_points': _decodePolyline(
                route['overview_polyline']['points'],
              ),
              'steps': _extractRouteSteps(route['legs'][0]['steps']),
              'traffic_level': _calculateTrafficLevel(leg),
              'toll_roads': _checkTollRoads(route['legs'][0]['steps']),
              'highways': _checkHighways(route['legs'][0]['steps']),
            });
          }
        }

        return routes;
      }
    } on TimeoutException catch (_) {
      print('⏱️ Route alternatives timeout, using fallback route');
    } catch (e) {
      print('❌ Error getting route alternatives: $e');
    }

    // Fallback: single route
    return [_getBasicRoute(pickup, dropoff)];
  }

  // Analyze routes based on preference
  static Future<List<Map<String, dynamic>>> _analyzeRoutes(
    List<Map<String, dynamic>> routes,
    RoutePreference preference,
  ) async {
    final analyzedRoutes = <Map<String, dynamic>>[];

    for (final route in routes) {
      final analysis = await _analyzeSingleRoute(route, preference);
      analyzedRoutes.add({
        ...route,
        'analysis': analysis,
        'score': _calculateRouteScore(route, analysis, preference),
      });
    }

    return analyzedRoutes;
  }

  // Analyze a single route
  static Future<Map<String, dynamic>> _analyzeSingleRoute(
    Map<String, dynamic> route,
    RoutePreference preference,
  ) async {
    final distance = (route['distance'] as num?)?.toDouble() ?? 0.0;
    final duration = (route['duration'] as num?)?.toDouble() ?? 0.0;
    final trafficDuration =
        (route['traffic_duration'] as num?)?.toDouble() ?? 0.0;
    final trafficLevel = (route['traffic_level'] as num?)?.toDouble() ?? 0.0;
    final hasTolls = route['toll_roads'] as bool? ?? false;
    final hasHighways = route['highways'] as bool? ?? false;

    // Calculate traffic delay
    final trafficDelay = (trafficDuration / 60) - duration;

    // Calculate efficiency score
    final efficiency = distance / duration; // km/min

    // Calculate reliability score
    final reliability = 1.0 - (trafficDelay / duration);

    // Calculate cost score
    final estimatedCost = _estimateRouteCost(distance, hasTolls);

    // Calculate scenic score
    final scenicScore = _calculateScenicScore(route['steps']);

    return {
      'traffic_delay': trafficDelay,
      'efficiency': efficiency,
      'reliability': reliability,
      'estimated_cost': estimatedCost,
      'scenic_score': scenicScore,
      'traffic_risk': _calculateTrafficRisk(trafficLevel, duration),
      'road_quality': _assessRoadQuality(route['steps']),
    };
  }

  // Calculate route score based on preference
  static double _calculateRouteScore(
    Map<String, dynamic> route,
    Map<String, dynamic> analysis,
    RoutePreference preference,
  ) {
    double score = 0.0;
    final distance = (route['distance'] as num?)?.toDouble() ?? 0.0;
    final duration = (route['duration'] as num?)?.toDouble() ?? 0.0;
    final trafficLevel = (route['traffic_level'] as num?)?.toDouble() ?? 0.0;

    switch (preference) {
      case RoutePreference.fastest:
        // Prioritize time and traffic
        score += (1.0 / (duration > 0 ? duration : 1)) * 40; // Time weight
        score += (1.0 - trafficLevel) * 30; // Traffic weight
        score +=
            ((analysis['reliability'] as num?)?.toDouble() ?? 0.0) *
            20; // Reliability weight
        score +=
            ((analysis['efficiency'] as num?)?.toDouble() ?? 0.0) *
            10; // Efficiency weight
        break;

      case RoutePreference.cheapest:
        // Prioritize distance and avoid tolls
        score += (1.0 / (distance > 0 ? distance : 1)) * 30; // Distance weight
        score +=
            ((route['toll_roads'] as bool?) ?? false ? 0.0 : 1.0) *
            25; // No tolls weight
        score +=
            (1.0 / ((analysis['estimated_cost'] as num?)?.toDouble() ?? 1.0)) *
            25; // Cost weight
        score +=
            ((analysis['efficiency'] as num?)?.toDouble() ?? 0.0) *
            20; // Efficiency weight
        break;

      case RoutePreference.scenic:
        // Prioritize scenic routes
        score +=
            ((analysis['scenic_score'] as num?)?.toDouble() ?? 0.0) *
            40; // Scenic weight
        score +=
            ((analysis['road_quality'] as num?)?.toDouble() ?? 0.0) *
            25; // Road quality weight
        score += (1.0 - trafficLevel) * 20; // Less traffic weight
        score += (1.0 / (duration > 0 ? duration : 1)) * 15; // Time weight
        break;

      case RoutePreference.balanced:
        // Balanced approach
        score += (1.0 / (duration > 0 ? duration : 1)) * 25; // Time weight
        score += (1.0 / (distance > 0 ? distance : 1)) * 20; // Distance weight
        score += (1.0 - trafficLevel) * 20; // Traffic weight
        score +=
            ((analysis['reliability'] as num?)?.toDouble() ?? 0.0) *
            15; // Reliability weight
        score +=
            ((analysis['scenic_score'] as num?)?.toDouble() ?? 0.0) *
            10; // Scenic weight
        score +=
            ((route['toll_roads'] as bool?) ?? false ? 0.0 : 1.0) *
            10; // No tolls weight
        break;
    }

    return score;
  }

  // Sort routes by preference score
  static List<Map<String, dynamic>> _sortRoutesByPreference(
    List<Map<String, dynamic>> routes,
    RoutePreference preference,
  ) {
    switch (preference) {
      case RoutePreference.cheapest:
        // Cheapest = minimal estimated cost (distance + tolls factor)
        routes.sort(
          (a, b) => ((a['analysis']?['estimated_cost'] as num?)?.toDouble() ??
                  double.infinity)
              .compareTo(
                ((b['analysis']?['estimated_cost'] as num?)?.toDouble() ??
                    double.infinity),
              ),
        );
        break;
      case RoutePreference.fastest:
        routes.sort(
          (a, b) => ((a['duration'] as num?)?.toDouble() ?? double.infinity)
              .compareTo(
                ((b['duration'] as num?)?.toDouble() ?? double.infinity),
              ),
        );
        break;
      case RoutePreference.scenic:
        routes.sort(
          (b, a) => ((a['analysis']?['scenic_score'] as num?)?.toDouble() ??
                  0.0)
              .compareTo(
                ((b['analysis']?['scenic_score'] as num?)?.toDouble() ?? 0.0),
              ),
        );
        break;
      case RoutePreference.balanced:
      default:
        routes.sort(
          (a, b) => ((b['score'] as num?)?.toDouble() ?? 0.0).compareTo(
            (a['score'] as num?)?.toDouble() ?? 0.0,
          ),
        );
    }
    return routes;
  }

  // Decode Google polyline
  static List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> poly = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int b, shift = 0, result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      final p = LatLng((lat / 1E5).toDouble(), (lng / 1E5).toDouble());
      poly.add(p);
    }
    return poly;
  }

  // Extract route steps
  static List<Map<String, dynamic>> _extractRouteSteps(List<dynamic> steps) {
    return steps.map<Map<String, dynamic>>((step) {
      return {
        'instruction': step['html_instructions'],
        'distance': step['distance']['text'],
        'duration': step['duration']['text'],
        'travel_mode': step['travel_mode'],
      };
    }).toList();
  }

  // Calculate traffic level
  static double _calculateTrafficLevel(Map<String, dynamic> leg) {
    final duration = leg['duration']['value'] as int;
    final trafficDuration =
        leg['duration_in_traffic']?['value'] as int? ?? duration;

    if (trafficDuration <= duration) return 0.0;

    final delay = (trafficDuration - duration) / duration;
    return delay.clamp(0.0, 1.0);
  }

  // Check for toll roads
  static bool _checkTollRoads(List<dynamic> steps) {
    for (final step in steps) {
      final instruction = step['html_instructions'].toString().toLowerCase();
      if (instruction.contains('toll') || instruction.contains('pay')) {
        return true;
      }
    }
    return false;
  }

  // Check for highways
  static bool _checkHighways(List<dynamic> steps) {
    for (final step in steps) {
      final instruction = step['html_instructions'].toString().toLowerCase();
      if (instruction.contains('highway') || instruction.contains('freeway')) {
        return true;
      }
    }
    return false;
  }

  // Estimate route cost
  static double _estimateRouteCost(double distance, bool hasTolls) {
    double cost = distance * 0.8; // Base rate per km
    if (hasTolls) cost += 2.0; // Toll fee
    return cost;
  }

  // Calculate scenic score
  static double _calculateScenicScore(List<Map<String, dynamic>> steps) {
    double scenicScore = 0.5; // Base score

    for (final step in steps) {
      final instruction = step['instruction'].toString().toLowerCase();

      // Scenic indicators
      if (instruction.contains('coastal') || instruction.contains('beach'))
        scenicScore += 0.2;
      if (instruction.contains('mountain') || instruction.contains('hill'))
        scenicScore += 0.15;
      if (instruction.contains('park') || instruction.contains('garden'))
        scenicScore += 0.1;
      if (instruction.contains('view') || instruction.contains('scenic'))
        scenicScore += 0.1;

      // Non-scenic indicators
      if (instruction.contains('highway') || instruction.contains('freeway'))
        scenicScore -= 0.1;
      if (instruction.contains('industrial') || instruction.contains('factory'))
        scenicScore -= 0.1;
    }

    return scenicScore.clamp(0.0, 1.0);
  }

  // Calculate traffic risk
  static double _calculateTrafficRisk(double trafficLevel, double duration) {
    return trafficLevel *
        (duration / 60); // Risk increases with time and traffic
  }

  // Assess road quality
  static double _assessRoadQuality(List<Map<String, dynamic>> steps) {
    double quality = 0.7; // Base quality

    for (final step in steps) {
      final instruction = step['instruction'].toString().toLowerCase();

      // High quality roads
      if (instruction.contains('highway') || instruction.contains('freeway'))
        quality += 0.1;
      if (instruction.contains('main road') || instruction.contains('primary'))
        quality += 0.05;

      // Lower quality roads
      if (instruction.contains('unpaved') || instruction.contains('dirt'))
        quality -= 0.2;
      if (instruction.contains('narrow') || instruction.contains('small'))
        quality -= 0.1;
    }

    return quality.clamp(0.0, 1.0);
  }

  // Get basic route (fallback)
  static Map<String, dynamic> _getBasicRoute(LatLng pickup, LatLng dropoff) {
    final distance = _calculateDistance(pickup, dropoff);
    return {
      'route_id': 'route_basic',
      'distance': distance,
      'duration': distance * 2, // Rough estimate
      'traffic_duration': distance * 2.5,
      'polyline_points': [pickup, dropoff],
      'steps': [],
      'traffic_level': 0.3,
      'toll_roads': false,
      'highways': false,
    };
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

  // Fallback route
  static Map<String, dynamic> _getFallbackRoute(LatLng pickup, LatLng dropoff) {
    final basicRoute = _getBasicRoute(pickup, dropoff);
    return {
      'routes': [basicRoute],
      'recommended_route': basicRoute,
      'total_routes': 1,
      'optimization_time': DateTime.now().toIso8601String(),
    };
  }
}

// Route preference enum
enum RoutePreference { fastest, cheapest, scenic, balanced }
