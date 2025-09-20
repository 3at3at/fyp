import 'package:flutter/material.dart';
import '../models/active_ride.dart';
import '../services/gps_tracking_service.dart';
import 'live_tracking_screen.dart';

class ActiveRidesScreen extends StatefulWidget {
  const ActiveRidesScreen({Key? key}) : super(key: key);

  @override
  State<ActiveRidesScreen> createState() => _ActiveRidesScreenState();
}

class _ActiveRidesScreenState extends State<ActiveRidesScreen> {
  final GpsTrackingService _gpsService = GpsTrackingService();
  List<ActiveRide> _activeRides = [];
  bool _isLoading = true;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _loadActiveRides();
  }

  Future<void> _loadActiveRides() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = '';
      });

      final rides = await _gpsService.getActiveRides();

      setState(() {
        _activeRides = rides;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load active rides: $e';
      });
    }
  }

  void _trackRide(ActiveRide ride) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => LiveTrackingScreen(
              rideId: ride.rideId,
              driverId: ride.driverId,
              driverName: ride.driverName,
              activeRide: ride, // Pass the full ride data
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF121212)
              : const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('My Active Rides'),
        backgroundColor:
            Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF1E1E1E)
                : Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadActiveRides,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Loading your active rides...',
              style: TextStyle(
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : const Color(0xFF2C3E50),
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              _errorMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : const Color(0xFF2C3E50),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadActiveRides,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_activeRides.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.directions_car, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'No Active Rides',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'You don\'t have any active rides at the moment.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Go Back'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadActiveRides,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _activeRides.length,
        itemBuilder: (context, index) {
          final ride = _activeRides[index];
          return _buildRideCard(ride);
        },
      ),
    );
  }

  Widget _buildRideCard(ActiveRide ride) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with ride ID and status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Ride #${ride.rideId}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _getStatusColor(ride.status),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _getStatusText(ride.status),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Driver info
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.blue,
                  child: Text(
                    ride.driverName.isNotEmpty
                        ? ride.driverName[0].toUpperCase()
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
                        ride.driverName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        ride.driverPhone,
                        style: TextStyle(color: Colors.grey[600], fontSize: 14),
                      ),
                      if (ride.driverMotorcycle != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.motorcycle, size: 14, color: Colors.grey[600]),
                            const SizedBox(width: 4),
                            Text(
                              '${ride.driverMotorcycle!.brand ?? ''} ${ride.driverMotorcycle!.model ?? ''}',
                              style: TextStyle(color: Colors.grey[600], fontSize: 12),
                            ),
                            if (ride.driverMotorcycle!.color != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: _getColorFromString(ride.driverMotorcycle!.color!),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.grey[400]!, width: 1),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (ride.driverMotorcycle!.licensePlate != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Plate: ${ride.driverMotorcycle!.licensePlate}',
                            style: TextStyle(color: Colors.grey[600], fontSize: 12),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.phone, color: Colors.blue),
                  onPressed: () {
                    // TODO: Implement call driver functionality
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Calling ${ride.driverName}...')),
                    );
                  },
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Locations
            _buildLocationInfo(
              Icons.location_on,
              'Pickup',
              ride.pickupLocation,
              Colors.green,
            ),
            const SizedBox(height: 8),
            _buildLocationInfo(
              Icons.location_on,
              'Dropoff',
              ride.dropoffLocation,
              Colors.red,
            ),

            const SizedBox(height: 16),

            // Track button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _trackRide(ride),
                icon: const Icon(Icons.map),
                label: const Text('Track Ride', style: TextStyle(fontSize: 16)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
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
      ),
    );
  }

  Widget _buildLocationInfo(
    IconData icon,
    String label,
    String address,
    Color color,
  ) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                address,
                style: const TextStyle(fontSize: 14),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _getColorFromString(String colorName) {
    switch (colorName.toLowerCase()) {
      case 'red':
        return Colors.red;
      case 'blue':
        return Colors.blue;
      case 'green':
        return Colors.green;
      case 'yellow':
        return Colors.yellow;
      case 'orange':
        return Colors.orange;
      case 'purple':
        return Colors.purple;
      case 'pink':
        return Colors.pink;
      case 'brown':
        return Colors.brown;
      case 'black':
        return Colors.black;
      case 'white':
        return Colors.white;
      case 'grey':
      case 'gray':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'accepted':
        return Colors.orange;
      case 'in_progress':
        return Colors.blue;
      case 'started':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'accepted':
        return 'Accepted';
      case 'in_progress':
        return 'In Progress';
      case 'started':
        return 'Started';
      default:
        return status.toUpperCase();
    }
  }
}
