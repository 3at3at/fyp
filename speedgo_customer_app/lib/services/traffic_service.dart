import 'dart:convert';
import 'package:http/http.dart' as http;

class TrafficService {
  static const String _apiKey =
      'AIzaSyDUAPMhKz0uqqwkVoWTdwpb0U9QSlpYHqE'; // Your existing API key

  /// Get real traffic data from Google Maps API
  static Future<Map<String, dynamic>?> getRealTrafficData({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
  }) async {
    try {
      print('🚦 Getting REAL traffic data from Google Maps API...');

      final url = Uri.parse(
        'https://maps.googleapis.com/maps/api/directions/json?'
        'origin=$originLat,$originLng&'
        'destination=$destLat,$destLng&'
        'trafficMode=best_guess&'
        'departure_time=now&'
        'key=$_apiKey',
      );

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print('🚦 API Response: ${response.body}'); // Debug full response

        if (data['status'] == 'OK' && data['routes'].isNotEmpty) {
          final route = data['routes'][0];
          final legs = route['legs'];

          if (legs.isNotEmpty) {
            final leg = legs[0];
            final duration = leg['duration']['value']; // Normal duration

            // Check if duration_in_traffic exists
            final hasTrafficData = leg.containsKey('duration_in_traffic');
            final durationInTraffic =
                hasTrafficData ? leg['duration_in_traffic']['value'] : duration;

            print('🚦 Traffic Data Check:');
            print('   Has traffic data: $hasTrafficData');
            print('   Normal duration: ${duration ~/ 60} minutes');
            print(
              '   Duration with traffic: ${durationInTraffic ~/ 60} minutes',
            );

            // If no traffic data available, return null to use fallback
            if (!hasTrafficData) {
              print('⚠️ No traffic data available for this route');
              print(
                '⚠️ This usually means Google doesn\'t have traffic data for this area',
              );
              return null;
            }

            // Calculate traffic level (0 = no traffic, 1 = heavy traffic)
            final trafficLevel = _calculateTrafficLevel(
              duration,
              durationInTraffic,
            );
            final delayMinutes = ((durationInTraffic - duration) / 60).round();

            print('🚦 REAL Traffic Data:');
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
            };
          }
        }
      }

      print('❌ Failed to get real traffic data: ${response.statusCode}');
      return null;
    } catch (e) {
      print('❌ Error getting real traffic data: $e');
      return null;
    }
  }

  /// Calculate traffic level based on duration difference
  static double _calculateTrafficLevel(
    int normalDuration,
    int trafficDuration,
  ) {
    if (normalDuration == 0) return 0.0;

    final ratio = (trafficDuration - normalDuration) / normalDuration;
    return ratio.clamp(0.0, 1.0); // Clamp between 0 and 1
  }

  /// Get color based on traffic level
  static String _getTrafficColor(double trafficLevel) {
    if (trafficLevel < 0.2) {
      return '#4CAF50'; // Green - No traffic
    } else if (trafficLevel < 0.5) {
      return '#FF9800'; // Orange - Moderate traffic
    } else {
      return '#F44336'; // Red - Heavy traffic
    }
  }
}
