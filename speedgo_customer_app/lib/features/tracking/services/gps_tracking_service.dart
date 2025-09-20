import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/driver_location.dart';
import '../models/ride_tracking.dart';
import '../models/active_ride.dart';
import '../../../config/api_constants.dart';

class GpsTrackingService {
  static const String baseUrl = ApiConstants.baseUrl;

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  Future<DriverLocation?> getDriverLocation(int driverId) async {
    try {
      final token = await _getToken();
      if (token == null) throw Exception('No authentication token');

      final response = await http
          .get(
            Uri.parse('$baseUrl/gps/driver-location/$driverId'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == true) {
          return DriverLocation.fromJson(data['data']);
        }
      }
      return null;
    } catch (e) {
      print('Error getting driver location: $e');
      return null;
    }
  }

  Future<RideTracking?> getRideETA(int rideId) async {
    try {
      final token = await _getToken();
      if (token == null) throw Exception('No authentication token');

      final response = await http
          .get(
            Uri.parse('$baseUrl/gps/ride-eta/$rideId'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == true) {
          return RideTracking.fromJson(data['data']);
        }
      }
      return null;
    } catch (e) {
      print('Error getting ride ETA: $e');
      return null;
    }
  }

  Future<List<DriverLocation>> getNearbyDrivers({
    required double latitude,
    required double longitude,
    double radiusKm = 5.0,
  }) async {
    try {
      final token = await _getToken();
      if (token == null) throw Exception('No authentication token');

      final response = await http
          .get(
            Uri.parse(
              '$baseUrl/gps/nearby-drivers?latitude=$latitude&longitude=$longitude&radius_km=$radiusKm',
            ),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == true) {
          final drivers = data['data']['drivers'] as List;
          return drivers
              .map((driver) => DriverLocation.fromJson(driver))
              .toList();
        }
      }
      return [];
    } catch (e) {
      print('Error getting nearby drivers: $e');
      return [];
    }
  }

  // Helper method to format distance
  String formatDistance(int? meters) {
    if (meters == null) return 'Unknown';
    if (meters < 1000) {
      return '${meters}m';
    } else {
      final km = meters / 1000;
      return '${km.toStringAsFixed(1)}km';
    }
  }

  // Get customer's active rides for tracking
  Future<List<ActiveRide>> getActiveRides() async {
    try {
      final token = await _getToken();
      if (token == null) throw Exception('No authentication token');

      final response = await http
          .get(
            Uri.parse('$baseUrl/customer/active-rides'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == true) {
          final rides = data['data']['active_rides'] as List;
          return rides.map((ride) => ActiveRide.fromJson(ride)).toList();
        }
      }
      return [];
    } catch (e) {
      print('Error getting active rides: $e');
      return [];
    }
  }

  // Helper method to format ETA
  String formatETA(int? minutes) {
    if (minutes == null) return 'Unknown';
    if (minutes < 60) {
      return '${minutes}min';
    } else {
      final hours = minutes ~/ 60;
      final remainingMinutes = minutes % 60;
      if (remainingMinutes == 0) {
        return '${hours}h';
      } else {
        return '${hours}h ${remainingMinutes}min';
      }
    }
  }
}
