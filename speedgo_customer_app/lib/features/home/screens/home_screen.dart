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
import '../../../services/geocoding_service.dart';
import '../../../services/notification_service.dart';
import '../../notifications/services/notification_service.dart'
    as notification_service;
import '../../notifications/screens/notifications_screen.dart';
import '../../../config/api_constants.dart';
import '../../chat/services/chat_service.dart';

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
  bool _isTrafficEnabled = true; // Traffic automatically ON
  List<Map<String, dynamic>> _availableDrivers = [];
  Map<String, dynamic>? _selectedDriver;
  DateTime? _scheduledTime;

  // Route information
  Map<String, dynamic>? _routeInfo;
  Map<String, dynamic>? _selectedAIRoute;
  int _mapRebuildKey = 0; // Force map rebuild when routes change

  // AI Fare Data
  Map<String, dynamic>? _currentAIFareData;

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
  Timer? _immediatePollingTimer;
  Timer? _rideCompletionCheckTimer;
  Map<String, dynamic>? _activeRide;
  Map<String, dynamic>? _driverLocation;
  String _eta = '';
  String _distance = '';
  Map<String, dynamic>?
  _pendingRide; // Track pending ride (booked but no driver accepted)
  LatLng? _currentPosition; // Store user's current position

  // Notification service for storing notifications
  final notification_service.NotificationService _notificationService =
      notification_service.NotificationService();
  int _unreadCount = 0;
  bool _refreshingActiveRides = false;
  DateTime? _nextActiveRefreshAt;

  static const CameraPosition _kGooglePlex = CameraPosition(
    target: LatLng(33.8935, 35.5018), // Beirut, Lebanon
    zoom: 12.0,
  );

  @override
  void initState() {
    super.initState();
    print('🗺️ HomeScreen initState called');
    _setMarkerIcons();
    _addInitialStops();
    _determinePosition();
    _checkForActiveRides();
    _startRideCheckTimer();
    _testGoogleMapsApi(); // Test API key

    // Connect chat service to home screen methods for UI clearing
    _connectChatService();
    _loadUnreadCount();

    // Set up periodic unread count refresh - faster for testing
    Timer.periodic(const Duration(seconds: 2), (timer) {
      if (mounted) {
        _loadUnreadCount();
      }
    });
  }

  Future<void> _loadUnreadCount() async {
    final count = await _notificationService.getUnreadCount();
    setState(() {
      _unreadCount = count;
    });
  }

  // Test Google Maps API key
  Future<void> _testGoogleMapsApi() async {
    try {
      print('🗺️ Testing Google Maps API key...');
      final apiKey = "AIzaSyDUAPMhKz0uqqwkVoWTdwpb0U9QSlpYHqE";
      final url =
          "https://maps.googleapis.com/maps/api/geocode/json?address=Beirut,Lebanon&key=$apiKey";
      final response = await http.get(Uri.parse(url));
      print('🗺️ Google Maps API test response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print('✅ Google Maps API response: ${data['status']}');
        if (data['status'] == 'OK') {
          print('✅ Google Maps API key is working correctly!');
          print(
            '📍 Test location found: ${data['results'][0]['formatted_address']}',
          );
        } else {
          print('❌ Google Maps API error: ${data['status']}');
          if (data['error_message'] != null) {
            print('❌ Error message: ${data['error_message']}');
          }
        }
      } else {
        print('❌ Google Maps API HTTP error - Status: ${response.statusCode}');
        print('❌ Response: ${response.body}');
      }
    } catch (e) {
      print('❌ Google Maps API test failed: $e');
    }
  }

  // Center map on user's location when map is ready
  Future<void> _centerMapOnUserLocation() async {
    try {
      Position position = await Geolocator.getCurrentPosition();

      // Store current position for later use
      _currentPosition = LatLng(position.latitude, position.longitude);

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
    _checkForRejectedRides();
  }

  @override
  void dispose() {
    for (var controller in _controllers) {
      controller.dispose();
    }
    _trackingTimer?.cancel();
    _rideCheckTimer?.cancel();
    _immediatePollingTimer?.cancel();
    _rideCompletionCheckTimer?.cancel();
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

  void _removeStop(int index) {
    // Don't allow removing pickup (index 0) or dropoff (last index)
    if (index == 0 || index == _stops.length - 1) {
      print('❌ Cannot remove pickup or dropoff locations');
      return;
    }

    setState(() {
      // Remove the stop and its controller
      _stops.removeAt(index);
      _controllers.removeAt(index);

      // Clear the stop marker from map
      _clearStopMarker(index);

      // Redraw route without this stop
      _drawRoute();

      print('✅ Stop $index removed successfully');
    });
  }

  void _clearStopMarker(int index) {
    // Remove marker for the specific stop
    final stopId = 'stop_$index';
    _markers.removeWhere((marker) => marker.markerId.value == stopId);

    // Rebuild map to reflect changes
    setState(() {
      _mapRebuildKey++;
    });

    print('📍 Stop marker $index cleared from map');
  }

  // Methods for chat service to call when clearing UI after ride cancellation
  void _clearPickupDropoffForChat() {
    setState(() {
      // Clear pickup and dropoff locations
      if (_stops.isNotEmpty) {
        _stops[0].prediction = null; // Clear pickup
        if (_stops.length > 1) {
          _stops[_stops.length - 1].prediction = null; // Clear dropoff
        }
      }

      // Clear controllers
      if (_controllers.isNotEmpty) {
        _controllers[0].clear(); // Clear pickup
        if (_controllers.length > 1) {
          _controllers[_controllers.length - 1].clear(); // Clear dropoff
        }
      }

      print('📍 Home: Pickup/dropoff cleared for chat service');
    });
  }

  void _clearAllStopsForChat() {
    setState(() {
      // Keep only pickup and dropoff, remove all middle stops
      while (_stops.length > 2) {
        _stops.removeAt(1); // Remove middle stops
        _controllers.removeAt(1);
      }

      print('📍 Home: All middle stops cleared for chat service');
    });
  }

  void _clearRouteForChat() {
    setState(() {
      _polylines.clear();
      _routeInfo = null;
      _selectedAIRoute = null;
      _mapRebuildKey++;

      print('🛣️ Home: Route cleared for chat service');
    });
  }

  void _clearMarkersForChat() {
    setState(() {
      _markers.clear();
      _mapRebuildKey++;

      print('📍 Home: All markers cleared for chat service');
    });
  }

  // Connect chat service to home screen methods for UI clearing
  void _connectChatService() {
    try {
      // Import chat service and connect it
      // This will be called when chat service needs to clear UI
      print('🔗 Home: Chat service connection method called');

      // TODO: Import and connect to actual chat service
      // ChatService().connectToHomeScreen(
      //   clearPickupDropoff: _clearPickupDropoffForChat,
      //   clearAllStops: _clearAllStopsForChat,
      //   clearRoute: _clearRouteForChat,
      //   clearMarkers: _clearMarkersForChat,
      // );
    } catch (e) {
      print('❌ Home: Error connecting to chat service: $e');
    }
  }

  // Start chat service for active ride
  Future<void> _startChatServiceForRide() async {
    try {
      if (_activeRide != null) {
        print('💬 Starting chat service for ride: ${_activeRide!['ride_id']}');

        // Import and start chat service
        final chatService = ChatService();
        await chatService.initializeChat(
          _activeRide!['ride_id'].toString(),
          _activeRide!['customer_id']?.toString() ?? '',
        );

        print('✅ Chat service started successfully');
      }
    } catch (e) {
      print('❌ Error starting chat service: $e');
    }
  }

  // Stop chat service when ride ends
  void _stopChatService() {
    try {
      print('💬 Stopping chat service');
      final chatService = ChatService();
      chatService.disconnect();
      print('✅ Chat service stopped successfully');
    } catch (e) {
      print('❌ Error stopping chat service: $e');
    }
  }

  // Method to capture AI fare data
  void _onAIFareCalculated(Map<String, dynamic> fareData) {
    setState(() {
      _currentAIFareData = fareData;
    });
    print('💰 AI Fare captured: \$${fareData['ai_fare']?.toStringAsFixed(2)}');
  }

  // Clear map after ride completion or cancellation
  void _clearMapAfterRideCompletion() {
    try {
      print('🗺️ CUSTOMER: Clearing map after ride completion/cancellation');

      // Clear all markers
      _markers.clear();

      // Clear all polylines
      _polylines.clear();

      // Clear driver location
      _driverLocation = null;

      // Clear ETA and distance
      _eta = '';
      _distance = '';

      // Clear input fields (pickup/dropoff locations)
      if (_stops.isNotEmpty) {
        _stops[0].prediction = null; // Clear pickup
        if (_stops.length > 1) {
          _stops[_stops.length - 1].prediction = null; // Clear dropoff
        }
      }

      // Clear text controllers
      if (_controllers.isNotEmpty) {
        _controllers[0].clear(); // Clear pickup
        if (_controllers.length > 1) {
          _controllers[_controllers.length - 1].clear(); // Clear dropoff
        }
      }

      // Clear route info
      _routeInfo = null;
      _selectedAIRoute = null;

      // Reset map to user location if available
      if (_currentPosition != null) {
        _controller.future.then((GoogleMapController controller) {
          controller.animateCamera(
            CameraUpdate.newLatLngZoom(
              LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
              15,
            ),
          );
        });
      }

      // Force UI rebuild
      setState(() {
        _mapRebuildKey++;
      });

      print('✅ CUSTOMER: Map and input fields cleared successfully');
    } catch (e) {
      print('❌ CUSTOMER: Error clearing map: $e');
    }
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

      // Store current position for later use
      _currentPosition = LatLng(position.latitude, position.longitude);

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

      // Use our geocoding service for better address resolution
      try {
        String address = await GeocodingService.getAddressFromCoordinates(
          position.latitude,
          position.longitude,
        );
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
      } catch (e) {
        print('❌ Error getting address from coordinates: $e');
        // Fallback to basic placemark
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
      }
    } catch (e) {
      print('❌ Error getting position: $e');
    }
  }

  Future<Map<String, dynamic>?> getPlaceDetails(String placeId) async {
    final apiKey = "AIzaSyDUAPMhKz0uqqwkVoWTdwpb0U9QSlpYHqE";
    final url =
        "https://maps.googleapis.com/maps/api/place/details/json?place_id=$placeId&key=$apiKey";
    final response = await http
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 8)); // Reduced from 30s to 8s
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

    // Get coordinates from prediction
    double? lat =
        prediction.lat != null ? double.tryParse(prediction.lat!) : null;
    double? lng =
        prediction.lng != null ? double.tryParse(prediction.lng!) : null;

    // Try to get more detailed coordinates if we have a place_id
    if (prediction.placeId != null && prediction.placeId!.isNotEmpty) {
      final details = await getPlaceDetails(prediction.placeId!);
      if (details != null) {
        lat = details['lat'];
        lng = details['lng'];
        print('Got detailed coordinates: $lat, $lng');
      }
    }

    // Use geocoding service to get a readable address
    String readableAddress = prediction.description ?? "Unknown Location";
    if (lat != null && lng != null) {
      try {
        readableAddress = await GeocodingService.getAddressFromCoordinates(
          lat,
          lng,
        );
        print('Geocoded address: $readableAddress');
      } catch (e) {
        print('Geocoding failed: $e');
        // Fallback to original description if geocoding fails
        readableAddress = prediction.description ?? "Unknown Location";
      }
    }

    // Set the prediction with the readable address
    setState(() {
      _stops[index].prediction = Prediction.fromJson({
        "description": readableAddress,
        "place_id": prediction.placeId ?? "",
        "lat": lat?.toString() ?? "0",
        "lng": lng?.toString() ?? "0",
        "types": prediction.types ?? [],
      });
    });

    // Update the controller text with the readable address
    _controllers[index].text = readableAddress;

    print('Updated prediction for stop $index with readable address');
    print('Updated controller text: "${_controllers[index].text}"');

    // Clear the previously selected AI route when pickup/dropoff locations change
    // This ensures that when locations change, we don't show the old route
    if (_selectedAIRoute != null) {
      print('🗺️ Clearing previously selected AI route due to location change');
      setState(() {
        _selectedAIRoute = null;
        _mapRebuildKey++; // Force map rebuild
      });
    }

    _drawRoute();
  }

  void _onAIRouteSelected(Map<String, dynamic> selectedRoute) {
    print('🗺️ AI Route selected in home screen: ${selectedRoute['route_id']}');
    print('   Distance: ${selectedRoute['distance'].toStringAsFixed(1)}km');
    print('   Duration: ${selectedRoute['duration'].toStringAsFixed(0)}min');
    print('   Pickup: ${selectedRoute['pickup'] ?? 'N/A'}');
    print('   Dropoff: ${selectedRoute['dropoff'] ?? 'N/A'}');

    // Store the selected AI route
    _selectedAIRoute = selectedRoute;

    // Force map rebuild to ensure visual update
    setState(() {
      _mapRebuildKey++;
    });

    // Draw the real Google Maps route with traffic using the selected route's polyline
    _drawRealRouteWithTraffic(selectedRoute);
  }

  void _getFare() {
    // We will implement this next
    print("Getting fare for ${_stops.length} stops");
  }

  Future<void> _fetchAvailableDrivers(LatLng pickupLocation) async {
    print(
      'Pickup location: ${pickupLocation.latitude}, ${pickupLocation.longitude}',
    ); // Debug print
    final response = await http
        .get(Uri.parse('${ApiConstants.driverUrl}/drivers'))
        .timeout(const Duration(seconds: 8)); // Reduced from 30s to 8s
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
      final token = prefs.getString('auth_token');

      if (token == null) {
        print('❌ No token found');
        return;
      }

      final response = await http
          .get(
            Uri.parse(ApiConstants.customerActiveRidesUrl),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          )
          .timeout(
            const Duration(seconds: 20),
          ); // Increased timeout for reliability

      print('🔍 Active rides response status: ${response.statusCode}');
      print('🔍 Active rides response body: ${response.body}');
      print('🔍 Active rides URL: ${ApiConstants.customerActiveRidesUrl}');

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
          await _startLiveTracking();
        } else {
          print('❌ No active rides found');
          // Ensure UI is fully cleared if no active rides are returned
          _clearMapAfterRideCompletion();
          setState(() {
            _activeRide = null;
            _isTrackingActive = false;
            _driverLocation = null;
            _eta = '';
            _distance = '';
            _pendingRide = null;
          });
          _trackingTimer?.cancel();
          _rideCompletionCheckTimer?.cancel();
          _stopChatService();
        }
      } else {
        print('❌ Failed to get active rides: ${response.statusCode}');
      }
    } catch (e) {
      print('Error checking active rides: $e');
    }

    // Also check for rejected rides
    await _checkForRejectedRides();
  }

  // Flags to prevent duplicate notifications
  bool _hasShownCompletionNotification = false;
  String? _lastCompletedRideId;
  bool _hasShownAcceptedNotification = false;
  String? _lastAcceptedRideId;

  // Reset notification flags for new ride
  void _resetNotificationFlags() {
    _hasShownCompletionNotification = false;
    _lastCompletedRideId = null;
    _hasShownAcceptedNotification = false;
    _lastAcceptedRideId = null;
    print('🔄 CUSTOMER: Notification flags reset for new ride');
  }

  // Immediate UI state check to clear any stale data
  Future<void> _immediateUIStateCheck() async {
    try {
      if (_activeRide == null) return;

      print(
        '🔍 CUSTOMER: Doing immediate UI state check for ride ${_activeRide!['ride_id']}',
      );

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null) return;

      // Quick check to see if ride still exists and is active
      final response = await http
          .get(
            Uri.parse(ApiConstants.customerActiveRidesUrl),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final hasActiveRides =
            data['status'] == true && data['data']['active_rides'].isNotEmpty;

        if (!hasActiveRides) {
          final rideId = _activeRide!['ride_id'].toString();
          print(
            '🚨 CUSTOMER: Immediate check - ride $rideId no longer active, clearing UI',
          );

          // Clear UI immediately
          _clearMapAfterRideCompletion();

          setState(() {
            _activeRide = null;
            _isTrackingActive = false;
            _driverLocation = null;
            _eta = '';
            _distance = '';
            _pendingRide = null;
            _markers.clear();
            _polylines.clear();
            _routeInfo = null;
            _selectedAIRoute = null;
            _mapRebuildKey++;
          });
          _trackingTimer?.cancel();
          _rideCompletionCheckTimer?.cancel();
          _stopChatService();

          // Show completion notification
          if (!_hasShownCompletionNotification ||
              _lastCompletedRideId != rideId) {
            _hasShownCompletionNotification = true;
            _lastCompletedRideId = rideId;
            _showRideCompletedNotification();
          }
        }
      }
    } catch (e) {
      print('⚠️ CUSTOMER: Error in immediate UI state check: $e');
    }
  }

  // Check if ride was completed or cancelled
  Future<void> _checkRideCompletionStatus() async {
    try {
      if (_activeRide == null) return;

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token == null) return;

      final response = await http
          .get(
            Uri.parse('${ApiConstants.ridesUrl}/${_activeRide!['ride_id']}'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          )
          .timeout(
            const Duration(seconds: 5),
          ); // Reduced timeout for faster response

      if (response.statusCode == 200) {
        final rideData = json.decode(response.body);
        final status = rideData['status']?.toString() ?? '';

        print(
          '🚨 CUSTOMER: Checking ride completion status: $status for ride ${_activeRide!['ride_id']}',
        );

        if (status == 'completed') {
          final rideId = _activeRide!['ride_id'].toString();

          // Prevent duplicate notifications for the same ride
          if (_hasShownCompletionNotification &&
              _lastCompletedRideId == rideId) {
            print(
              '🚫 CUSTOMER: Completion notification already shown for ride $rideId - skipping',
            );
            return;
          }

          print(
            '✅ CUSTOMER: Ride $rideId is completed - clearing UI immediately',
          );

          // Clear all map elements first
          _clearMapAfterRideCompletion();

          setState(() {
            _activeRide = null;
            _isTrackingActive = false;
            _driverLocation = null;
            _eta = '';
            _distance = '';
            _pendingRide = null; // Clear pending ride on completion
            _markers.clear(); // Clear all markers
            _polylines.clear(); // Clear all polylines
            _routeInfo = null; // Clear route info
            _selectedAIRoute = null; // Clear selected route
            _mapRebuildKey++; // Force map rebuild
          });
          _trackingTimer?.cancel();
          _rideCompletionCheckTimer?.cancel();
          _stopChatService(); // Stop chat service when ride completes

          // Mark as shown and show completion notification only once
          _hasShownCompletionNotification = true;
          _lastCompletedRideId = rideId;
          _showRideCompletedNotification();

          print('✅ Ride completed - stopped tracking and cleared map');
          print(
            '🔍 DEBUG: _activeRide = $_activeRide, _isTrackingActive = $_isTrackingActive',
          );
        } else if (status == 'cancelled') {
          // Ride was cancelled - show cancellation notification
          _showRideCancelledNotification();

          // Clear all map elements
          _clearMapAfterRideCompletion();

          setState(() {
            _activeRide = null;
            _isTrackingActive = false;
            _driverLocation = null;
            _eta = '';
            _distance = '';
            _pendingRide = null; // Clear pending ride on cancellation
            _markers.clear(); // Clear all markers
            _polylines.clear(); // Clear all polylines
          });
          _trackingTimer?.cancel();
          _rideCompletionCheckTimer?.cancel();
          _stopChatService(); // Stop chat service when ride is cancelled
          print('❌ Ride cancelled - stopped tracking and cleared map');
        }
      }
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        print(
          '⚠️ CUSTOMER: Ride completion check timeout - will retry next cycle',
        );
      } else if (e.toString().contains('Connection timed out') ||
          e.toString().contains('SocketException')) {
        print('⚠️ CUSTOMER: Connection timeout during ride completion check');
      } else {
        print('Error checking ride completion status: $e');
      }
    }
  }

  // Check for rejected rides
  Future<void> _checkForRejectedRides() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token == null) return;

      // Check for rejected rides using the existing rides endpoint
      final response = await http.get(
        Uri.parse(ApiConstants.customerRidesUrl),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        try {
          final data = json.decode(response.body);
          final rides = data['rides'] ?? [];

          // Filter for rejected rides from the last 5 minutes
          final now = DateTime.now();
          final fiveMinutesAgo = now.subtract(const Duration(minutes: 5));

          final recentRejectedRides =
              rides.where((ride) {
                final rideStatus = ride['status'] as String?;
                final rideCreatedAt = DateTime.tryParse(
                  ride['created_at'] ?? '',
                );

                return rideStatus == 'rejected' &&
                    rideCreatedAt != null &&
                    rideCreatedAt.isAfter(fiveMinutesAgo);
              }).toList();

          // Check if any of our pending rides were rejected
          if (recentRejectedRides.isNotEmpty && _pendingRide != null) {
            final rejectedRide = recentRejectedRides.firstWhere(
              (ride) => ride['id'] == _pendingRide!['ride_id'],
              orElse: () => null,
            );

            if (rejectedRide != null) {
              // Show rejection notification
              _showRideRejectedNotification();

              setState(() {
                _pendingRide = null;
              });

              print('🛑 Ride rejected - cleared pending ride');
            }
          }
        } catch (jsonError) {
          print('❌ JSON parsing error in rejected rides check: $jsonError');
          print('❌ Response body: ${response.body}');
        }
      }
    } catch (e) {
      print('Error checking for rejected rides: $e');
    }
  }

  // Refresh active rides (called when screen becomes active)
  Future<void> _refreshActiveRides() async {
    try {
      if (_refreshingActiveRides) return;
      if (_nextActiveRefreshAt != null &&
          DateTime.now().isBefore(_nextActiveRefreshAt!)) {
        return;
      }
      _refreshingActiveRides = true;
      // First do an immediate UI state check
      await _immediateUIStateCheck();

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token == null) return;

      print(
        '🔄 Refreshing active rides from: ${ApiConstants.customerActiveRidesUrl}',
      );
      final response = await http
          .get(
            Uri.parse(ApiConstants.customerActiveRidesUrl),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 15));

      print('🔄 Refresh response status: ${response.statusCode}');
      print('🔄 Refresh response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        // Check if we had an active ride but backend no longer returns it (ride completed/cancelled)
        if (_activeRide != null &&
            (data['status'] != true || data['data']['active_rides'].isEmpty)) {
          final rideId = _activeRide!['ride_id'].toString();
          print(
            '🚨 CUSTOMER: Ride $rideId no longer returned by backend - clearing UI',
          );

          // Clear UI immediately since ride is completed
          _clearMapAfterRideCompletion();

          setState(() {
            _activeRide = null;
            _isTrackingActive = false;
            _driverLocation = null;
            _eta = '';
            _distance = '';
            _pendingRide = null;
            _markers.clear();
            _polylines.clear();
            _routeInfo = null;
            _selectedAIRoute = null;
            _mapRebuildKey++;
          });
          _trackingTimer?.cancel();
          _rideCompletionCheckTimer?.cancel();
          _stopChatService();

          // Show completion notification only if not already shown
          if (!_hasShownCompletionNotification ||
              _lastCompletedRideId != rideId) {
            _hasShownCompletionNotification = true;
            _lastCompletedRideId = rideId;
            _showRideCompletedNotification();
          }

          return; // Exit early since ride is completed
        }

        if (data['status'] == true && data['data']['active_rides'].isNotEmpty) {
          final activeRide = data['data']['active_rides'][0];

          // Check if the current active ride is completed or cancelled
          if (_activeRide != null &&
              _activeRide!['ride_id'] == activeRide['ride_id']) {
            final rideStatus = activeRide['status']?.toString() ?? '';
            print('🚨 CUSTOMER: Checking current ride status: $rideStatus');

            if (rideStatus == 'completed' || rideStatus == 'cancelled') {
              final rideId = activeRide['ride_id'].toString();
              print('🚨 CUSTOMER: Ride $rideId is $rideStatus - clearing UI');

              // Clear UI first
              _clearMapAfterRideCompletion();

              setState(() {
                _activeRide = null;
                _isTrackingActive = false;
                _driverLocation = null;
                _eta = '';
                _distance = '';
                _pendingRide = null;
                _markers.clear();
                _polylines.clear();
                _routeInfo = null; // Clear route info
                _selectedAIRoute = null; // Clear selected route
                _mapRebuildKey++; // Force map rebuild
              });
              _trackingTimer?.cancel();
              _rideCompletionCheckTimer?.cancel();
              _stopChatService();

              // Show notification only if not already shown
              if (rideStatus == 'completed') {
                if (!_hasShownCompletionNotification ||
                    _lastCompletedRideId != rideId) {
                  _hasShownCompletionNotification = true;
                  _lastCompletedRideId = rideId;
                  _showRideCompletedNotification();
                } else {
                  print(
                    '🚫 CUSTOMER: Completion notification already shown for ride $rideId - skipping',
                  );
                }
              } else {
                _showRideCancelledNotification();
              }

              print(
                '🔍 DEBUG: _activeRide = $_activeRide, _isTrackingActive = $_isTrackingActive',
              );
              return; // Exit early since ride is completed
            }
          }

          // Only start tracking if we don't have an active ride or if it's a different ride
          final hadActiveRide = _activeRide != null;
          final isNewRide =
              _activeRide == null ||
              _activeRide!['ride_id'] != activeRide['ride_id'];

          if (isNewRide) {
            setState(() {
              _activeRide = activeRide;
              _isTrackingActive = true;
              _pendingRide = null; // Clear pending ride when driver accepts
            });
            await _startLiveTracking();
            print('🚗 Started tracking for ride #${activeRide['ride_id']}');

            // Show notification that driver accepted the ride
            if (!hadActiveRide) {
              final rideId = activeRide['ride_id'].toString();

              // Prevent duplicate accepted notifications for the same ride
              if (!_hasShownAcceptedNotification ||
                  _lastAcceptedRideId != rideId) {
                _hasShownAcceptedNotification = true;
                _lastAcceptedRideId = rideId;

                // This is a new ride acceptance
                _showRideAcceptedNotification(activeRide);
                // Also show local notification
                NotificationService().showRideAcceptedNotification(
                  activeRide['driver_name'],
                );
              } else {
                print(
                  '🚫 CUSTOMER: Accepted notification already shown for ride $rideId - skipping',
                );
              }
            }
          }
        } else {
          // No active rides - fully clear the UI and stop tracking if previously active
          if (_activeRide != null || _isTrackingActive) {
            print(
              '🚨 CUSTOMER: No active rides returned - force clearing UI and stopping tracking',
            );
            _clearMapAfterRideCompletion();

            setState(() {
              _activeRide = null;
              _isTrackingActive = false;
              _driverLocation = null;
              _eta = '';
              _distance = '';
              _pendingRide = null; // Clear pending ride
              _markers.clear(); // Clear all markers
              _polylines.clear(); // Clear all polylines
              _routeInfo = null; // Ensure route info cleared
              _selectedAIRoute = null; // Ensure selected route cleared
              _mapRebuildKey++;
            });
            _trackingTimer?.cancel();
            _rideCompletionCheckTimer?.cancel();
            _stopChatService(); // Stop chat service
            print('🛑 Stopped tracking - no active rides, cleared map');
          }
        }
      }
    } catch (e) {
      print('Error refreshing active rides: $e');
      if (e.toString().contains('TimeoutException')) {
        _nextActiveRefreshAt = DateTime.now().add(const Duration(seconds: 20));
      }
    } finally {
      _refreshingActiveRides = false;
    }
  }

  // Start ride check timer (reduced frequency to prevent server overload)
  void _startRideCheckTimer() {
    _rideCheckTimer?.cancel();
    _rideCheckTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      // Always check for ride updates (both new rides and cancellations)
      _refreshActiveRides();
      // Also check for rejected rides
      _checkForRejectedRides();
      // Also check for ride completion status if we have an active ride
      if (_activeRide != null && _isTrackingActive) {
        _checkRideCompletionStatus();
      }
    });
  }

  // Start immediate polling for faster ride acceptance notifications
  void _startImmediatePolling() {
    // Cancel any existing immediate polling
    _immediatePollingTimer?.cancel();

    // Start immediate polling every 3 seconds for the first 15 seconds (reduced frequency)
    _immediatePollingTimer = Timer.periodic(const Duration(seconds: 3), (
      timer,
    ) {
      _refreshActiveRides();
      _checkForRejectedRides(); // Also check for rejections

      // Stop immediate polling after 15 seconds (5 checks)
      if (timer.tick >= 5) {
        timer.cancel();
        print('⏰ Immediate polling completed, switching to normal polling');
      }
    });
  }

  // Start live tracking timer
  Future<void> _startLiveTracking() async {
    _trackingTimer?.cancel();
    _trackingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      _updateDriverLocation();
    });
    _updateDriverLocation(); // Initial update

    // Start dedicated ride completion check timer (every 1 second for faster detection)
    _rideCompletionCheckTimer?.cancel();
    _rideCompletionCheckTimer = Timer.periodic(const Duration(seconds: 1), (
      timer,
    ) {
      if (mounted && _isTrackingActive && _activeRide != null) {
        _checkRideCompletionStatus();
      }
    });

    // Draw route immediately when tracking starts
    _drawRoute();

    // Start chat service for this ride
    if (_activeRide != null) {
      await _startChatServiceForRide();
    }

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
      final token = prefs.getString('auth_token');

      if (token == null) return;

      print(
        '🚗 Updating driver location for driver ID: ${_activeRide!['driver_id']}',
      );

      // Get driver location
      final driverResponse = await http.get(
        Uri.parse(
          '${ApiConstants.gpsUrl}/driver-location/${_activeRide!['driver_id']}',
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

          // Update only the driver marker without redrawing the entire route
          _updateDriverMarker();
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
        Uri.parse('${ApiConstants.gpsUrl}/ride-eta/${_activeRide!['ride_id']}'),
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

  // Get REAL traffic data for route
  Future<Map<String, dynamic>?> _getTrafficData(
    double originLat,
    double originLng,
    double destLat,
    double destLng,
  ) async {
    try {
      print('🚦 Getting REAL traffic data for route...');

      // Use REAL traffic service only
      final trafficData = await TrafficService.getRealTrafficData(
        originLat: originLat,
        originLng: originLng,
        destLat: destLat,
        destLng: destLng,
      );

      if (trafficData != null) {
        print('✅ REAL traffic data received!');

        return {
          'traffic_level': trafficData['traffic_level'],
          'delay_minutes': trafficData['delay_minutes'],
          'route_color': trafficData['route_color'], // Keep as string
          'is_real_data': true,
          'traffic_details': trafficData['traffic_details'],
          'traffic_status': _getTrafficStatus(trafficData['traffic_level']),
        };
      }

      // No real traffic data available
      print('⚠️ No real traffic data available for this route');
      print(
        '⚠️ This means Google doesn\'t have live traffic data for this area',
      );

      return null;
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
    if (trafficLevel < 0.2) {
      return Colors.green; // No traffic
    } else if (trafficLevel < 0.5) {
      return Colors.orange; // Moderate traffic
    } else {
      return Colors.red; // Heavy traffic
    }
  }

  // Get traffic status for display
  String _getTrafficStatus(double trafficLevel) {
    if (trafficLevel < 0.2) {
      return '🟢 Clear';
    } else if (trafficLevel < 0.5) {
      return '🟠 Moderate';
    } else {
      return '🔴 Heavy';
    }
  }

  // Calculate route distance and time
  Map<String, dynamic> _calculateRouteInfo(List<LatLng> points) {
    double totalDistance = 0.0;

    for (int i = 0; i < points.length - 1; i++) {
      totalDistance += _calculateDistance(
        points[i].latitude,
        points[i].longitude,
        points[i + 1].latitude,
        points[i + 1].longitude,
      );
    }

    // Estimate time based on distance (assuming average speed of 40 km/h)
    int estimatedMinutes = (totalDistance / 40 * 60).round();

    return {'distance': totalDistance, 'time': estimatedMinutes};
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
    print('🚀 Book ride function called');
    print('🚀 Current stops: ${_stops.length}');
    print(
      '🚀 First stop prediction: ${_stops.isNotEmpty ? _stops.first.prediction?.description : "No stops"}',
    );
    print(
      '🚀 Second stop prediction: ${_stops.length > 1 ? _stops[1].prediction?.description : "No second stop"}',
    );

    // Reset notification flags for new ride
    _resetNotificationFlags();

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
    String finalPickupLocation =
        (pickupLocation == null || pickupLocation.isEmpty)
            ? _controllers[0].text.trim()
            : pickupLocation;
    String finalDropoffLocation =
        (dropoffLocation == null || dropoffLocation.isEmpty)
            ? _controllers[1].text.trim()
            : dropoffLocation;

    // Import geocoding service to clean up addresses
    final pickupLat = pickup.lat != null ? double.tryParse(pickup.lat!) : null;
    final pickupLng = pickup.lng != null ? double.tryParse(pickup.lng!) : null;
    final dropoffLat =
        dropoff.lat != null ? double.tryParse(dropoff.lat!) : null;
    final dropoffLng =
        dropoff.lng != null ? double.tryParse(dropoff.lng!) : null;

    // If the location looks like a plus code or coordinates, try to get a better address
    if (pickupLat != null && pickupLng != null) {
      try {
        // Note: Import the geocoding service at the top of the file
        final cleanPickupAddress =
            await GeocodingService.cleanupLocationDisplay(
              finalPickupLocation,
              latitude: pickupLat,
              longitude: pickupLng,
            );
        if (cleanPickupAddress != 'Unknown Location') {
          finalPickupLocation = cleanPickupAddress;
        }
      } catch (e) {
        print('Error cleaning pickup address: $e');
      }
    }

    if (dropoffLat != null && dropoffLng != null) {
      try {
        final cleanDropoffAddress =
            await GeocodingService.cleanupLocationDisplay(
              finalDropoffLocation,
              latitude: dropoffLat,
              longitude: dropoffLng,
            );
        if (cleanDropoffAddress != 'Unknown Location') {
          finalDropoffLocation = cleanDropoffAddress;
        }
      } catch (e) {
        print('Error cleaning dropoff address: $e');
      }
    }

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

    // GPS coordinates were already extracted above for address cleanup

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
      // AI Fare Data
      if (_currentAIFareData != null) ...{
        'ai_fare': _currentAIFareData!['ai_fare'],
        'base_fare': _currentAIFareData!['base_fare'],
        'fare_factors': _currentAIFareData!['factors'],
        'fare_confidence': _currentAIFareData!['confidence'],
      },
      // Remove driver_id - let driver accept the request instead
    };

    print('Sending booking request with body: ${jsonEncode(body)}');

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');

    print('🚀 DEBUG - Token: ${token != null ? "Present" : "Missing"}');
    print('🚀 DEBUG - API URL: ${ApiConstants.baseUrl}/ride/book');
    print('🚀 DEBUG - Request body: ${jsonEncode(body)}');

    final response = await http
        .post(
          Uri.parse('${ApiConstants.baseUrl}/ride/book'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            if (token != null) 'Authorization': 'Bearer $token',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 8)); // Reduced from 30s to 8s

    print('🚀 DEBUG - Response status: ${response.statusCode}');
    print('🚀 DEBUG - Response body: ${response.body}');

    if (response.statusCode == 200) {
      final responseData = jsonDecode(response.body);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ride request created! Drivers will be notified.'),
        ),
      );

      // Set pending ride state
      setState(() {
        _selectedDriver = null;
        _pendingRide = {
          'ride_id': responseData['ride']['id'],
          'status': 'pending',
          'pickup_location': finalPickupLocation,
          'dropoff_location': finalDropoffLocation,
          'created_at': DateTime.now().toIso8601String(),
        };
      });

      // Start immediate polling for faster ride acceptance notifications
      print('🚀 Starting immediate polling for ride acceptance...');
      _startImmediatePolling();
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
    // Clear markers and polylines when drawing a new route
    // This ensures that when pickup/dropoff locations change, we get a fresh route
    _markers.clear();
    _polylines.clear();

    List<LatLng> routePoints = [];

    print('🗺️ Drawing route - Tracking active: $_isTrackingActive');
    print('🗺️ Active ride: ${_activeRide != null ? "Present" : "None"}');
    print(
      '🗺️ Driver location: ${_driverLocation != null ? "Present" : "None"}',
    );

    // Early-return guard: skip drawing when there's no active ride and no valid planned inputs
    if (!_isTrackingActive && _activeRide == null) {
      final bool hasPlannedInputs =
          _stops.length >= 2 &&
          _stops.first.prediction != null &&
          _stops.last.prediction != null &&
          _stops.first.prediction!.lat != null &&
          _stops.first.prediction!.lng != null &&
          _stops.last.prediction!.lat != null &&
          _stops.last.prediction!.lng != null;

      if (!hasPlannedInputs) {
        print(
          '🛑 No active ride or valid planned inputs. Skipping route draw.',
        );
        setState(() {}); // Ensure map rebuild reflects cleared state
        return;
      }
    }

    // If we're tracking an active ride, we still want to draw the route
    // but we'll use the active ride coordinates instead of stops
    if (_isTrackingActive) {
      print('🗺️ Tracking active ride - will use active ride coordinates');
    }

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
      print('✅ Added pickup marker at: $pickupLat, $pickupLng');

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
      print('✅ Added dropoff marker at: $dropoffLat, $dropoffLng');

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

        // Clear existing polylines
        _polylines.clear();

        // Always use real road path from Google Maps API
        final roadPoints =
            result.points.map((p) => LatLng(p.latitude, p.longitude)).toList();

        if (_isTrafficEnabled && routePoints.length >= 2) {
          print('🚦 Traffic enabled, creating segmented traffic display...');

          // Create route segments for traffic analysis - Google Maps style
          List<Map<String, double>> routeSegments = [];

          // Create smaller, more granular segments for better traffic visualization
          int segmentSize =
              (roadPoints.length / 8)
                  .round(); // More segments for better granularity
          if (segmentSize < 5) segmentSize = 5; // Minimum segment size

          // Ensure we don't exceed the total points
          if (segmentSize > roadPoints.length) {
            segmentSize = roadPoints.length;
          }

          // Create continuous segments without gaps
          for (int i = 0; i < roadPoints.length; i += segmentSize) {
            final startIndex = i;
            final endIndex =
                (i + segmentSize < roadPoints.length)
                    ? i + segmentSize
                    : roadPoints.length - 1;

            if (startIndex >= endIndex) break; // Prevent invalid segments

            final startPoint = roadPoints[startIndex];
            final endPoint = roadPoints[endIndex];

            routeSegments.add({
              'originLat': startPoint.latitude,
              'originLng': startPoint.longitude,
              'destLat': endPoint.latitude,
              'destLng': endPoint.longitude,
            });
          }

          // Ensure we have at least one segment covering the entire route
          if (routeSegments.isEmpty && roadPoints.length > 1) {
            routeSegments.add({
              'originLat': roadPoints.first.latitude,
              'originLng': roadPoints.first.longitude,
              'destLat': roadPoints.last.latitude,
              'destLng': roadPoints.last.longitude,
            });
          }

          print(
            '🚦 Created ${routeSegments.length} route segments for traffic analysis',
          );

          // Get segmented traffic data
          final segmentedTrafficData =
              await TrafficService.getSegmentedTrafficData(
                routeSegments: routeSegments,
              );

          if (segmentedTrafficData.isNotEmpty) {
            print(
              '🚦 Segmented traffic data received: ${segmentedTrafficData.length} segments',
            );

            // Create polylines for each segment with different colors - Google Maps style
            int currentIndex = 0;

            for (int i = 0; i < segmentedTrafficData.length; i++) {
              final segmentData = segmentedTrafficData[i];
              final colorString = segmentData['route_color'] as String;

              Color segmentColor;
              switch (colorString) {
                case 'green':
                  segmentColor = Colors.green;
                  break;
                case 'orange':
                  segmentColor = Colors.orange;
                  break;
                case 'red':
                  segmentColor = Colors.red;
                  break;
                default:
                  segmentColor = Colors.blueAccent;
              }

              // Calculate segment size for this iteration
              int segmentSize = (roadPoints.length / 8).round();
              if (segmentSize < 5) segmentSize = 5;
              if (segmentSize > roadPoints.length)
                segmentSize = roadPoints.length;

              // Calculate start and end indices for this segment
              final startIndex = currentIndex;
              final endIndex =
                  (currentIndex + segmentSize < roadPoints.length)
                      ? currentIndex + segmentSize
                      : roadPoints.length;

              // Ensure we don't create empty segments
              if (startIndex < endIndex && startIndex < roadPoints.length) {
                // Create polyline for this segment
                _polylines.add(
                  Polyline(
                    polylineId: PolylineId('route_segment_$i'),
                    color: segmentColor,
                    points: roadPoints.sublist(startIndex, endIndex),
                    width: 6,
                  ),
                );

                print(
                  '🚦 Segment $i: ${segmentData['traffic_status']} (${colorString}) - Points ${startIndex} to ${endIndex}',
                );

                // Move to next segment
                currentIndex += segmentSize;

                // If we've covered the entire route, break
                if (endIndex >= roadPoints.length - 1) break;
              }
            }

            // Ensure the entire route is covered by adding a final segment if needed
            if (currentIndex < roadPoints.length - 1) {
              _polylines.add(
                Polyline(
                  polylineId: const PolylineId('route_final'),
                  color: Colors.blueAccent,
                  points: roadPoints.sublist(currentIndex),
                  width: 6,
                ),
              );
              print(
                '🚦 Final segment: Points ${currentIndex} to ${roadPoints.length - 1}',
              );
            }

            // Show segmented traffic info
            final totalDelay = segmentedTrafficData.fold<int>(
              0,
              (sum, segment) => sum + (segment['delay_minutes'] as int),
            );

            final hasTraffic = segmentedTrafficData.any(
              (segment) => segment['route_color'] != 'green',
            );

            // Calculate and display route information
            _routeInfo = _calculateRouteInfo(roadPoints);
            final distance = _routeInfo!['distance'] as double;
            final time = _routeInfo!['time'] as int;
          } else {
            // Fallback: single polyline with default color
            _polylines.add(
              Polyline(
                polylineId: const PolylineId('route'),
                color: Colors.blueAccent,
                points: roadPoints,
                width: 6,
              ),
            );
            print('⚠️ No segmented traffic data - using default route');
          }
        } else {
          // Traffic disabled - use blue route
          _polylines.add(
            Polyline(
              polylineId: const PolylineId('route'),
              color: Colors.blueAccent,
              points: roadPoints,
              width: 6,
            ),
          );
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
    print(
      '🗺️ _drawRoute completed - Total markers: ${_markers.length}, Total polylines: ${_polylines.length}',
    );
    setState(() {});
  }

  Future<void> _drawRealRouteWithTraffic(
    Map<String, dynamic> selectedRoute,
  ) async {
    print('🗺️ Drawing real route with traffic: ${selectedRoute['route_id']}');
    print('🗺️ Current polylines before clear: ${_polylines.length}');
    print('🗺️ Selected route details:');
    print('   Route ID: ${selectedRoute['route_id']}');
    print('   Distance: ${selectedRoute['distance']?.toStringAsFixed(1)}km');
    print('   Duration: ${selectedRoute['duration']?.toStringAsFixed(0)}min');
    print(
      '   Polyline points: ${selectedRoute['polyline_points']?.length ?? 0}',
    );

    // Clear existing polylines but keep markers
    _polylines.clear();
    print('🗺️ Polylines cleared, now: ${_polylines.length}');

    // Get the polyline points from the selected route
    final polylinePoints = selectedRoute['polyline_points'] as List<dynamic>?;
    if (polylinePoints == null || polylinePoints.isEmpty) {
      print('❌ No polyline points found in selected route');
      print('   Available keys: ${selectedRoute.keys.toList()}');
      return;
    }

    // Convert polyline points to LatLng
    List<LatLng> routePoints = [];

    // Handle both LatLng objects and Map objects
    for (var point in polylinePoints) {
      if (point is LatLng) {
        // Direct LatLng object
        routePoints.add(point);
      } else if (point is Map<String, dynamic> &&
          point['lat'] != null &&
          point['lng'] != null) {
        // Map with lat/lng keys
        final lat = (point['lat'] as num).toDouble();
        final lng = (point['lng'] as num).toDouble();
        routePoints.add(LatLng(lat, lng));
      } else if (point is Map<String, dynamic> &&
          point['latitude'] != null &&
          point['longitude'] != null) {
        // Map with latitude/longitude keys
        final lat = (point['latitude'] as num).toDouble();
        final lng = (point['longitude'] as num).toDouble();
        routePoints.add(LatLng(lat, lng));
      } else {
        print('⚠️ Skipping invalid point: $point');
      }
    }

    if (routePoints.isEmpty) {
      print('❌ No valid route points found');
      print('   Polyline points type: ${polylinePoints.runtimeType}');
      print(
        '   First point: ${polylinePoints.isNotEmpty ? polylinePoints.first : 'empty'}',
      );
      return;
    }

    print('✅ Converting ${routePoints.length} polyline points to route');

    // Draw the route with traffic analysis
    if (_isTrafficEnabled && routePoints.length >= 2) {
      print('🚦 Traffic enabled, creating segmented traffic display...');

      // Create route segments for traffic analysis
      List<Map<String, double>> routeSegments = [];

      // Create smaller segments for better traffic visualization
      int segmentSize = (routePoints.length / 8).round();
      if (segmentSize < 5) segmentSize = 5;
      if (segmentSize > routePoints.length) segmentSize = routePoints.length;

      // Create continuous segments without gaps
      for (int i = 0; i < routePoints.length; i += segmentSize) {
        final startIndex = i;
        final endIndex =
            (i + segmentSize < routePoints.length)
                ? i + segmentSize
                : routePoints.length - 1;

        if (startIndex >= endIndex) break;

        final startPoint = routePoints[startIndex];
        final endPoint = routePoints[endIndex];

        routeSegments.add({
          'originLat': startPoint.latitude,
          'originLng': startPoint.longitude,
          'destLat': endPoint.latitude,
          'destLng': endPoint.longitude,
        });
      }

      // Ensure we have at least one segment covering the entire route
      if (routeSegments.isEmpty && routePoints.length > 1) {
        routeSegments.add({
          'originLat': routePoints.first.latitude,
          'originLng': routePoints.first.longitude,
          'destLat': routePoints.last.latitude,
          'destLng': routePoints.last.longitude,
        });
      }

      print(
        '🚦 Created ${routeSegments.length} route segments for traffic analysis',
      );

      // Get segmented traffic data
      final segmentedTrafficData = await TrafficService.getSegmentedTrafficData(
        routeSegments: routeSegments,
      );

      if (segmentedTrafficData.isNotEmpty) {
        print(
          '🚦 Segmented traffic data received: ${segmentedTrafficData.length} segments',
        );

        // Create polylines for each segment with different colors
        int currentIndex = 0;

        for (int i = 0; i < segmentedTrafficData.length; i++) {
          final segmentData = segmentedTrafficData[i];
          final colorString = segmentData['route_color'] as String;

          Color segmentColor;
          switch (colorString) {
            case 'green':
              segmentColor = Colors.green;
              break;
            case 'orange':
              segmentColor = Colors.orange;
              break;
            case 'red':
              segmentColor = Colors.red;
              break;
            default:
              segmentColor = Colors.blueAccent;
          }

          // Calculate segment size for this iteration
          int segmentSize = (routePoints.length / 8).round();
          if (segmentSize < 5) segmentSize = 5;
          if (segmentSize > routePoints.length)
            segmentSize = routePoints.length;

          // Calculate start and end indices for this segment
          final startIndex = currentIndex;
          final endIndex =
              (currentIndex + segmentSize < routePoints.length)
                  ? currentIndex + segmentSize
                  : routePoints.length;

          // Ensure we don't create empty segments
          if (startIndex < endIndex && startIndex < routePoints.length) {
            // Create polyline for this segment
            final polylineId = 'route_segment_${selectedRoute['route_id']}_$i';
            _polylines.add(
              Polyline(
                polylineId: PolylineId(polylineId),
                color: segmentColor,
                points: routePoints.sublist(startIndex, endIndex),
                width: 6,
              ),
            );
            print(
              '🗺️ Added polyline: $polylineId with ${routePoints.sublist(startIndex, endIndex).length} points',
            );

            print(
              '🚦 Segment $i: ${segmentData['traffic_status']} (${colorString}) - Points ${startIndex} to ${endIndex}',
            );

            // Move to next segment
            currentIndex += segmentSize;

            // If we've covered the entire route, break
            if (endIndex >= routePoints.length - 1) break;
          }
        }

        // Ensure the entire route is covered by adding a final segment if needed
        if (currentIndex < routePoints.length - 1) {
          _polylines.add(
            Polyline(
              polylineId: PolylineId(
                'route_final_${selectedRoute['route_id']}',
              ),
              color: Colors.blueAccent,
              points: routePoints.sublist(currentIndex),
              width: 6,
            ),
          );
          print(
            '🚦 Final segment: Points ${currentIndex} to ${routePoints.length - 1}',
          );
        }

        // Calculate and display route information
        _routeInfo = _calculateRouteInfo(routePoints);
        final distance = _routeInfo!['distance'] as double;
        final time = _routeInfo!['time'] as int;

        print('✅ Route info: ${distance.toStringAsFixed(1)}km, ${time}min');
      } else {
        // Fallback: single polyline with default color
        _polylines.add(
          Polyline(
            polylineId: PolylineId('route_${selectedRoute['route_id']}'),
            color: Colors.blueAccent,
            points: routePoints,
            width: 6,
          ),
        );
        print('⚠️ No segmented traffic data - using default route');
      }
    } else {
      // Traffic disabled - use blue route
      _polylines.add(
        Polyline(
          polylineId: PolylineId('route_${selectedRoute['route_id']}'),
          color: Colors.blueAccent,
          points: routePoints,
          width: 6,
        ),
      );
    }

    // Update camera to show the route
    if (routePoints.length > 1) {
      try {
        final GoogleMapController controller = await _controller.future;
        LatLngBounds bounds = _boundsFromLatLngList(routePoints);
        controller.animateCamera(CameraUpdate.newLatLngBounds(bounds, 100.0));
      } catch (e) {
        print('❌ Error updating camera for route: $e');
      }
    }

    print('✅ Real route with traffic drawn successfully');
    print('🗺️ Total polylines after drawing: ${_polylines.length}');
    print(
      '🗺️ Polyline IDs: ${_polylines.map((p) => p.polylineId.value).toList()}',
    );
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

    // Build motorcycle info text
    String motorcycleInfo = '';
    if (_activeRide!['driver_motorcycle'] != null) {
      final motorcycle = _activeRide!['driver_motorcycle'];
      final brand = motorcycle['brand'] ?? '';
      final model = motorcycle['model'] ?? '';
      final color = motorcycle['color'] ?? '';
      final plate = motorcycle['license_plate'] ?? '';
      final year = motorcycle['year'] ?? '';

      if (brand.isNotEmpty || model.isNotEmpty) {
        motorcycleInfo = '$brand $model'.trim();
        if (color.isNotEmpty) {
          motorcycleInfo += ' ($color)';
        }
        if (plate.isNotEmpty) {
          motorcycleInfo += '\nPlate: $plate';
        }
        if (year.isNotEmpty) {
          motorcycleInfo += '\nYear: $year';
        }
      }
    }

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 20,
            ), // Reduce padding
            title: Row(
              children: [
                const Icon(
                  Icons.motorcycle,
                  color: Colors.green,
                  size: 18,
                ), // Smaller icon
                const SizedBox(width: 6), // Less spacing
                const Text(
                  'Live Tracking Active',
                  style: TextStyle(fontSize: 16),
                ), // Smaller title
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Driver Information
                  _buildDetailRow('Driver', _activeRide!['driver_name']),
                  const SizedBox(height: 3), // Further reduced spacing
                  // Phone Number
                  if (_activeRide!['driver_phone'] != null) ...[
                    _buildDetailRow('Phone', _activeRide!['driver_phone']),
                    const SizedBox(height: 3), // Further reduced spacing
                  ],

                  // Ride Information
                  _buildDetailRow('ETA', _eta),
                  _buildDetailRow('Distance', _distance),

                  // Motorcycle Information
                  if (motorcycleInfo.isNotEmpty) ...[
                    const SizedBox(height: 6), // Further reduced spacing
                    const Text(
                      'Motorcycle Details',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12, // Further reduced font size
                        color: Colors.green,
                      ),
                    ),
                    const SizedBox(height: 3), // Further reduced spacing
                    Container(
                      padding: const EdgeInsets.all(
                        6,
                      ), // Further reduced padding
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: Colors.green.withOpacity(0.3),
                        ),
                      ),
                      child: Text(
                        motorcycleInfo,
                        style: const TextStyle(
                          fontSize: 12, // Further reduced font size
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 6), // Further reduced spacing
                  Container(
                    padding: const EdgeInsets.all(6), // Further reduced padding
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.blue.withOpacity(0.3)),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.location_on,
                          color: Colors.blue,
                          size: 12,
                        ), // Further reduced icon size
                        SizedBox(width: 4), // Further reduced spacing
                        Expanded(
                          child: Text(
                            'Your driver is being tracked in real-time on the map above.',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.blue,
                            ), // Further reduced font size
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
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

  Widget _buildDetailRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 60, // Further reduced width
          child: Text(
            '$label:',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ), // Further reduced font size
          ),
        ),
        Expanded(
          child: Text(value, style: const TextStyle(fontSize: 12)),
        ), // Further reduced font size
      ],
    );
  }

  void _showRideAcceptedNotification(Map<String, dynamic> activeRide) async {
    // Store notification in history
    await _notificationService.addRideAcceptedNotification(
      rideId: activeRide['ride_id'].toString(),
      driverName: activeRide['driver_name'] ?? 'Driver',
      driverPhone: activeRide['driver_phone'] ?? '',
      motorcycleInfo: activeRide['driver_motorcycle'],
    );

    // Refresh unread count
    _loadUnreadCount();

    // Build motorcycle info text
    String motorcycleInfo = '';
    if (activeRide['driver_motorcycle'] != null) {
      final motorcycle = activeRide['driver_motorcycle'];
      final brand = motorcycle['brand'] ?? '';
      final model = motorcycle['model'] ?? '';
      final color = motorcycle['color'] ?? '';
      final plate = motorcycle['license_plate'] ?? '';

      if (brand.isNotEmpty || model.isNotEmpty) {
        motorcycleInfo = '$brand $model'.trim();
        if (color.isNotEmpty) {
          motorcycleInfo += ' ($color)';
        }
        if (plate.isNotEmpty) {
          motorcycleInfo += ' - Plate: $plate';
        }
      }
    }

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
                  if (motorcycleInfo.isNotEmpty)
                    Text(motorcycleInfo, style: const TextStyle(fontSize: 12))
                  else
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
          label: 'View Details',
          textColor: Colors.white,
          onPressed: () {
            // Show detailed tracking info with all driver and motorcycle details
            _showTrackingInfo();
          },
        ),
      ),
    );
  }

  void _showRideCompletedNotification() async {
    // Store notification in history
    final fare = _activeRide?['ai_fare'] ?? _activeRide?['fare'] ?? 0.0;
    await _notificationService.addRideCompletedNotification(
      rideId: _activeRide?['ride_id']?.toString() ?? '',
      fare: double.tryParse(fare.toString()) ?? 0.0,
      driverName: _activeRide?['driver_name'],
    );

    // Refresh unread count
    _loadUnreadCount();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ride Completed! ✅',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Text(
                    'Your ride has been completed successfully',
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
          label: 'Rate Ride',
          textColor: Colors.white,
          onPressed: () {
            // TODO: Navigate to rating screen
            print('Navigate to rating screen');
          },
        ),
      ),
    );

    // Also show local notification
    NotificationService().showRideStatusNotification(
      'completed',
      _activeRide?['driver_name'],
    );
  }

  void _showRideCancelledNotification() async {
    // Store notification in history
    await _notificationService.addRideCancelledNotification(
      rideId: _activeRide?['ride_id']?.toString() ?? '',
      reason: 'Ride cancelled by driver',
      cancelledBy: 'driver',
    );

    // Refresh unread count
    _loadUnreadCount();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.cancel, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ride Cancelled ❌',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Text(
                    'Your ride has been cancelled by the driver',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'OK',
          textColor: Colors.white,
          onPressed: () {
            // Just dismiss the notification
          },
        ),
      ),
    );

    // Also show local notification
    NotificationService().showRideStatusNotification('cancelled', null);
  }

  void _handleRideCancelled() {
    print('🚫 Ride cancelled - updating UI state');
    setState(() {
      _activeRide = null;
      _isTrackingActive = false;
      _driverLocation = null;
      _eta = '';
      _distance = '';
      _pendingRide = null;
      // Clear pickup and dropoff locations
      _controllers[0].clear();
      _controllers[1].clear();
      // Clear the stops predictions
      _stops[0].prediction = null;
      _stops[1].prediction = null;
    });
    _trackingTimer?.cancel();
    _stopChatService(); // Stop chat service when ride is cancelled
    print('✅ UI state cleared after ride cancellation');
  }

  void _showRideRejectedNotification() async {
    // Store notification in history
    await _notificationService.addRideRejectedNotification(
      rideId: _pendingRide?['ride_id']?.toString() ?? '',
      driverName: 'Driver',
    );

    // Refresh unread count
    _loadUnreadCount();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.close, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ride Request Rejected ❌',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Text(
                    'Your ride request has been rejected by the driver',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: Colors.orange,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Book Again',
          textColor: Colors.white,
          onPressed: () {
            // Clear the pending ride and allow booking again
            setState(() {
              _pendingRide = null;
            });
          },
        ),
      ),
    );

    // Also show local notification
    NotificationService().showRideStatusNotification('rejected', null);
  }

  @override
  Widget build(BuildContext context) {
    print('🗺️ HomeScreen build method called');
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: _buildAppBar(),
      body: _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
      elevation: 0,
      automaticallyImplyLeading: false,
      titleSpacing: 0,
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Left side - Back button and title
          Expanded(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF3498DB).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.motorcycle,
                    color: Color(0xFF3498DB),
                    size: 16,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'SpeedGo',
                    style: TextStyle(
                      color: Theme.of(context).appBarTheme.foregroundColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          // Right side - Action buttons (more compact)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed:
                    _isTrackingActive
                        ? () => _showTrackingInfo()
                        : () => Navigator.pushNamed(context, '/active-rides'),
                icon: Icon(
                  _isTrackingActive ? Icons.location_on : Icons.location_on,
                  color:
                      _isTrackingActive
                          ? Colors.green
                          : const Color(0xFF3498DB),
                  size: 20,
                ),
                tooltip:
                    _isTrackingActive
                        ? 'Live Tracking Active'
                        : 'Track My Rides',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              IconButton(
                onPressed: () async {
                  print('🔄 Manual refresh triggered');
                  await _checkForActiveRides();
                  await _refreshActiveRides();
                  await _checkForRejectedRides();

                  // Production-safe refresh behavior:
                  // 1) If tracking is active, center on driver with route
                  // 2) Else if user is planning a route (valid pickup & dropoff), redraw it
                  // 3) Else clear the map/UI entirely
                  final bool hasPlannedInputs =
                      _stops.isNotEmpty &&
                      _stops.first.prediction != null &&
                      _stops.last.prediction != null &&
                      _stops.first.prediction!.lat != null &&
                      _stops.first.prediction!.lng != null &&
                      _stops.last.prediction!.lat != null &&
                      _stops.last.prediction!.lng != null;

                  if (_isTrackingActive && _driverLocation != null) {
                    Future.delayed(const Duration(seconds: 1), () {
                      _centerMapOnDriverLocationWithRoute();
                    });
                  } else if (hasPlannedInputs) {
                    _markers.clear();
                    _polylines.clear();
                    _drawRoute();
                  } else {
                    _clearMapAfterRideCompletion();
                  }
                },
                icon: const Icon(
                  Icons.refresh,
                  color: Color(0xFF3498DB),
                  size: 20,
                ),
                tooltip: 'Refresh Active Rides',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              IconButton(
                onPressed: () => Navigator.pushNamed(context, '/profile'),
                icon: const Icon(
                  Icons.person,
                  color: Color(0xFF3498DB),
                  size: 20,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              IconButton(
                onPressed: _showLogoutDialog,
                icon: const Icon(
                  Icons.logout,
                  color: Color(0xFFE74C3C),
                  size: 20,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ],
      ),
      actions: [
        // Notification history button with badge
        Stack(
          children: [
            IconButton(
              icon: const Icon(Icons.notifications),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const NotificationsScreen(),
                  ),
                );
                // Refresh unread count when returning from notifications screen
                _loadUnreadCount();
              },
            ),
            if (_unreadCount > 0)
              Positioned(
                right: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 16,
                    minHeight: 16,
                  ),
                  child: Text(
                    _unreadCount > 99 ? '99+' : _unreadCount.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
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
    print('🗺️ _buildBody method called');
    return Stack(
      children: [
        // Map - Clean GoogleMap implementation
        SizedBox(
          width: double.infinity,
          height: double.infinity,
          child: GoogleMap(
            key: ValueKey(_mapRebuildKey),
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
            myLocationEnabled:
                false, // Disable for now to avoid permission issues
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            trafficEnabled: false,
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
                    key: ValueKey(
                      '${_activeRide?.toString()}_${_isTrackingActive}_${_pendingRide?.toString()}',
                    ),
                    stops: _stops,
                    controllers: _controllers,
                    onStopSelected: _onStopSelected,
                    onAddStop: _addStop,
                    onRemoveStop: _removeStop, // Add remove stop callback
                    onGetFare: _getFare,
                    onBookRide: _bookRide,
                    onScheduledTimeChanged: (time) {
                      setState(() {
                        _scheduledTime = time;
                      });
                    },
                    onRouteSelected: _onAIRouteSelected,
                    activeRide: _activeRide,
                    isTrackingActive: _isTrackingActive,
                    pendingRide: _pendingRide,
                    onRideCancelled: _handleRideCancelled,
                    onAIFareCalculated: _onAIFareCalculated,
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

        // Chat Button removed as requested

        // Small tracking indicator with chat (when tracking is active)
        if (_isTrackingActive && _activeRide != null)
          Positioned(
            top: 100,
            right: 16,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Live tracking indicator
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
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
                      const Icon(
                        Icons.motorcycle,
                        color: Colors.white,
                        size: 16,
                      ),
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
                // Chat button removed as requested
              ],
            ),
          ),

        // Compact Route Information (small and elegant)
        if (_routeInfo != null && _polylines.isNotEmpty)
          Positioned(
            top: 120,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
                border: Border.all(
                  color: Colors.grey.withOpacity(0.2),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.motorcycle,
                      color: Colors.blue,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${_routeInfo!['distance'].toStringAsFixed(1)} km',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                          color: Colors.black87,
                        ),
                      ),
                      Text(
                        '${_routeInfo!['time']} min',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  if (_trafficData != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      width: 3,
                      height: 20,
                      decoration: BoxDecoration(
                        color:
                            _trafficData!['route_color'] == 'red'
                                ? Colors.red
                                : _trafficData!['route_color'] == 'orange'
                                ? Colors.orange
                                : Colors.green,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  // Update only the driver marker without redrawing the entire route
  void _updateDriverMarker() {
    if (_driverLocation != null && _isTrackingActive) {
      // Remove old driver marker if it exists
      _markers.removeWhere((marker) => marker.markerId.value == 'driver');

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

      // Add updated driver marker
      _markers.add(
        Marker(
          markerId: const MarkerId('driver'),
          position: LatLng(driverLat, driverLng),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
          infoWindow: InfoWindow(
            title: 'Driver',
            snippet:
                'Speed: ${_driverLocation!['speed']?.toStringAsFixed(1) ?? 'N/A'} km/h',
          ),
        ),
      );

      setState(() {});
    }
  }
}
