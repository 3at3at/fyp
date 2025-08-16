import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class DriverLocationUpdater extends StatefulWidget {
  const DriverLocationUpdater({super.key});

  @override
  State<DriverLocationUpdater> createState() => _DriverLocationUpdaterState();
}

class _DriverLocationUpdaterState extends State<DriverLocationUpdater> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    print('DriverLocationUpdater initialized'); // Debug print
    _startUpdatingLocation();
  }

  void _startUpdatingLocation() {
    _timer = Timer.periodic(
      const Duration(seconds: 5), // Update every 5 seconds for faster updates
      (_) => _updateLocation(),
    );
    _updateLocation(); // Update immediately on start
  }

  Future<void> _updateLocation() async {
    try {
      print('🔄 Starting location update...');

      // Check location services
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print('❌ Location services are disabled');
        return;
      }

      // Check permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          print('❌ Location permission denied');
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        print('❌ Location permission denied forever');
        return;
      }

      // Get current position
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      print('📍 Got GPS position: ${position.latitude}, ${position.longitude}');

      // Get token
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      if (token == null) {
        print('❌ No authentication token found');
        return;
      }

      // Send to server
      final response = await http.post(
        Uri.parse('http://192.168.10.60:8000/api/gps/update-location'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'latitude': position.latitude,
          'longitude': position.longitude,
          'source': 'gps_auto', // Mark as automatic GPS update
        }),
      );

      if (response.statusCode == 200) {
        print('✅ Location updated successfully');
      } else {
        print('❌ Failed to update location: ${response.statusCode}');
        print('Response: ${response.body}');
      }
    } catch (e) {
      print('❌ Error updating location: $e');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink(); // Invisible widget
  }
}
