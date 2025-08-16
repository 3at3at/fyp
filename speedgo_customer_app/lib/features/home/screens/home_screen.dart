import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_places_autocomplete_text_field/google_places_autocomplete_text_field.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';
import 'package:speedgo_customer_app/auth/bloc/auth_bloc.dart';
import 'package:speedgo_customer_app/auth/bloc/auth_event.dart';
import 'package:speedgo_customer_app/auth/bloc/auth_state.dart';
import 'package:speedgo_customer_app/auth/screens/login_screen.dart';
import 'package:geolocator/geolocator.dart';
import 'package:speedgo_customer_app/features/home/models/stop_model.dart';
import 'package:speedgo_customer_app/features/home/widgets/ride_booking_panel.dart';
import 'package:uuid/uuid.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../services/traffic_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Completer<GoogleMapController> _controller = Completer();
  PolylinePoints polylinePoints = PolylinePoints(
    apiKey: "AIzaSyDUAPMhKz0uqqwkVoWTdwpb0U9QSlpYHqE",
  );

  final List<Stop> _stops = [];
  final List<TextEditingController> _controllers = [];
  final Set<Marker> _markers = {};
  final Set<Polyline> _polylines = {};

  // Traffic data
  Map<String, dynamic>? _trafficData;
  bool _isTrafficEnabled = true;
  List<Map<String, dynamic>> _availableDrivers = [];
  Map<String, dynamic>? _selectedDriver;
  DateTime? _scheduledTime;

  // Panel Controller
  final PanelController _panelController = PanelController();
  bool _isPanelOpen = true;

  // Custom Marker Icons
  BitmapDescriptor _pickupMarker = BitmapDescriptor.defaultMarker;
  BitmapDescriptor _stopMarker = BitmapDescriptor.defaultMarker;
  BitmapDescriptor _dropoffMarker = BitmapDescriptor.defaultMarker;
  BitmapDescriptor _driverMarker = BitmapDescriptor.defaultMarker;

  // Live Tracking Variables
  bool _isTrackingActive = false;
  Timer? _trackingTimer;
  Timer? _rideCheckTimer;
  Map<String, dynamic>? _activeRide;
  Map<String, dynamic>? _driverLocation;
  String _eta = '';
  String _distance = '';

  static const CameraPosition _kGooglePlex = CameraPosition(
    target: LatLng(33.8935, 35.5018), // Beirut, Lebanon
    zoom: 12.0,
  );

  @override
  void initState() {
    super.initState();
    _setMarkerIcons();
    _addInitialStops();
    _determinePosition();
    _checkForActiveRides();
    _startRideCheckTimer();
    _testGoogleMapsApi(); // Test API key
  }

  // Test Google Maps API key
  Future<void> _testGoogleMapsApi() async {
    try {
      final apiKey = "AIzaSyDUAPMhKz0uqqwkVoWTdwpb0U9QSlpYHqE";
      final url =
          "https://maps.googleapis.com/maps/api/geocode/json?address=test&key=$apiKey";
      final response = await http.get(Uri.parse(url));
      print('🗺️ Google Maps API test response: ${response.statusCode}');
      if (response.statusCode == 200) {
        print('✅ Google Maps API key is working');
      } else {
        print('❌ Google Maps API key might be invalid');
      }
    } catch (e) {
      print('❌ Google Maps API test failed: $e');
    }
  }

  // Center map on user's location when map is ready
  Future<void> _centerMapOnUserLocation() async {
    try {
      Position position = await Geolocator.getCurrentPosition();
      if (_controller.isCompleted) {
        final GoogleMapController controller = await _controller.future;
        controller.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(
              target: LatLng(position.latitude, position.longitude),
              zoom: 15,
            ),
          ),
        );
        print(
          '🗺️ Map centered on user location: ${position.latitude}, ${position.longitude}',
        );
      }
    } catch (e) {
      print('❌ Error centering map: $e');
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Check for active rides when screen becomes active (e.g., after booking)
    _refreshActiveRides();
  }

  @override
  void dispose() {
    for (var controller in _controllers) {
      controller.dispose();
    }
    _trackingTimer?.cancel();
    _rideCheckTimer?.cancel();
    super.dispose();
  }

  void _setMarkerIcons() async {
    _pickupMarker = await BitmapDescriptor.fromAssetImage(
      const ImageConfiguration(size: Size(48, 48)),
      'assets/pickup_marker.png',
    );
    _stopMarker = await BitmapDescriptor.fromAssetImage(
      const ImageConfiguration(size: Size(48, 48)),
      'assets/stop_marker.png',
    );
    _dropoffMarker = await BitmapDescriptor.fromAssetImage(
      const ImageConfiguration(size: Size(48, 48)),
      'assets/dropoff_marker.png',
    );

    // Create motorcycle icon - use blue marker for now
    print('🏍️ Setting up motorcycle marker');
    _driverMarker = BitmapDescriptor.defaultMarkerWithHue(
      BitmapDescriptor.hueBlue,
    );
    print('✅ Blue motorcycle marker ready');
  }

  void _addInitialStops() {
    setState(() {
      _stops.add(Stop(id: const Uuid().v4())); // For pickup
      _controllers.add(TextEditingController());
      _stops.add(Stop(id: const Uuid().v4())); // For destination
      _controllers.add(TextEditingController());
    });
  }

  void _addStop() {
    setState(() {
      _stops.insert(_stops.length - 1, Stop(id: const Uuid().v4()));
      _controllers.insert(_controllers.length - 1, TextEditingController());
    });
  }

  Future<void> _determinePosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      print('❌ Location services are disabled');
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        print('❌ Location permissions are denied');
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      print('❌ Location permissions are permanently denied');
      return;
    }

    try {
      Position position = await Geolocator.getCurrentPosition();
      print('📍 Current position: ${position.latitude}, ${position.longitude}');

      // Only try to animate camera if controller is ready
      if (_controller.isCompleted) {
        final GoogleMapController controller = await _controller.future;
        controller.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(
              target: LatLng(position.latitude, position.longitude),
              zoom: 15,
            ),
          ),
        );
      }

      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isNotEmpty) {
        var p = placemarks.first;
        String address = "${p.name}, ${p.street}";
        setState(() {
          _stops[0].prediction = Prediction.fromJson({
            "description": address,
            "place_id": const Uuid().v4(),
            "lat": position.latitude.toString(),
            "lng": position.longitude.toString(),
            "types": [],
          });
          _controllers[0].text = address;
        });
        _drawRoute();
      }
    } catch (e) {
      print('❌ Error getting position: $e');
    }
  }

  Future<Map<String, dynamic>?> getPlaceDetails(String placeId) async {
    final apiKey = "AIzaSyDUAPMhKz0uqqwkVoWTdwpb0U9QSlpYHqE";
    final url =
        "https://maps.googleapis.com/maps/api/place/details/json?place_id=$placeId&key=$apiKey";
    final response = await http.get(Uri.parse(url));
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['status'] == 'OK') {
        final location = data['result']['geometry']['location'];
        return {'lat': location['lat'], 'lng': location['lng']};
      }
    }
    return null;
  }

  void _onStopSelected(int index, Prediction prediction) async {
    print('=== LOCATION SELECTION DEBUG ===');
    print('Stop index: $index');
    print('Prediction description: "${prediction.description}"');
    print('Prediction place_id: "${prediction.placeId}"');

    // First, immediately set the prediction with available data
    setState(() {
      _stops[index].prediction = Prediction.fromJson({
        "description": prediction.description ?? "Unknown Location",
        "place_id": prediction.placeId ?? "",
        "lat": prediction.lat ?? "0",
        "lng": prediction.lng ?? "0",
        "types": prediction.types ?? [],
      });
    });

    // Update the controller text
    _controllers[index].text = prediction.description ?? "";

    print('Immediately set prediction for stop $index');
    print('Updated controller text: "${_controllers[index].text}"');

    // Then try to get more detailed coordinates if we have a place_id
    if (prediction.placeId != null && prediction.placeId!.isNotEmpty) {
      final details = await getPlaceDetails(prediction.placeId!);
      if (details != null) {
        setState(() {
          _stops[index].prediction = Prediction.fromJson({
            "description": prediction.description ?? "Unknown Location",
            "place_id": prediction.placeId,
            "lat": details['lat'].toString(),
            "lng": details['lng'].toString(),
            "types": prediction.types ?? [],
          });
        });
        print(
          'Updated with detailed coordinates: ${details['lat']}, ${details['lng']}',
        );
      } else {
        print('Failed to get place details for: ${prediction.description}');
      }
    } else {
      print('No place_id available, using basic prediction data');
    }

    _drawRoute();
  }

  void _getFare() {
    // We will implement this next
    print("Getting fare for ${_stops.length} stops");
  }

  Future<void> _fetchAvailableDrivers(LatLng pickupLocation) async {
    print(
      'Pickup location: ${pickupLocation.latitude}, ${pickupLocation.longitude}',
    ); // Debug print
    final response = await http.get(
      Uri.parse('http://192.168.10.60:8000/api/drivers'),
    );
    if (response.statusCode == 200) {
      final List drivers = jsonDecode(response.body);
      List<Map<String, dynamic>> driversWithDistance = [];

      for (var driver in drivers) {
        final lat = driver['latitude'];
        final lng = driver['longitude'];
        if (lat == null || lng == null) continue;
        final driverLat = lat is String ? double.tryParse(lat) : lat;
        final driverLng = lng is String ? double.tryParse(lng) : lng;
        if (driverLat == null || driverLng == null) continue;

        final distance = _calculateDistance(
          pickupLocation.latitude,
          pickupLocation.longitude,
          driverLat,
          driverLng,
        );

        print('Driver: ${driver['name']}, Lat: $driverLat, Lng: $driverLng');
        print('Distance to pickup: $distance km');

        // Add distance to driver data
        Map<String, dynamic> driverWithDistance = Map<String, dynamic>.from(
          driver,
        );
        driverWithDistance['distance'] = distance;
        driversWithDistance.add(driverWithDistance);
      }

      // Sort drivers by distance (closest to farthest)
      driversWithDistance.sort(
        (a, b) => (a['distance'] as double).compareTo(b['distance'] as double),
      );

      print('Sorted drivers by distance: $driversWithDistance'); // Debug print
      setState(() {
        _availableDrivers = driversWithDistance;
      });
    }
  }

  double _calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadius = 6371; // km
    final dLat = _deg2rad(lat2 - lat1);
    final dLon = _deg2rad(lon2 - lon1);
    final a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_deg2rad(lat1)) *
            cos(_deg2rad(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  double _deg2rad(double deg) => deg * (pi / 180);

  // Check for active rides and start tracking if found
  Future<void> _checkForActiveRides() async {
    try {
      print('🔍 Checking for active rides...');
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      if (token == null) {
        print('❌ No token found');
        return;
      }

      final response = await http.get(
        Uri.parse('http://192.168.10.60:8000/api/customer/active-rides'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      print('🔍 Active rides response status: ${response.statusCode}');
      print('🔍 Active rides response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == true && data['data']['active_rides'].isNotEmpty) {
          final activeRide = data['data']['active_rides'][0];
          print('✅ Found active ride: ${activeRide['ride_id']}');
          print('✅ Driver ID: ${activeRide['driver_id']}');
          print('✅ Driver Name: ${activeRide['driver_name']}');

          setState(() {
            _activeRide = activeRide;
            _isTrackingActive = true;
          });
          print('✅ Started live tracking');
          _startLiveTracking();
        } else {
          print('❌ No active rides found');
        }
      } else {
        print('❌ Failed to get active rides: ${response.statusCode}');
      }
    } catch (e) {
      print('Error checking active rides: $e');
    }
  }

  // Refresh active rides (called when screen becomes active)
  Future<void> _refreshActiveRides() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      if (token == null) return;

      final response = await http.get(
        Uri.parse('http://192.168.10.60:8000/api/customer/active-rides'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == true && data['data']['active_rides'].isNotEmpty) {
          final activeRide = data['data']['active_rides'][0];

          // Only start tracking if we don't have an active ride or if it's a different ride
          final hadActiveRide = _activeRide != null;
          final isNewRide =
              _activeRide == null ||
              _activeRide!['ride_id'] != activeRide['ride_id'];

          if (isNewRide) {
            setState(() {
              _activeRide = activeRide;
              _isTrackingActive = true;
            });
            _startLiveTracking();
            print('🚗 Started tracking for ride #${activeRide['ride_id']}');

            // Show notification that driver accepted the ride
            if (!hadActiveRide) {
              // This is a new ride acceptance
              _showRideAcceptedNotification(activeRide);
            }
          }
        } else {
          // No active rides, stop tracking if it was active
          if (_isTrackingActive) {
            setState(() {
              _activeRide = null;
              _isTrackingActive = false;
              _driverLocation = null;
              _eta = '';
              _distance = '';
            });
            _trackingTimer?.cancel();
            print('🛑 Stopped tracking - no active rides');
          }
        }
      }
    } catch (e) {
      print('Error refreshing active rides: $e');
    }
  }

  // Start ride check timer (checks for new accepted rides every 30 seconds)
  void _startRideCheckTimer() {
    _rideCheckTimer?.cancel();
    _rideCheckTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (!_isTrackingActive) {
        _refreshActiveRides();
      }
    });
  }

  // Start live tracking timer
  void _startLiveTracking() {
    _trackingTimer?.cancel();
    _trackingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      _updateDriverLocation();
    });
    _updateDriverLocation(); // Initial update

    // Draw route immediately when tracking starts
    _drawRoute();

    // Force center map on driver location after a short delay
    Future.delayed(const Duration(seconds: 2), () {
      if (_isTrackingActive && _driverLocation != null) {
        _centerMapOnDriverLocationWithRoute();
      }
    });
  }

  // Center map on driver location
  Future<void> _centerMapOnDriverLocation() async {
    if (_controller.isCompleted && _driverLocation != null) {
      try {
        final GoogleMapController controller = await _controller.future;

        // Handle both string and double types for driver location
        double driverLat = 0.0;
        double driverLng = 0.0;

        if (_driverLocation!['latitude'] is String) {
          driverLat = double.tryParse(_driverLocation!['latitude']) ?? 0.0;
        } else {
          driverLat = (_driverLocation!['latitude'] as num).toDouble();
        }

        if (_driverLocation!['longitude'] is String) {
          driverLng = double.tryParse(_driverLocation!['longitude']) ?? 0.0;
        } else {
          driverLng = (_driverLocation!['longitude'] as num).toDouble();
        }

        controller.animateCamera(
          CameraUpdate.newLatLngZoom(LatLng(driverLat, driverLng), 15),
        );
        print('🗺️ Map centered on driver location: $driverLat, $driverLng');
      } catch (e) {
        print('❌ Error centering map on driver: $e');
      }
    }
  }

  // Center map on driver location while preserving route
  Future<void> _centerMapOnDriverLocationWithRoute() async {
    if (_controller.isCompleted && _activeRide != null) {
      try {
        final GoogleMapController controller = await _controller.future;

        // First, ensure we have the latest driver location
        if (_driverLocation == null) {
          print('🔄 Driver location not available, fetching latest...');
          await _updateDriverLocation();
        }

        // Check if we now have driver location
        if (_driverLocation == null) {
          print('❌ Still no driver location available');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Driver location not available. Please try again.'),
              backgroundColor: Colors.orange,
            ),
          );
          return;
        }

        // Handle both string and double types for driver location
        double driverLat = 0.0;
        double driverLng = 0.0;

        if (_driverLocation!['latitude'] is String) {
          driverLat = double.tryParse(_driverLocation!['latitude']) ?? 0.0;
        } else {
          driverLat = (_driverLocation!['latitude'] as num).toDouble();
        }

        if (_driverLocation!['longitude'] is String) {
          driverLng = double.tryParse(_driverLocation!['longitude']) ?? 0.0;
        } else {
          driverLng = (_driverLocation!['longitude'] as num).toDouble();
        }

        // Get pickup and dropoff coordinates from active ride
        double pickupLat = 0.0;
        double pickupLng = 0.0;
        double dropoffLat = 0.0;
        double dropoffLng = 0.0;

        if (_activeRide!['pickup_latitude'] is String) {
          pickupLat = double.tryParse(_activeRide!['pickup_latitude']) ?? 0.0;
        } else {
          pickupLat = (_activeRide!['pickup_latitude'] as num).toDouble();
        }

        if (_activeRide!['pickup_longitude'] is String) {
          pickupLng = double.tryParse(_activeRide!['pickup_longitude']) ?? 0.0;
        } else {
          pickupLng = (_activeRide!['pickup_longitude'] as num).toDouble();
        }

        if (_activeRide!['destination_latitude'] is String) {
          dropoffLat =
              double.tryParse(_activeRide!['destination_latitude']) ?? 0.0;
        } else {
          dropoffLat = (_activeRide!['destination_latitude'] as num).toDouble();
        }

        if (_activeRide!['destination_longitude'] is String) {
          dropoffLng =
              double.tryParse(_activeRide!['destination_longitude']) ?? 0.0;
        } else {
          dropoffLng =
              (_activeRide!['destination_longitude'] as num).toDouble();
        }

        // Ensure route and markers are drawn before centering
        await _drawRoute();

        // Zoom directly on driver location when "Find Driver" is clicked
        controller.animateCamera(
          CameraUpdate.newLatLngZoom(LatLng(driverLat, driverLng), 16.0),
        );

        print('🗺️ Map centered on driver with route bounds');
        print('   Driver: $driverLat, $driverLng');
        print('   Pickup: $pickupLat, $pickupLng');
        print('   Dropoff: $dropoffLat, $dropoffLng');
        print('   Total markers on map: ${_markers.length}');

        // Verify driver marker is present
        bool hasDriverMarker = _markers.any(
          (marker) => marker.markerId.value == 'driver',
        );
        print('   Driver marker present: $hasDriverMarker');

        if (!hasDriverMarker) {
          print('⚠️ Driver marker not found, adding it manually...');
          _markers.add(
            Marker(
              markerId: const MarkerId('driver'),
              position: LatLng(driverLat, driverLng),
              icon: _driverMarker,
              infoWindow: InfoWindow(
                title: _activeRide?['driver_name'] ?? 'Driver',
                snippet:
                    'Speed: ${_formatSpeed(_driverLocation!['speed'])} km/h',
              ),
            ),
          );
          setState(() {});
        }
      } catch (e) {
        print('❌ Error centering map on driver with route: $e');
      }
    }
  }

  // Update driver location and ETA
  Future<void> _updateDriverLocation() async {
    if (_activeRide == null) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      if (token == null) return;

      print(
        '🚗 Updating driver location for driver ID: ${_activeRide!['driver_id']}',
      );

      // Get driver location
      final driverResponse = await http.get(
        Uri.parse(
          'http://192.168.10.60:8000/api/gps/driver-location/${_activeRide!['driver_id']}',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      print('🚗 Driver location response status: ${driverResponse.statusCode}');
      print('🚗 Driver location response body: ${driverResponse.body}');

      if (driverResponse.statusCode == 200) {
        final driverData = json.decode(driverResponse.body);
        if (driverData['status'] == true) {
          setState(() {
            _driverLocation = driverData['data'];
          });
          print('✅ Driver location updated: ${_driverLocation}');

          // Always redraw route to ensure it's visible with driver location
          _drawRoute();
        } else {
          print('❌ Driver location API returned false status');
        }
      } else {
        print(
          '❌ Driver location API returned status: ${driverResponse.statusCode}',
        );
      }

      // Get ride ETA
      final etaResponse = await http.get(
        Uri.parse(
          'http://192.168.10.60:8000/api/gps/ride-eta/${_activeRide!['ride_id']}',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (etaResponse.statusCode == 200) {
        final etaData = json.decode(etaResponse.body);
        if (etaData['status'] == true) {
          setState(() {
            // Handle both int and double types for ETA and distance
            var etaMinutes = etaData['data']['eta_minutes'];
            var distanceMeters = etaData['data']['distance_meters'];

            if (etaMinutes is double) {
              _eta = _formatETA(etaMinutes.toInt());
            } else {
              _eta = _formatETA(etaMinutes as int?);
            }

            if (distanceMeters is double) {
              _distance = _formatDistance(distanceMeters.toInt());
            } else {
              _distance = _formatDistance(distanceMeters as int?);
            }
          });
        }
      }
    } catch (e) {
      print('Error updating driver location: $e');
    }
  }

  // Helper method to format ETA
  String _formatETA(int? minutes) {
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

  // Helper method to format distance
  String _formatDistance(int? meters) {
    if (meters == null) return 'Unknown';
    if (meters < 1000) {
      return '${meters}m';
    } else {
      final km = meters / 1000;
      return '${km.toStringAsFixed(1)}km';
    }
  }

  // Helper method to format speed
  String _formatSpeed(dynamic speed) {
    if (speed == null) return 'N/A';
    if (speed is String) {
      final speedDouble = double.tryParse(speed);
      if (speedDouble != null) {
        return speedDouble.toStringAsFixed(1);
      }
      return speed;
    } else if (speed is num) {
      return speed.toStringAsFixed(1);
    }
    return 'N/A';
  }

  // Get traffic data for route
  Future<Map<String, dynamic>?> _getTrafficData(
    double originLat,
    double originLng,
    double destLat,
    double destLng,
  ) async {
    try {
      // Use REAL traffic service
      final trafficData = await TrafficService.getRealTrafficData(
        originLat: originLat,
        originLng: originLng,
        destLat: destLat,
        destLng: destLng,
      );

      if (trafficData != null) {
        // Convert hex color to Color object
        final colorHex = trafficData['route_color'] as String;
        final color = _hexToColor(colorHex);

        return {
          'traffic_level': trafficData['traffic_level'],
          'delay_minutes': trafficData['delay_minutes'],
          'route_color': color,
          'is_real_data': true,
        };
      }

      // Fallback to realistic Lebanon traffic simulation
      print(
        '⚠️ Using realistic Lebanon traffic simulation (real API data not available)',
      );
      await Future.delayed(const Duration(milliseconds: 500));

      // More realistic traffic simulation for Lebanon
      final now = DateTime.now();
      final hour = now.hour;

      // Peak traffic hours in Lebanon (morning 7-9, evening 5-7)
      double trafficLevel;
      if ((hour >= 7 && hour <= 9) || (hour >= 17 && hour <= 19)) {
        // Peak hours - higher chance of traffic
        trafficLevel =
            0.6 + (DateTime.now().millisecond % 40) / 100.0; // 0.6 to 1.0
      } else if (hour >= 10 && hour <= 16) {
        // Daytime - moderate traffic
        trafficLevel =
            0.3 + (DateTime.now().millisecond % 30) / 100.0; // 0.3 to 0.6
      } else {
        // Night time - low traffic
        trafficLevel =
            0.1 + (DateTime.now().millisecond % 20) / 100.0; // 0.1 to 0.3
      }

      return {
        'traffic_level': trafficLevel,
        'delay_minutes': (trafficLevel * 15).round(),
        'route_color': _getTrafficColor(trafficLevel),
        'note': 'SIMULATED - REALISTIC LEBANON TRAFFIC',
      };
    } catch (e) {
      print('❌ Error getting traffic data: $e');
      return null;
    }
  }

  // Convert hex color string to Color object
  Color _hexToColor(String hex) {
    hex = hex.replaceAll('#', '');
    return Color(int.parse('FF${hex}', radix: 16));
  }

  // Get color based on traffic level
  Color _getTrafficColor(double trafficLevel) {
    if (trafficLevel < 0.3) {
      return Colors.green; // No traffic
    } else if (trafficLevel < 0.7) {
      return Colors.orange; // Moderate traffic
    } else {
      return Colors.red; // Heavy traffic
    }
  }

  void _showDriverSelectionDialog() async {
    if (_availableDrivers.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No drivers available.')));
      return;
    }
    final selected = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Select a Driver'),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _availableDrivers.length,
              itemBuilder: (context, index) {
                final driver = _availableDrivers[index];
                final distance = driver['distance'] as double?;
                final isTooFar = distance != null && distance >= 3.0;

                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        isTooFar
                            ? Colors.orange
                            : (index == 0 ? Colors.green : Colors.blue),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(
                    driver['name'] ?? 'Unknown',
                    style: TextStyle(
                      color: isTooFar ? Colors.orange[800] : null,
                      fontWeight: isTooFar ? FontWeight.bold : null,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Phone: ${driver['phone']}',
                        style: TextStyle(
                          color: isTooFar ? Colors.orange[600] : null,
                        ),
                      ),
                      if (distance != null)
                        Text(
                          isTooFar
                              ? 'Distance: ${distance.toStringAsFixed(2)} km - Far away (selectable)'
                              : 'Distance: ${distance.toStringAsFixed(2)} km',
                          style: TextStyle(
                            color:
                                isTooFar
                                    ? Colors.orange
                                    : (index == 0
                                        ? Colors.green
                                        : Colors.grey[600]),
                            fontWeight:
                                isTooFar
                                    ? FontWeight.bold
                                    : (index == 0
                                        ? FontWeight.bold
                                        : FontWeight.normal),
                          ),
                        ),
                    ],
                  ),
                  onTap:
                      () => Navigator.of(
                        context,
                      ).pop(driver), // Allow selecting any driver
                );
              },
            ),
          ),
        );
      },
    );
    if (selected != null) {
      setState(() {
        _selectedDriver = selected;
      });
    }
  }

  // Call _showDriverSelectionDialog before booking a ride, and require _selectedDriver to be set.

  Future<void> _bookRide() async {
    print('Book ride function called');

    // Check if we have valid locations first
    if (_stops.isEmpty || _stops.first.prediction == null) {
      print('Returning early: No pickup location selected!');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a pickup location.')),
      );
      return;
    }

    if (_stops.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select pickup and dropoff locations.'),
        ),
      );
      return;
    }

    // Validate scheduled time if set
    if (_scheduledTime != null) {
      final now = DateTime.now();
      if (_scheduledTime!.isBefore(now)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cannot schedule rides for past times. Please select a future time.',
            ),
          ),
        );
        return;
      }

      // Check if it's at least 15 minutes in the future
      final minimumTime = now.add(const Duration(minutes: 15));
      if (_scheduledTime!.isBefore(minimumTime)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please schedule rides at least 15 minutes in advance.',
            ),
          ),
        );
        return;
      }
    }

    final pickup = _stops.first.prediction;
    final dropoff = _stops.last.prediction;
    print('=== BOOKING DEBUG ===');
    print('Number of stops: ${_stops.length}');
    print('Pickup prediction: $pickup');
    print('Dropoff prediction: $dropoff');
    print('Pickup description: "${pickup?.description}"');
    print('Dropoff description: "${dropoff?.description}"');
    print('Pickup lat/lng: ${pickup?.lat}/${pickup?.lng}');
    print('Dropoff lat/lng: ${dropoff?.lat}/${dropoff?.lng}');

    if (pickup == null || dropoff == null) {
      print('Returning early: Pickup or dropoff prediction is null.');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select valid locations.')),
      );
      return;
    }

    // Ensure we have valid location strings
    final pickupLocation = pickup.description?.trim();
    final dropoffLocation = dropoff.description?.trim();

    print('Trimmed pickup location: "$pickupLocation"');
    print('Trimmed dropoff location: "$dropoffLocation"');

    // Fallback: use controller text if prediction description is empty
    final finalPickupLocation =
        (pickupLocation == null || pickupLocation.isEmpty)
            ? _controllers[0].text.trim()
            : pickupLocation;
    final finalDropoffLocation =
        (dropoffLocation == null || dropoffLocation.isEmpty)
            ? _controllers[1].text.trim()
            : dropoffLocation;

    print('Final pickup location: "$finalPickupLocation"');
    print('Final dropoff location: "$finalDropoffLocation"');

    if (finalPickupLocation.isEmpty || finalDropoffLocation.isEmpty) {
      print('Returning early: Final pickup or dropoff location is empty.');
      print('Final pickup location empty: ${finalPickupLocation.isEmpty}');
      print('Final dropoff location empty: ${finalDropoffLocation.isEmpty}');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select valid locations with proper addresses.'),
        ),
      );
      return;
    }

    final stops =
        _stops
            .sublist(1, _stops.length - 1)
            .where((s) => s.prediction != null)
            .map(
              (s) => {
                'latitude': double.parse(s.prediction!.lat!),
                'longitude': double.parse(s.prediction!.lng!),
              },
            )
            .toList();

    // Convert scheduled time to UTC before sending
    // Since we're in UTC+3, we need to subtract 3 hours to get UTC time
    final scheduledTimeUTC = _scheduledTime?.subtract(
      Duration(hours: DateTime.now().timeZoneOffset.inHours),
    );
    print('DEBUG - Original scheduled time (local): ${_scheduledTime}');
    print('DEBUG - Converted to UTC: ${scheduledTimeUTC}');

    // Get GPS coordinates from predictions
    final pickupLat = pickup.lat != null ? double.tryParse(pickup.lat!) : null;
    final pickupLng = pickup.lng != null ? double.tryParse(pickup.lng!) : null;
    final dropoffLat =
        dropoff.lat != null ? double.tryParse(dropoff.lat!) : null;
    final dropoffLng =
        dropoff.lng != null ? double.tryParse(dropoff.lng!) : null;

    final body = {
      'pickup_location': finalPickupLocation,
      'dropoff_location': finalDropoffLocation,
      'pickup_latitude': pickupLat,
      'pickup_longitude': pickupLng,
      'destination_latitude': dropoffLat,
      'destination_longitude': dropoffLng,
      'scheduled_at': scheduledTimeUTC?.toIso8601String(), // UTC time
      'current_time': DateTime.now().toUtc().toIso8601String(), // UTC time
      'timezone_offset':
          DateTime.now().timeZoneOffset.inHours, // Send timezone offset
      'vehicle_type': 'standard', // Or let user choose
      'payment_method': 'cash', // Or let user choose
      'stops': stops,
      // Remove driver_id - let driver accept the request instead
    };

    print('Sending booking request with body: ${jsonEncode(body)}');

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');

    print('DEBUG - Token: ${token != null ? "Present" : "Missing"}');

    final response = await http.post(
      Uri.parse('http://192.168.10.60:8000/api/ride/book'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );

    print('DEBUG - Response status: ${response.statusCode}');
    print('DEBUG - Response body: ${response.body}');

    if (response.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ride request created! Drivers will be notified.'),
        ),
      );
      // Clear the selected driver since we're not assigning one immediately
      setState(() {
        _selectedDriver = null;
      });
    } else if (response.statusCode == 404) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Route not found. Please check your connection.'),
        ),
      );
    } else if (response.statusCode == 401) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Authentication failed. Please login again.'),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to create ride request: ${response.body}'),
        ),
      );
    }
  }

  Future<void> _drawRoute() async {
    _markers.clear();
    _polylines.clear();
    List<LatLng> routePoints = [];

    print('🗺️ Drawing route - Tracking active: $_isTrackingActive');
    print('🗺️ Active ride: ${_activeRide != null ? "Present" : "None"}');
    print(
      '🗺️ Driver location: ${_driverLocation != null ? "Present" : "None"}',
    );

    print('--- Drawing Markers ---');

    // If tracking is active, use active ride coordinates for route
    if (_isTrackingActive && _activeRide != null) {
      print('🗺️ Using active ride coordinates for route');

      // Get pickup coordinates from active ride
      double pickupLat = 0.0;
      double pickupLng = 0.0;
      double dropoffLat = 0.0;
      double dropoffLng = 0.0;

      if (_activeRide!['pickup_latitude'] is String) {
        pickupLat = double.tryParse(_activeRide!['pickup_latitude']) ?? 0.0;
      } else {
        pickupLat = (_activeRide!['pickup_latitude'] as num).toDouble();
      }

      if (_activeRide!['pickup_longitude'] is String) {
        pickupLng = double.tryParse(_activeRide!['pickup_longitude']) ?? 0.0;
      } else {
        pickupLng = (_activeRide!['pickup_longitude'] as num).toDouble();
      }

      if (_activeRide!['destination_latitude'] is String) {
        dropoffLat =
            double.tryParse(_activeRide!['destination_latitude']) ?? 0.0;
      } else {
        dropoffLat = (_activeRide!['destination_latitude'] as num).toDouble();
      }

      if (_activeRide!['destination_longitude'] is String) {
        dropoffLng =
            double.tryParse(_activeRide!['destination_longitude']) ?? 0.0;
      } else {
        dropoffLng = (_activeRide!['destination_longitude'] as num).toDouble();
      }

      // Add pickup and dropoff points for route
      routePoints.add(LatLng(pickupLat, pickupLng));
      routePoints.add(LatLng(dropoffLat, dropoffLng));

      print('🗺️ Route points added:');
      print('   Pickup: $pickupLat, $pickupLng');
      print('   Dropoff: $dropoffLat, $dropoffLng');
      print('   Total route points: ${routePoints.length}');

      // Ensure we have valid coordinates before proceeding
      if (pickupLat == 0.0 && pickupLng == 0.0) {
        print('❌ Invalid pickup coordinates, using stops instead');
        // Fallback to using stops if active ride coordinates are invalid
        for (int i = 0; i < _stops.length; i++) {
          var stop = _stops[i];
          if (stop.prediction != null &&
              stop.prediction!.lat != null &&
              stop.prediction!.lng != null) {
            var lat = double.tryParse(stop.prediction!.lat!);
            var lng = double.tryParse(stop.prediction!.lng!);
            if (lat != null && lng != null) {
              routePoints[i] = LatLng(lat, lng);
            }
          }
        }
      }

      // Add pickup marker
      _markers.add(
        Marker(
          markerId: const MarkerId('active_pickup'),
          position: LatLng(pickupLat, pickupLng),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueGreen,
          ),
          infoWindow: InfoWindow(
            title: 'Pickup Location',
            snippet: _activeRide!['pickup_location'],
          ),
        ),
      );

      // Add dropoff marker
      _markers.add(
        Marker(
          markerId: const MarkerId('active_dropoff'),
          position: LatLng(dropoffLat, dropoffLng),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          infoWindow: InfoWindow(
            title: 'Dropoff Location',
            snippet: _activeRide!['dropoff_location'],
          ),
        ),
      );

      print('🗺️ Added active ride markers:');
      print('   Pickup: $pickupLat, $pickupLng');
      print('   Dropoff: $dropoffLat, $dropoffLng');
    } else {
      // Use stops for route when not tracking
      for (int i = 0; i < _stops.length; i++) {
        print(
          'Stop $i: ${_stops[i].prediction?.description} | lat: ${_stops[i].prediction?.lat} | lng: ${_stops[i].prediction?.lng}',
        );
        var stop = _stops[i];
        if (stop.prediction != null &&
            stop.prediction!.lat != null &&
            stop.prediction!.lng != null) {
          var lat = double.tryParse(stop.prediction!.lat!);
          var lng = double.tryParse(stop.prediction!.lng!);
          if (lat != null && lng != null) {
            routePoints.add(LatLng(lat, lng));
            BitmapDescriptor icon;
            if (i == 0) {
              icon = BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueGreen,
              ); // Pickup
            } else if (i == _stops.length - 1) {
              icon = BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueRed,
              ); // Dropoff
            } else {
              icon = BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueYellow,
              ); // Stop
            }
            _markers.add(
              Marker(
                markerId: MarkerId(stop.id),
                position: LatLng(lat, lng),
                infoWindow: InfoWindow(title: stop.prediction!.description),
                icon: icon,
              ),
            );
          }
        }
      }
    }

    // Add driver marker if tracking is active
    print('🔍 Driver marker debug:');
    print('   _isTrackingActive: $_isTrackingActive');
    print('   _driverLocation: $_driverLocation');
    print('   _activeRide: $_activeRide');

    if (_isTrackingActive && _driverLocation != null) {
      print('✅ Adding driver marker to map');
      print(
        '   Driver position: ${_driverLocation!['latitude']}, ${_driverLocation!['longitude']}',
      );
      print('   Total markers: ${_markers.length + 1}');

      // Handle both string and double types for latitude/longitude
      double driverLat = 0.0;
      double driverLng = 0.0;

      if (_driverLocation!['latitude'] is String) {
        driverLat = double.tryParse(_driverLocation!['latitude']) ?? 0.0;
      } else {
        driverLat = (_driverLocation!['latitude'] as num).toDouble();
      }

      if (_driverLocation!['longitude'] is String) {
        driverLng = double.tryParse(_driverLocation!['longitude']) ?? 0.0;
      } else {
        driverLng = (_driverLocation!['longitude'] as num).toDouble();
      }

      _markers.add(
        Marker(
          markerId: const MarkerId('driver'),
          position: LatLng(driverLat, driverLng),
          icon: _driverMarker,
          infoWindow: InfoWindow(
            title: _activeRide?['driver_name'] ?? 'Driver',
            snippet: 'Speed: ${_formatSpeed(_driverLocation!['speed'])} km/h',
          ),
        ),
      );
      print('✅ Driver marker added successfully');
    } else {
      print('❌ Not adding driver marker:');
      print('   _isTrackingActive: $_isTrackingActive');
      print('   _driverLocation is null: ${_driverLocation == null}');
    }

    // Note: Pickup and dropoff markers are now added in the route drawing section above

    // Always draw route if we have pickup and dropoff points, regardless of tracking status
    if (routePoints.length > 1) {
      print('🗺️ Drawing route between ${routePoints.length} points');
      print(
        '🗺️ Origin: ${routePoints.first.latitude}, ${routePoints.first.longitude}',
      );
      print(
        '🗺️ Destination: ${routePoints.last.latitude}, ${routePoints.last.longitude}',
      );

      // Try as named parameter
      PolylineResult result = await polylinePoints.getRouteBetweenCoordinates(
        request: PolylineRequest(
          origin: PointLatLng(
            routePoints.first.latitude,
            routePoints.first.longitude,
          ),
          destination: PointLatLng(
            routePoints.last.latitude,
            routePoints.last.longitude,
          ),
          mode: TravelMode.driving,
          wayPoints:
              routePoints.length > 2
                  ? routePoints
                      .sublist(1, routePoints.length - 1)
                      .map(
                        (p) => PolylineWayPoint(
                          location: "${p.latitude},${p.longitude}",
                        ),
                      )
                      .toList()
                  : [],
        ),
      );
      // If the above fails, try as positional argument:
      // PolylineResult result = await polylinePoints.getRouteBetweenCoordinates(
      //   PolylineRequest(
      //     origin: PointLatLng(routePoints.first.latitude, routePoints.first.longitude),
      //     destination: PointLatLng(routePoints.last.latitude, routePoints.last.longitude),
      //     mode: TravelMode.driving,
      //   ),
      // );
      print('PolylineResult status: ${result.status}');
      print('PolylineResult errorMessage: ${result.errorMessage}');
      print('PolylineResult points: ${result.points}');

      if (result.points.isNotEmpty) {
        print('✅ Route drawn successfully with ${result.points.length} points');

        // Get traffic data for route
        _trafficData = await _getTrafficData(
          routePoints.first.latitude,
          routePoints.first.longitude,
          routePoints.last.latitude,
          routePoints.last.longitude,
        );

        _polylines.add(
          Polyline(
            polylineId: const PolylineId('route'),
            color: _trafficData?['route_color'] ?? Colors.blueAccent,
            points:
                result.points
                    .map((p) => LatLng(p.latitude, p.longitude))
                    .toList(),
            width: 6,
          ),
        );

        // Show traffic info
        if (_trafficData != null) {
          print('🚦 Traffic level: ${_trafficData!['traffic_level']}');
          print('🚦 Delay: ${_trafficData!['delay_minutes']} minutes');
        }
      } else {
        print('❌ No route points returned from Google Maps API');
        print('❌ Status: ${result.status}');
        print('❌ Error: ${result.errorMessage}');
      }

      final GoogleMapController controller = await _controller.future;

      // Include driver location in bounds if tracking is active
      List<LatLng> allPoints = List.from(routePoints);
      if (_isTrackingActive && _driverLocation != null) {
        // Handle both string and double types for driver location
        double driverLat = 0.0;
        double driverLng = 0.0;

        if (_driverLocation!['latitude'] is String) {
          driverLat = double.tryParse(_driverLocation!['latitude']) ?? 0.0;
        } else {
          driverLat = (_driverLocation!['latitude'] as num).toDouble();
        }

        if (_driverLocation!['longitude'] is String) {
          driverLng = double.tryParse(_driverLocation!['longitude']) ?? 0.0;
        } else {
          driverLng = (_driverLocation!['longitude'] as num).toDouble();
        }

        allPoints.add(LatLng(driverLat, driverLng));
        print(
          '🗺️ Including driver location in map bounds: $driverLat, $driverLng',
        );
      }

      LatLngBounds bounds = _boundsFromLatLngList(allPoints);
      controller.animateCamera(CameraUpdate.newLatLngBounds(bounds, 100.0));
    } else if (routePoints.length == 1) {
      final GoogleMapController controller = await _controller.future;
      controller.animateCamera(
        CameraUpdate.newLatLngZoom(routePoints.first, 15),
      );
    }
    setState(() {});
  }

  LatLngBounds _boundsFromLatLngList(List<LatLng> list) {
    double? x0, x1, y0, y1;
    for (LatLng latLng in list) {
      if (x0 == null) {
        x0 = x1 = latLng.latitude;
        y0 = y1 = latLng.longitude;
      } else {
        if (latLng.latitude > x1!) x1 = latLng.latitude;
        if (latLng.latitude < x0) x0 = latLng.latitude;
        if (latLng.longitude > y1!) y1 = latLng.longitude;
        if (latLng.longitude < y0!) y0 = latLng.longitude;
      }
    }
    return LatLngBounds(
      northeast: LatLng(x1!, y1!),
      southwest: LatLng(x0!, y0!),
    );
  }

  void _showTrackingInfo() {
    if (_activeRide == null) return;

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Live Tracking Active'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Driver: ${_activeRide!['driver_name']}'),
                Text('Ride ID: #${_activeRide!['ride_id']}'),
                Text('ETA: $_eta'),
                Text('Distance: $_distance'),
                const SizedBox(height: 16),
                const Text(
                  'Your driver is being tracked in real-time on the map above.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  Navigator.pop(context);
                  print('🔍 Find Driver button pressed');

                  // Show loading indicator
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Row(
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 12),
                          Text('Finding driver...'),
                        ],
                      ),
                      duration: Duration(seconds: 2),
                    ),
                  );

                  // Wait a bit for the dialog to close
                  await Future.delayed(const Duration(milliseconds: 300));

                  // Center map on driver
                  await _centerMapOnDriverLocationWithRoute();

                  // Show success message
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Driver location found!'),
                      backgroundColor: Colors.green,
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                child: const Text('Find Driver'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
    );
  }

  void _showRideAcceptedNotification(Map<String, dynamic> activeRide) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.motorcycle, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Driver ${activeRide['driver_name']} accepted your ride!',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Text(
                    'Live tracking started on the map',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'View',
          textColor: Colors.white,
          onPressed: () {
            // The tracking is already active, just show the info
            _showTrackingInfo();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: _buildAppBar(),
      body: _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF3498DB).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.motorcycle,
              color: Color(0xFF3498DB),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          const Text(
            'SpeedGo',
            style: TextStyle(
              color: Color(0xFF2C3E50),
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          onPressed:
              _isTrackingActive
                  ? () => _showTrackingInfo()
                  : () => Navigator.pushNamed(context, '/active-rides'),
          icon: Icon(
            _isTrackingActive ? Icons.location_on : Icons.location_on,
            color: _isTrackingActive ? Colors.green : const Color(0xFF3498DB),
            size: 20,
          ),
          tooltip:
              _isTrackingActive ? 'Live Tracking Active' : 'Track My Rides',
        ),
        IconButton(
          onPressed: () async {
            print('🔄 Manual refresh triggered');
            await _checkForActiveRides();
            await _refreshActiveRides();

            // Always redraw route after refresh to ensure it's visible
            _drawRoute();

            // If tracking is active, center map with route after refresh
            if (_isTrackingActive && _driverLocation != null) {
              Future.delayed(const Duration(seconds: 1), () {
                _centerMapOnDriverLocationWithRoute();
              });
            }
          },
          icon: const Icon(Icons.refresh, color: Color(0xFF3498DB), size: 20),
          tooltip: 'Refresh Active Rides',
        ),
        IconButton(
          onPressed: () => Navigator.pushNamed(context, '/profile'),
          icon: const Icon(Icons.person, color: Color(0xFF3498DB), size: 20),
        ),
        const SizedBox(width: 8),
        IconButton(
          onPressed: _showLogoutDialog,
          icon: const Icon(Icons.logout, color: Color(0xFFE74C3C), size: 20),
        ),
      ],
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Logout',
            style: TextStyle(
              color: Color(0xFF2C3E50),
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: const Text(
            'Are you sure you want to logout?',
            style: TextStyle(color: Color(0xFF7F8C8D), fontSize: 16),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Color(0xFF7F8C8D), fontSize: 16),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _logout();
              },
              child: const Text(
                'Logout',
                style: TextStyle(
                  color: Color(0xFFE74C3C),
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _logout() {
    context.read<AuthBloc>().add(LogoutRequested());
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  Widget _buildBody() {
    return Stack(
      children: [
        // Map
        Container(
          width: double.infinity,
          height: double.infinity,
          child: GoogleMap(
            onMapCreated: (GoogleMapController controller) {
              print('🗺️ GoogleMap onMapCreated called');
              _controller.complete(controller);
              // Center map on user's location after map is created
              _centerMapOnUserLocation();
            },
            onCameraMove: (position) {
              // Debug camera movement (commented out to reduce console spam)
              // print('🗺️ Camera moved to: ${position.target.latitude}, ${position.target.longitude}');
            },
            initialCameraPosition: _kGooglePlex,
            markers: _markers,
            polylines: _polylines,
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
          ),
        ),

        // Ride Booking Panel
        SlidingUpPanel(
          controller: _panelController,
          minHeight: 100,
          maxHeight: MediaQuery.of(context).size.height * 0.8,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          backdropEnabled: true,
          backdropOpacity: 0.3,
          backdropColor: const Color(0xFF2C3E50),
          panel: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Column(
              children: [
                // Panel Handle
                Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0E0E0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),

                // Panel Content
                Expanded(
                  child: RideBookingPanel(
                    stops: _stops,
                    controllers: _controllers,
                    onStopSelected: _onStopSelected,
                    onAddStop: _addStop,
                    onGetFare: _getFare,
                    onBookRide: _bookRide,
                    onScheduledTimeChanged: (time) {
                      setState(() {
                        _scheduledTime = time;
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
        ),

        // My Location Button
        Positioned(
          bottom: 120,
          right: 16,
          child: FloatingActionButton(
            onPressed: _determinePosition,
            backgroundColor: Colors.white,
            child: const Icon(Icons.my_location, color: Color(0xFF3498DB)),
          ),
        ),

        // Small tracking indicator (when tracking is active)
        if (_isTrackingActive && _activeRide != null)
          Positioned(
            top: 100,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.green,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.motorcycle, color: Colors.white, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'Live',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Traffic toggle button
        Positioned(
          top: 150,
          right: 16,
          child: GestureDetector(
            onTap: () {
              setState(() {
                _isTrafficEnabled = !_isTrafficEnabled;
              });
              if (_isTrafficEnabled) {
                _drawRoute(); // Redraw route with traffic
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _isTrafficEnabled ? Colors.orange : Colors.grey,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.traffic, color: Colors.white, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    _isTrafficEnabled ? 'Traffic ON' : 'Traffic OFF',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
