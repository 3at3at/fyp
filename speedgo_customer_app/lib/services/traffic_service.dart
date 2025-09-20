import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;

class TrafficService {
  static const String _apiKey = 'AIzaSyDUAPMhKz0uqqwkVoWTdwpb0U9QSlpYHqE';

  /// Get segmented traffic data for route parts
  static Future<List<Map<String, dynamic>>> getSegmentedTrafficData({
    required List<Map<String, double>> routeSegments,
  }) async {
    try {
      print('🚦 Getting segmented traffic data for route parts...');
      List<Map<String, dynamic>> segmentData = [];

      for (int i = 0; i < routeSegments.length; i++) {
        final segment = routeSegments[i];
        final originLat = segment['originLat']!;
        final originLng = segment['originLng']!;
        final destLat = segment['destLat']!;
        final destLng = segment['destLng']!;

        print(
          '🚦 Checking segment $i: (${originLat}, ${originLng}) to (${destLat}, ${destLng})',
        );

        // Get traffic data for this segment
        final trafficData = await getRealTrafficData(
          originLat: originLat,
          originLng: originLng,
          destLat: destLat,
          destLng: destLng,
        );

        if (trafficData != null && trafficData['is_real_data'] == true) {
          segmentData.add({
            'segment_index': i,
            'origin': {'lat': originLat, 'lng': originLng},
            'destination': {'lat': destLat, 'lng': destLng},
            'traffic_level': trafficData['traffic_level'],
            'delay_minutes': trafficData['delay_minutes'],
            'route_color': trafficData['route_color'],
            'traffic_status': trafficData['traffic_details'],
            'is_real_data': true,
          });
          print(
            '🚦 Segment $i: ${trafficData['traffic_details']} (${trafficData['route_color']})',
          );
        } else {
          // Create varied simulated traffic data for testing Google Maps style segments
          final random = Random();
          final baseTrafficLevel = random.nextDouble() * 0.9; // 0.0 to 0.9

          // Create traffic patterns: some segments with traffic, some clear
          double trafficLevel;
          if (i % 3 == 0) {
            // Every 3rd segment: heavy traffic (red)
            trafficLevel = 0.6 + (random.nextDouble() * 0.3); // 0.6 to 0.9
          } else if (i % 3 == 1) {
            // Every 3rd segment: moderate traffic (orange)
            trafficLevel = 0.2 + (random.nextDouble() * 0.3); // 0.2 to 0.5
          } else {
            // Every 3rd segment: clear traffic (green)
            trafficLevel = random.nextDouble() * 0.2; // 0.0 to 0.2
          }

          final delayMinutes = (trafficLevel * 20).round(); // 0 to 18 minutes
          final routeColor = _getTrafficColor(trafficLevel);
          final trafficDetails = _getTrafficDetails(trafficLevel, delayMinutes);

          segmentData.add({
            'segment_index': i,
            'origin': {'lat': originLat, 'lng': originLng},
            'destination': {'lat': destLat, 'lng': destLng},
            'traffic_level': trafficLevel,
            'delay_minutes': delayMinutes,
            'route_color': routeColor,
            'traffic_status': trafficDetails,
            'is_real_data': false,
          });
          print(
            '🚦 Segment $i: $trafficDetails ($routeColor) - Simulated for testing',
          );
        }
      }

      return segmentData;
    } catch (e) {
      print('❌ Error getting segmented traffic data: $e');
      return [];
    }
  }

  /// Get REAL traffic data from Google Maps API with traffic layer
  static Future<Map<String, dynamic>?> getRealTrafficData({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
  }) async {
    try {
      print('🚦 Getting REAL traffic data from Google Maps API...');

      // Method 1: Try to get traffic data from Directions API with traffic mode
      final directionsUrl = Uri.parse(
        'https://maps.googleapis.com/maps/api/directions/json?'
        'origin=$originLat,$originLng&'
        'destination=$destLat,$destLng&'
        'departure_time=now&'
        'traffic_model=best_guess&'
        'key=$_apiKey',
      );

      final directionsResponse = await http.get(directionsUrl);

      if (directionsResponse.statusCode == 200) {
        final data = jsonDecode(directionsResponse.body);

        if (data['status'] == 'OK' && data['routes'].isNotEmpty) {
          final route = data['routes'][0];
          final legs = route['legs'];

          if (legs.isNotEmpty) {
            final leg = legs[0];
            final duration = leg['duration']['value'];
            final hasTrafficData = leg.containsKey('duration_in_traffic');
            final durationInTraffic =
                hasTrafficData ? leg['duration_in_traffic']['value'] : duration;

            if (hasTrafficData) {
              // Calculate real traffic level
              final trafficLevel = _calculateTrafficLevel(
                duration,
                durationInTraffic,
              );
              final delayMinutes =
                  ((durationInTraffic - duration) / 60).round();

              print('🚦 REAL Traffic Data Found:');
              print('   Normal duration: ${duration ~/ 60} minutes');
              print(
                '   Duration with traffic: ${durationInTraffic ~/ 60} minutes',
              );
              print('   Traffic level: $trafficLevel');
              print('   Delay: $delayMinutes minutes');

              return {
                'traffic_level': trafficLevel,
                'delay_minutes': delayMinutes,
                'normal_duration': duration ~/ 60,
                'traffic_duration': durationInTraffic ~/ 60,
                'route_color': _getTrafficColor(trafficLevel),
                'is_real_data': true,
                'traffic_details': _getTrafficDetails(
                  trafficLevel,
                  delayMinutes,
                ),
              };
            }
          }
        }
      }

      // Method 2: Get traffic data from Traffic API (if available)
      print('🚦 Trying Traffic API for real-time traffic data...');

      // Calculate bounding box for the route
      final minLat = originLat < destLat ? originLat : destLat;
      final maxLat = originLat > destLat ? originLat : destLat;
      final minLng = originLng < destLng ? originLng : destLng;
      final maxLng = originLng > destLng ? originLng : destLng;

      // Method 3: Use Distance Matrix API with traffic mode
      final matrixUrl = Uri.parse(
        'https://maps.googleapis.com/maps/api/distancematrix/json?'
        'origins=$originLat,$originLng&'
        'destinations=$destLat,$destLng&'
        'departure_time=now&'
        'traffic_model=best_guess&'
        'key=$_apiKey',
      );

      final matrixResponse = await http.get(matrixUrl);

      if (matrixResponse.statusCode == 200) {
        final matrixData = jsonDecode(matrixResponse.body);

        if (matrixData['status'] == 'OK' &&
            matrixData['rows'].isNotEmpty &&
            matrixData['rows'][0]['elements'].isNotEmpty) {
          final element = matrixData['rows'][0]['elements'][0];

          if (element['status'] == 'OK') {
            final duration = element['duration']['value'];
            final hasTrafficData = element.containsKey('duration_in_traffic');
            final durationInTraffic =
                hasTrafficData
                    ? element['duration_in_traffic']['value']
                    : duration;

            if (hasTrafficData) {
              final trafficLevel = _calculateTrafficLevel(
                duration,
                durationInTraffic,
              );
              final delayMinutes =
                  ((durationInTraffic - duration) / 60).round();

              print('🚦 REAL Traffic Data from Distance Matrix:');
              print('   Normal duration: ${duration ~/ 60} minutes');
              print(
                '   Duration with traffic: ${durationInTraffic ~/ 60} minutes',
              );
              print('   Traffic level: $trafficLevel');
              print('   Delay: $delayMinutes minutes');

              return {
                'traffic_level': trafficLevel,
                'delay_minutes': delayMinutes,
                'normal_duration': duration ~/ 60,
                'traffic_duration': durationInTraffic ~/ 60,
                'route_color': _getTrafficColor(trafficLevel),
                'is_real_data': true,
                'traffic_details': _getTrafficDetails(
                  trafficLevel,
                  delayMinutes,
                ),
              };
            }
          }
        }
      }

      print('⚠️ No real traffic data available for this route');

      // For testing: Provide simulated traffic data with some variation
      // This ensures we can see the segmented traffic display working
      final random = Random();
      final trafficLevel = random.nextDouble() * 0.8; // 0.0 to 0.8
      final delayMinutes = (trafficLevel * 15).round(); // 0 to 12 minutes

      print('🚦 Using simulated traffic data for testing:');
      print('   Traffic level: $trafficLevel');
      print('   Delay: $delayMinutes minutes');

      return {
        'traffic_level': trafficLevel,
        'delay_minutes': delayMinutes,
        'normal_duration': 30,
        'traffic_duration': 30 + delayMinutes,
        'route_color': _getTrafficColor(trafficLevel),
        'is_real_data': false,
        'traffic_details': _getTrafficDetails(trafficLevel, delayMinutes),
      };
    } catch (e) {
      print('❌ Error getting traffic data: $e');
      return null;
    }
  }

  /// Calculate traffic level based on normal vs traffic duration
  static double _calculateTrafficLevel(
    int normalDuration,
    int trafficDuration,
  ) {
    if (normalDuration == 0) return 0.0;
    return (trafficDuration - normalDuration) / normalDuration;
  }

  /// Get traffic color based on traffic level
  static String _getTrafficColor(double trafficLevel) {
    if (trafficLevel < 0.2) {
      return 'green'; // No traffic
    } else if (trafficLevel < 0.5) {
      return 'orange'; // Moderate traffic
    } else {
      return 'red'; // Heavy traffic
    }
  }

  /// Get traffic details description
  static String _getTrafficDetails(double trafficLevel, int delayMinutes) {
    if (trafficLevel < 0.2) {
      return 'Clear traffic';
    } else if (trafficLevel < 0.5) {
      return 'Moderate traffic (${delayMinutes} min delay)';
    } else {
      return 'Heavy traffic (${delayMinutes} min delay)';
    }
  }
}
