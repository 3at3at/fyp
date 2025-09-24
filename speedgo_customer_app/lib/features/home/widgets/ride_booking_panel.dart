import 'package:flutter/material.dart';
import 'package:google_places_autocomplete_text_field/google_places_autocomplete_text_field.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:speedgo_customer_app/features/home/models/stop_model.dart';
import 'ai_fare_display.dart';
import 'ai_route_selector.dart';
import '../../../services/ai_route_service.dart';
import '../../chat/screens/chat_screen.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../config/api_constants.dart';
import '../../notifications/services/notification_service.dart';

class RideBookingPanel extends StatefulWidget {
  final List<Stop> stops;
  final List<TextEditingController> controllers;
  final Function(int, Prediction) onStopSelected;
  final VoidCallback onAddStop;
  final Function(int) onRemoveStop; // Add remove stop callback
  final VoidCallback onGetFare;
  final VoidCallback onBookRide;
  final Function(DateTime?) onScheduledTimeChanged;
  final Function(Map<String, dynamic>)? onRouteSelected;
  final Map<String, dynamic>? activeRide;
  final bool isTrackingActive;
  final Map<String, dynamic>? pendingRide;
  final VoidCallback? onRideCancelled;
  final Function(Map<String, dynamic>)? onAIFareCalculated;

  const RideBookingPanel({
    super.key,
    required this.stops,
    required this.controllers,
    required this.onStopSelected,
    required this.onAddStop,
    required this.onRemoveStop, // Add remove stop callback
    required this.onGetFare,
    required this.onBookRide,
    required this.onScheduledTimeChanged,
    this.onRouteSelected,
    this.activeRide,
    this.isTrackingActive = false,
    this.pendingRide,
    this.onRideCancelled,
    this.onAIFareCalculated,
  });

  @override
  State<RideBookingPanel> createState() => _RideBookingPanelState();
}

class _RideBookingPanelState extends State<RideBookingPanel> {
  bool _isScheduled = false;
  DateTime? _scheduledTime;
  Map<String, dynamic>? _selectedRoute;
  final NotificationService _notificationService = NotificationService();

  Widget _buildLocationField(int index) {
    final isPickup = index == 0;
    final isDropoff = index == widget.stops.length - 1;
    final isStop = !isPickup && !isDropoff; // Check if it's a middle stop

    String labelText = 'Stop ${index}';
    if (isPickup) labelText = 'Pickup Location';
    if (isDropoff) labelText = 'Destination';

    String hintText = 'Enter a location';
    if (isPickup) hintText = 'Where to pick you up?';
    if (isDropoff) hintText = 'Where to drop you off?';

    return Container(
      margin: const EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isPickup
                    ? Icons.my_location
                    : (isDropoff ? Icons.location_on : Icons.flag),
                color: Theme.of(context).primaryColor,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  labelText,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.color?.withOpacity(0.7),
                  ),
                ),
              ),
              // Add remove button only for middle stops (not pickup or dropoff)
              if (isStop)
                IconButton(
                  onPressed: () => widget.onRemoveStop(index),
                  icon: Icon(
                    Icons.remove_circle_outline,
                    color: Colors.red[400],
                    size: 20,
                  ),
                  tooltip: 'Remove stop',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color:
                  Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF2A2A2A)
                      : Colors.grey[50],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.grey[600]!
                        : Colors.grey[300]!,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: GooglePlacesAutoCompleteTextFormField(
              textEditingController: widget.controllers[index],
              googleAPIKey: "AIzaSyDUAPMhKz0uqqwkVoWTdwpb0U9QSlpYHqE",
              debounceTime: 400,
              countries: const [],
              fetchCoordinates: true,
              onSuggestionClicked: (prediction) {
                widget.controllers[index].text = prediction.description!;
                widget.onStopSelected(index, prediction);
              },
              style: TextStyle(
                fontSize: 16,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddStopButton() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      child: OutlinedButton.icon(
        icon: const Icon(Icons.add_location_alt, size: 18),
        label: const Text('Add Stop'),
        onPressed: widget.onAddStop,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }

  Widget _buildScheduledRideSection() {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color:
            Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF2C2C2C)
                : Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color:
              Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF404040)
                  : Colors.grey[300]!,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.schedule,
                    color: Theme.of(context).primaryColor,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Schedule for Later',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color:
                          Theme.of(context).brightness == Brightness.dark
                              ? Colors.white
                              : Colors.black,
                    ),
                  ),
                ],
              ),
              Switch(
                value: _isScheduled,
                onChanged: (value) {
                  setState(() {
                    _isScheduled = value;
                    if (!value) {
                      _scheduledTime = null;
                      widget.onScheduledTimeChanged(null);
                    }
                  });
                },
              ),
            ],
          ),
          if (_isScheduled) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text(
                  _scheduledTime != null
                      ? '${_scheduledTime!.day}/${_scheduledTime!.month}/${_scheduledTime!.year} at ${_scheduledTime!.hour.toString().padLeft(2, '0')}:${_scheduledTime!.minute.toString().padLeft(2, '0')}'
                      : 'Pick Date & Time',
                ),
                onPressed: () async {
                  final now = DateTime.now();
                  final minimumTime = now.add(const Duration(minutes: 15));

                  final DateTime? pickedDate = await showDatePicker(
                    context: context,
                    initialDate: now,
                    firstDate: now,
                    lastDate: now.add(const Duration(days: 30)),
                  );

                  if (pickedDate == null) return;

                  final TimeOfDay? pickedTime = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay.fromDateTime(minimumTime),
                  );

                  if (pickedTime == null) return;

                  final selectedDateTime = DateTime(
                    pickedDate.year,
                    pickedDate.month,
                    pickedDate.day,
                    pickedTime.hour,
                    pickedTime.minute,
                  );

                  if (selectedDateTime.isBefore(minimumTime)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Please select a time at least 15 minutes in the future.',
                        ),
                      ),
                    );
                    return;
                  }

                  setState(() {
                    _scheduledTime = selectedDateTime;
                  });
                  widget.onScheduledTimeChanged(_scheduledTime);
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  bool _shouldShowAIFare() {
    // Show AI fare when we have at least pickup and dropoff locations
    return widget.stops.length >= 2 &&
        widget.stops[0].prediction != null &&
        widget.stops[widget.stops.length - 1].prediction != null;
  }

  bool _shouldShowAIRoute() {
    // Show AI route when we have at least pickup and dropoff locations
    return widget.stops.length >= 2 &&
        widget.stops[0].prediction != null &&
        widget.stops[widget.stops.length - 1].prediction != null;
  }

  Widget _buildAIFareSection() {
    // Get pickup and dropoff coordinates
    final pickup = widget.stops[0].prediction!;
    final dropoff = widget.stops[widget.stops.length - 1].prediction!;

    final pickupLatLng = LatLng(
      double.parse(pickup.lat!),
      double.parse(pickup.lng!),
    );

    final dropoffLatLng = LatLng(
      double.parse(dropoff.lat!),
      double.parse(dropoff.lng!),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '🤖 Smart Fare Prediction',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color:
                Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : Colors.black,
          ),
        ),
        const SizedBox(height: 8),
        AIFareDisplay(
          pickup: pickupLatLng,
          dropoff: dropoffLatLng,
          rideTime: _scheduledTime ?? DateTime.now(),
          selectedRoute: _selectedRoute,
          onFareCalculated: () {
            // Optional: Handle when fare is calculated
          },
          onFareDataCalculated: widget.onAIFareCalculated,
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: widget.onBookRide,
            child: const Text('Book Ride Now'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12), // Reduced padding to prevent overflow
      decoration: BoxDecoration(
        color:
            Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF1A1A1A)
                : Colors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(
                  vertical: 6,
                ), // Reduced margin
                decoration: BoxDecoration(
                  color:
                      Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey[600]
                          : Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12), // Reduced spacing
            Text(
              'Book Your Ride',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Where would you like to go today?',
              style: TextStyle(
                fontSize: 16,
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white.withOpacity(0.7)
                        : Colors.grey[600],
              ),
            ),
            const SizedBox(height: 16), // Reduced spacing
            // Active Ride Display with Chat
            if (widget.isTrackingActive && widget.activeRide != null)
              _buildActiveRideSection(),

            // Pending Ride Display (when ride is booked but no driver accepted yet)
            if (widget.pendingRide != null && !widget.isTrackingActive)
              _buildPendingRideSection(),

            ...List.generate(
              widget.stops.length,
              (index) => _buildLocationField(index),
            ),
            if (widget.stops.length < 5) _buildAddStopButton(),

            _buildScheduledRideSection(),
            const SizedBox(height: 12), // Reduced spacing
            // AI Fare Display
            if (_shouldShowAIFare()) _buildAIFareSection(),

            // AI Route Optimization
            if (_shouldShowAIRoute()) _buildAIRouteSection(),

            const SizedBox(height: 12), // Reduced spacing
            _buildActionButtons(),
            const SizedBox(height: 16), // Reduced bottom spacing
          ],
        ),
      ),
    );
  }

  Widget _buildAIRouteSection() {
    // Get pickup and dropoff coordinates
    final pickup = widget.stops[0].prediction!;
    final dropoff = widget.stops[widget.stops.length - 1].prediction!;

    final pickupLatLng = LatLng(
      double.parse(pickup.lat!),
      double.parse(pickup.lng!),
    );

    final dropoffLatLng = LatLng(
      double.parse(dropoff.lat!),
      double.parse(dropoff.lng!),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '🎯 Smart Route Optimization',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color:
                Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : Colors.black,
          ),
        ),
        const SizedBox(height: 8),
        AIRouteSelector(
          key: ValueKey(
            '${pickupLatLng.latitude}_${pickupLatLng.longitude}_${dropoffLatLng.latitude}_${dropoffLatLng.longitude}',
          ),
          pickup: pickupLatLng,
          dropoff: dropoffLatLng,
          initialPreference: RoutePreference.balanced,
          onRouteSelected: (selectedRoute) {
            setState(() {
              _selectedRoute = selectedRoute;
            });
            print(
              '🎯 Ride booking panel - Selected route: ${selectedRoute['route_id']}',
            );
            print(
              '   Distance: ${selectedRoute['distance'].toStringAsFixed(1)}km',
            );
            print(
              '   Duration: ${selectedRoute['duration'].toStringAsFixed(0)}min',
            );
            // Notify parent (home screen) about route selection
            widget.onRouteSelected?.call(selectedRoute);
          },
          onRoutesLoaded: (routes) {
            print('Loaded ${routes.length} routes');
            if (routes.isNotEmpty) {
              setState(() {
                _selectedRoute = routes.first; // Select first route by default
              });
            }
          },
        ),
      ],
    );
  }

  Widget _buildActiveRideSection() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16), // Reduced margin
      padding: const EdgeInsets.all(12), // Reduced padding
      decoration: BoxDecoration(
        color: Colors.blue.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withOpacity(0.3), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.green,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.motorcycle,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Active Ride',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color:
                            Theme.of(context).brightness == Brightness.dark
                                ? Colors.white
                                : Colors.black,
                      ),
                    ),
                    Text(
                      'Driver: ${widget.activeRide!['driver_name'] ?? 'Driver'}',
                      style: TextStyle(
                        fontSize: 14,
                        color:
                            Theme.of(context).brightness == Brightness.dark
                                ? Colors.white.withOpacity(0.7)
                                : Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (context) => ChatScreen(
                            rideId: widget.activeRide!['ride_id'].toString(),
                            driverName:
                                widget.activeRide!['driver_name'] ?? 'Driver',
                            driverId:
                                widget.activeRide!['driver_id'].toString(),
                          ),
                    ),
                  );
                },
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.chat, color: Colors.white, size: 20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8), // Reduced spacing
          Row(
            children: [
              Icon(Icons.info_outline, size: 16, color: Colors.blue[600]),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Your driver is on the way.',
                  style: TextStyle(fontSize: 12, color: Colors.blue[600]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8), // Reduced spacing
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _showCancelRideDialog(),
              icon: const Icon(Icons.cancel, size: 18),
              label: const Text('Cancel Ride'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingRideSection() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16), // Reduced margin
      padding: const EdgeInsets.all(12), // Reduced padding
      decoration: BoxDecoration(
        color: Colors.orange.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withOpacity(0.3), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.schedule,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ride Request Pending',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color:
                            Theme.of(context).brightness == Brightness.dark
                                ? Colors.white
                                : Colors.black,
                      ),
                    ),
                    Text(
                      'Waiting for driver to accept...',
                      style: TextStyle(
                        fontSize: 14,
                        color:
                            Theme.of(context).brightness == Brightness.dark
                                ? Colors.white.withOpacity(0.7)
                                : Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8), // Reduced spacing
          Row(
            children: [
              Icon(Icons.info_outline, size: 16, color: Colors.orange[600]),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Your ride request has been sent to nearby drivers.',
                  style: TextStyle(fontSize: 12, color: Colors.orange[600]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8), // Reduced spacing
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _showCancelRideDialog(),
              icon: const Icon(Icons.cancel, size: 18),
              label: const Text('Cancel Ride Request'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showCancelRideDialog() {
    final isPendingRide =
        widget.pendingRide != null && !widget.isTrackingActive;
    final title = isPendingRide ? 'Cancel Ride Request' : 'Cancel Ride';
    final content =
        isPendingRide
            ? 'Are you sure you want to cancel this ride request? This action cannot be undone.'
            : 'Are you sure you want to cancel this ride? This action cannot be undone.';

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(title),
            content: Text(content),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('No, Keep Ride'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _cancelRide();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Yes, Cancel Ride'),
              ),
            ],
          ),
    );
  }

  Future<void> _cancelRide() async {
    try {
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
              Text('Cancelling ride...'),
            ],
          ),
          duration: Duration(seconds: 2),
        ),
      );

      // Get the ride ID from either active ride or pending ride
      final rideId =
          widget.activeRide?['ride_id'] ?? widget.pendingRide?['ride_id'];

      if (rideId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No ride to cancel'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // Call the cancel ride API
      print('🚫 Cancelling ride ID: $rideId');
      final response = await http
          .post(
            Uri.parse('${ApiConstants.baseUrl}/ride/cancel'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${await _getToken()}',
            },
            body: jsonEncode({
              'ride_id': rideId,
              'reason': 'Cancelled by customer',
            }),
          )
          .timeout(const Duration(seconds: 8));

      print('🚫 Cancel response status: ${response.statusCode}');
      print('🚫 Cancel response body: ${response.body}');

      if (response.statusCode == 200) {
        // Store cancellation notification
        await _notificationService.addRideCancelledNotification(
          rideId: rideId.toString(),
          reason: 'Cancelled by customer',
          cancelledBy: 'customer',
        );

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ride cancelled successfully'),
            backgroundColor: Colors.green,
          ),
        );

        // Immediately update the UI by calling the callback
        if (widget.onRideCancelled != null) {
          widget.onRideCancelled!();
        }
      } else {
        // Handle non-JSON responses or JSON parsing errors
        String errorMessage = 'Failed to cancel ride';
        try {
          final data = jsonDecode(response.body);
          errorMessage = data['message'] ?? 'Failed to cancel ride';
        } catch (jsonError) {
          // If response is not JSON, use the raw response body or status code
          print('❌ JSON parsing error: $jsonError');
          print('❌ Response body: ${response.body}');
          print('❌ Response status: ${response.statusCode}');

          if (response.body.isNotEmpty) {
            errorMessage = 'Server error: ${response.body}';
          } else {
            errorMessage = 'Server error (Status: ${response.statusCode})';
          }
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error cancelling ride: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }
}
