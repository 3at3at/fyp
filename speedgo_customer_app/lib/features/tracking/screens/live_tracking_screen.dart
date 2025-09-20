import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import '../models/driver_location.dart';
import '../models/ride_tracking.dart';
import '../services/gps_tracking_service.dart';
import '../../chat/screens/chat_screen.dart';

import '../models/active_ride.dart';

class LiveTrackingScreen extends StatefulWidget {
  final int rideId;
  final int driverId;
  final String driverName;
  final ActiveRide? activeRide; // Optional: for enhanced tracking

  const LiveTrackingScreen({
    Key? key,
    required this.rideId,
    required this.driverId,
    required this.driverName,
    this.activeRide,
  }) : super(key: key);

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen>
    with TickerProviderStateMixin {
  final GpsTrackingService _gpsService = GpsTrackingService();
  GoogleMapController? _mapController;
  Timer? _locationTimer;
  late AnimationController _pulseController;

  DriverLocation? _driverLocation;
  RideTracking? _rideTracking;
  Position? _currentPosition;
  bool _isLoading = true;
  String _errorMessage = '';
  bool _isUpdating = false; // Track if location is being updated

  // Default Beirut coordinates
  static const LatLng _defaultLocation = LatLng(33.8935, 35.5018);

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    )..repeat();
    _initializeTracking();
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    _mapController?.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _initializeTracking() async {
    try {
      // Get current location
      await _getCurrentLocation();

      // Start tracking
      _startLocationTracking();

      // Load initial data
      await _loadTrackingData();

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to initialize tracking: $e';
      });
    }
  }

  Future<void> _getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Location services are disabled.');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Location permissions are denied');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception('Location permissions are permanently denied');
      }

      Position position = await Geolocator.getCurrentPosition();
      setState(() {
        _currentPosition = position;
      });
    } catch (e) {
      print('Error getting current location: $e');
      // Use default location if GPS fails
      setState(() {
        _currentPosition = Position(
          latitude: _defaultLocation.latitude,
          longitude: _defaultLocation.longitude,
          timestamp: DateTime.now(),
          accuracy: 0,
          altitude: 0,
          heading: 0,
          speed: 0,
          speedAccuracy: 0,
          altitudeAccuracy: 0,
          headingAccuracy: 0,
        );
      });
    }
  }

  void _startLocationTracking() {
    // Update location every 10 seconds for real-time tracking
    _locationTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      _loadTrackingData();
    });
  }

  Future<void> _loadTrackingData() async {
    try {
      setState(() {
        _isUpdating = true;
      });

      // Get driver location
      final driverLocation = await _gpsService.getDriverLocation(
        widget.driverId,
      );

      // Get ride ETA
      final rideTracking = await _gpsService.getRideETA(widget.rideId);

      setState(() {
        _driverLocation = driverLocation;
        _rideTracking = rideTracking;
        _isUpdating = false;
      });

      // Update map if driver location is available
      if (driverLocation != null && _mapController != null) {
        _updateMapCamera();
      }
    } catch (e) {
      print('Error loading tracking data: $e');
      setState(() {
        _isUpdating = false;
      });
    }
  }

  void _updateMapCamera() {
    if (_driverLocation != null && _mapController != null) {
      final driverLatLng = LatLng(
        _driverLocation!.latitude,
        _driverLocation!.longitude,
      );
      // Smooth camera animation to follow driver
      _mapController!.animateCamera(CameraUpdate.newLatLng(driverLatLng));
    }
  }

  Set<Marker> _getMarkers() {
    final Set<Marker> markers = {};

    // Add driver marker
    if (_driverLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('driver'),
          position: LatLng(
            _driverLocation!.latitude,
            _driverLocation!.longitude,
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
          infoWindow: InfoWindow(
            title: widget.driverName,
            snippet:
                'Speed: ${_driverLocation!.speed?.toStringAsFixed(1) ?? 'N/A'} km/h',
          ),
        ),
      );
    }

    // Add pickup location marker (from activeRide if available, otherwise from rideTracking)
    if (widget.activeRide?.pickupLatitude != null &&
        widget.activeRide?.pickupLongitude != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('pickup'),
          position: LatLng(
            widget.activeRide!.pickupLatitude!,
            widget.activeRide!.pickupLongitude!,
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueGreen,
          ),
          infoWindow: InfoWindow(
            title: 'Pickup Location',
            snippet: widget.activeRide!.pickupLocation,
          ),
        ),
      );
    } else if (_rideTracking != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('pickup'),
          position: LatLng(
            _rideTracking!.pickupLocation.latitude,
            _rideTracking!.pickupLocation.longitude,
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueGreen,
          ),
          infoWindow: const InfoWindow(
            title: 'Pickup Location',
            snippet: 'Your pickup point',
          ),
        ),
      );
    }

    // Add dropoff location marker (from activeRide if available)
    if (widget.activeRide?.destinationLatitude != null &&
        widget.activeRide?.destinationLongitude != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('dropoff'),
          position: LatLng(
            widget.activeRide!.destinationLatitude!,
            widget.activeRide!.destinationLongitude!,
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          infoWindow: InfoWindow(
            title: 'Dropoff Location',
            snippet: widget.activeRide!.dropoffLocation,
          ),
        ),
      );
    }

    return markers;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Loading live tracking...'),
            ],
          ),
        ),
      );
    }

    if (_errorMessage.isNotEmpty) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(_errorMessage, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _initializeTracking,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Tracking'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon:
                _isUpdating
                    ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                    : const Icon(Icons.refresh),
            onPressed: _isUpdating ? null : _loadTrackingData,
          ),
        ],
      ),
      body: Stack(
        children: [
          // Google Map
          GoogleMap(
            onMapCreated: (GoogleMapController controller) {
              _mapController = controller;
              _updateMapCamera();
            },
            initialCameraPosition: CameraPosition(
              target:
                  _driverLocation != null
                      ? LatLng(
                        _driverLocation!.latitude,
                        _driverLocation!.longitude,
                      )
                      : _defaultLocation,
              zoom: 15,
            ),
            markers: _getMarkers(),
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
          ),

          // Tracking Info Panel
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 10,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Handle bar
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        // Driver info
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: Colors.blue,
                              child: Text(
                                widget.driverName.isNotEmpty
                                    ? widget.driverName[0].toUpperCase()
                                    : 'D',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.driverName,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    _driverLocation?.status == 'available'
                                        ? 'Available'
                                        : 'On the way',
                                    style: TextStyle(
                                      color:
                                          _driverLocation?.status == 'available'
                                              ? Colors.green
                                              : Colors.orange,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.phone),
                              onPressed: () {
                                // TODO: Implement call driver functionality
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Calling driver...'),
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.chat),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (context) => ChatScreen(
                                          rideId: widget.rideId.toString(),
                                          driverName: widget.driverName,
                                          driverId: widget.driverId.toString(),
                                        ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),

                        const SizedBox(height: 20),

                        // ETA and Distance
                        Row(
                          children: [
                            Expanded(
                              child: _buildInfoCard(
                                icon: Icons.access_time,
                                title: 'ETA',
                                value: _gpsService.formatETA(
                                  _rideTracking?.etaMinutes,
                                ),
                                color: Colors.blue,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildInfoCard(
                                icon: Icons.directions_car,
                                title: 'Distance',
                                value: _gpsService.formatDistance(
                                  _rideTracking?.distanceMeters,
                                ),
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // Live status and last updated
                        Row(
                          children: [
                            if (_isUpdating)
                              Row(
                                children: [
                                  AnimatedBuilder(
                                    animation: _pulseController,
                                    builder: (context, child) {
                                      return Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: Colors.green.withOpacity(
                                            0.5 +
                                                (0.5 * _pulseController.value),
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Live',
                                    style: TextStyle(
                                      color: Colors.green[600],
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            if (_driverLocation != null)
                              Text(
                                ' • Updated: ${_formatLastUpdated(_driverLocation!.lastUpdated)}',
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  String _formatLastUpdated(DateTime lastUpdated) {
    final now = DateTime.now();
    final difference = now.difference(lastUpdated);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} min ago';
    } else {
      return '${difference.inHours} h ago';
    }
  }
}
