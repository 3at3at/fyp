import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../../services/geocoding_service.dart';
import '../../../config/api_constants.dart';

class RideHistoryScreen extends StatefulWidget {
  const RideHistoryScreen({super.key});

  @override
  State<RideHistoryScreen> createState() => _RideHistoryScreenState();
}

class _RideHistoryScreenState extends State<RideHistoryScreen> {
  List<Map<String, dynamic>> _rides = [];
  bool _isLoading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _loadRideHistory();
  }

  Future<Map<String, String>> _cleanupAddresses(
    String pickup,
    String dropoff,
    dynamic pickupLat,
    dynamic pickupLng,
    dynamic dropoffLat,
    dynamic dropoffLng,
  ) async {
    try {
      String cleanedPickup = pickup;
      String cleanedDropoff = dropoff;

      // Convert coordinates to double if they're strings
      double? pLat, pLng, dLat, dLng;

      if (pickupLat != null) {
        pLat =
            pickupLat is String
                ? double.tryParse(pickupLat)
                : pickupLat?.toDouble();
      }
      if (pickupLng != null) {
        pLng =
            pickupLng is String
                ? double.tryParse(pickupLng)
                : pickupLng?.toDouble();
      }
      if (dropoffLat != null) {
        dLat =
            dropoffLat is String
                ? double.tryParse(dropoffLat)
                : dropoffLat?.toDouble();
      }
      if (dropoffLng != null) {
        dLng =
            dropoffLng is String
                ? double.tryParse(dropoffLng)
                : dropoffLng?.toDouble();
      }

      // Clean pickup address
      if (pLat != null && pLng != null) {
        cleanedPickup = await GeocodingService.cleanupLocationDisplay(
          pickup,
          latitude: pLat,
          longitude: pLng,
        );
      }

      // Clean dropoff address
      if (dLat != null && dLng != null) {
        cleanedDropoff = await GeocodingService.cleanupLocationDisplay(
          dropoff,
          latitude: dLat,
          longitude: dLng,
        );
      }

      return {'pickup': cleanedPickup, 'dropoff': cleanedDropoff};
    } catch (e) {
      print('Error cleaning addresses: $e');
      return {'pickup': pickup, 'dropoff': dropoff};
    }
  }

  Future<void> _loadRideHistory() async {
    try {
      setState(() {
        _isLoading = true;
        _error = '';
      });

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token == null) {
        setState(() {
          _error = 'No authentication token found. Please login again.';
          _isLoading = false;
        });
        return;
      }

      print('🔍 Loading ride history...');
      print('🔑 Token: ${token.substring(0, 20)}...');

      final response = await http.get(
        Uri.parse(ApiConstants.customerRidesUrl),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      );

      print('📡 Response status: ${response.statusCode}');
      print('📡 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print('📊 Decoded data: $data');

        final rides = data['rides'] ?? [];
        print('🚗 Found ${rides.length} rides');

        setState(() {
          _rides = List<Map<String, dynamic>>.from(rides);
          _isLoading = false;
        });
      } else if (response.statusCode == 401) {
        setState(() {
          _error = 'Authentication failed. Please login again.';
          _isLoading = false;
        });
      } else if (response.statusCode == 404) {
        setState(() {
          _error = 'Ride history endpoint not found.';
          _isLoading = false;
        });
      } else {
        setState(() {
          _error =
              'Failed to load ride history (Status: ${response.statusCode})';
          _isLoading = false;
        });
      }
    } catch (e) {
      print('❌ Error loading ride history: $e');
      setState(() {
        _error = 'Error loading ride history: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF121212)
              : const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor:
            Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF1E1E1E)
                : Colors.white,
        elevation: 0,
        title: Text(
          'Ride History',
          style: TextStyle(
            color:
                Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : const Color(0xFF2C3E50),
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(
            Icons.arrow_back,
            color:
                Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : const Color(0xFF2C3E50),
          ),
        ),
        actions: [
          IconButton(
            onPressed: _loadRideHistory,
            icon: const Icon(Icons.refresh, color: Color(0xFF3498DB)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body:
          _isLoading
              ? _buildLoadingState()
              : _error.isNotEmpty
              ? _buildErrorState()
              : _buildRideHistory(),
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: CircularProgressIndicator(
        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3498DB)),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFE74C3C).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline,
                color: Color(0xFFE74C3C),
                size: 48,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Error Loading Ride History',
              style: TextStyle(
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : const Color(0xFF2C3E50),
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error,
              style: TextStyle(
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white.withOpacity(0.7)
                        : const Color(0xFF7F8C8D),
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loadRideHistory,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3498DB),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Try Again',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRideHistory() {
    if (_rides.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF7F8C8D).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.history,
                color: Color(0xFF7F8C8D),
                size: 48,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No Rides Yet',
              style: TextStyle(
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : const Color(0xFF2C3E50),
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your ride history will appear here',
              style: TextStyle(
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white.withOpacity(0.7)
                        : const Color(0xFF7F8C8D),
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadRideHistory,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _rides.length,
        itemBuilder: (context, index) {
          final ride = _rides[index];
          return _buildRideCard(ride, index);
        },
      ),
    );
  }

  Widget _buildRideCard(Map<String, dynamic> ride, int index) {
    final status = ride['status'] ?? 'unknown';
    final pickup = ride['pickup_location'] ?? 'Unknown';
    final dropoff = ride['dropoff_location'] ?? 'Unknown';
    // Prefer AI/final fare over legacy fare
    double fare = 0.0;
    if (ride['ai_fare'] != null) {
      fare = double.tryParse(ride['ai_fare'].toString()) ?? 0.0;
    } else if (ride['final_fare'] != null) {
      fare = double.tryParse(ride['final_fare'].toString()) ?? 0.0;
    } else if (ride['fare'] != null) {
      fare = double.tryParse(ride['fare'].toString()) ?? 0.0;
    }
    final createdAt = ride['created_at'] ?? '';
    final scheduledAt = ride['scheduled_at'];
    final driverName = ride['driver']?['name'] ?? 'Unknown Driver';

    // Extract coordinates for address cleanup
    final pickupLat = ride['pickup_latitude'];
    final pickupLng = ride['pickup_longitude'];
    final dropoffLat = ride['destination_latitude'];
    final dropoffLng = ride['destination_longitude'];

    return FutureBuilder<Map<String, String>>(
      future: _cleanupAddresses(
        pickup,
        dropoff,
        pickupLat,
        pickupLng,
        dropoffLat,
        dropoffLng,
      ),
      builder: (context, snapshot) {
        final cleanedPickup = snapshot.data?['pickup'] ?? pickup;
        final cleanedDropoff = snapshot.data?['dropoff'] ?? dropoff;

        return GestureDetector(
          onTap: () => _showRideDetails(ride),
          child: Container(
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color:
                  Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF1E1E1E)
                      : Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color:
                      Theme.of(context).brightness == Brightness.dark
                          ? Colors.black.withOpacity(0.3)
                          : const Color(0xFF2C3E50).withOpacity(0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                // Header with status and date
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _getStatusColor(status).withOpacity(0.1),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _getStatusColor(status),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _getStatusText(status),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _formatDate(createdAt),
                        style: TextStyle(
                          color:
                              Theme.of(context).brightness == Brightness.dark
                                  ? Colors.white.withOpacity(0.7)
                                  : const Color(0xFF7F8C8D),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                // Ride details
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Pickup location
                      _buildLocationRow(
                        icon: Icons.my_location,
                        label: 'Pickup',
                        location: cleanedPickup,
                        color: const Color(0xFF27AE60),
                      ),
                      const SizedBox(height: 12),

                      // Dropoff location
                      _buildLocationRow(
                        icon: Icons.location_on,
                        label: 'Dropoff',
                        location: cleanedDropoff,
                        color: const Color(0xFFE74C3C),
                      ),
                      const SizedBox(height: 16),

                      // Driver info
                      if (driverName != 'Unknown Driver')
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF3498DB).withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.person,
                                color: Color(0xFF3498DB),
                                size: 16,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Driver',
                                    style: TextStyle(
                                      color:
                                          Theme.of(context).brightness ==
                                                  Brightness.dark
                                              ? Colors.white.withOpacity(0.7)
                                              : const Color(0xFF7F8C8D),
                                      fontSize: 12,
                                    ),
                                  ),
                                  Text(
                                    driverName,
                                    style: TextStyle(
                                      color:
                                          Theme.of(context).brightness ==
                                                  Brightness.dark
                                              ? Colors.white
                                              : const Color(0xFF2C3E50),
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                      const SizedBox(height: 16),

                      // Fare and actions
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Fare',
                                  style: TextStyle(
                                    color: const Color(0xFF7F8C8D),
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  '\$${fare.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    color: Color(0xFF2C3E50),
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (status == 'completed')
                            ElevatedButton(
                              onPressed: () => _rateRide(ride),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF3498DB),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: const Text(
                                'Rate',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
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
        );
      },
    );
  }

  void _showRideDetails(Map<String, dynamic> ride) {
    final status = ride['status'] ?? 'unknown';
    final pickup = ride['pickup_location'] ?? 'Unknown';
    final dropoff = ride['dropoff_location'] ?? 'Unknown';
    final fare = ride['fare'] ?? 0.0;
    final createdAt = ride['created_at'] ?? '';
    final driver = ride['driver'];
    final driverName = driver?['name'] ?? 'Unknown Driver';
    final driverPhone = driver?['phone'] ?? 'N/A';
    final motorcycle = driver?['motorcycle'];

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _getStatusColor(status),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _getStatusText(status),
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
              const SizedBox(width: 8),
              const Text('Ride Details'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Date and Time
                _buildDetailRow('Date & Time', _formatDate(createdAt)),
                const SizedBox(height: 12),

                // Pickup Location
                _buildDetailRow('Pickup', pickup),
                const SizedBox(height: 12),

                // Dropoff Location
                _buildDetailRow('Dropoff', dropoff),
                const SizedBox(height: 12),

                // Driver Information
                _buildDetailRow('Driver', driverName),
                if (driverPhone != 'N/A') ...[
                  const SizedBox(height: 8),
                  _buildDetailRow('Phone', driverPhone),
                ],

                // Motorcycle Information
                if (motorcycle != null) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Motorcycle Details',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  if (motorcycle['brand'] != null ||
                      motorcycle['model'] != null)
                    _buildDetailRow(
                      'Vehicle',
                      '${motorcycle['brand'] ?? ''} ${motorcycle['model'] ?? ''}'
                          .trim(),
                    ),
                  if (motorcycle['color'] != null)
                    _buildDetailRow('Color', motorcycle['color']),
                  if (motorcycle['license_plate'] != null)
                    _buildDetailRow(
                      'License Plate',
                      motorcycle['license_plate'],
                    ),
                  if (motorcycle['year'] != null)
                    _buildDetailRow('Year', motorcycle['year']),
                ],

                const SizedBox(height: 12),

                // Fare
                _buildDetailRow('Fare', '\$${fare.toStringAsFixed(2)}'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildLocationRow({
    required IconData icon,
    required String label,
    required String location,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 16),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color:
                      Theme.of(context).brightness == Brightness.dark
                          ? Colors.white.withOpacity(0.7)
                          : const Color(0xFF7F8C8D),
                  fontSize: 12,
                ),
              ),
              Text(
                location,
                style: TextStyle(
                  color:
                      Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : const Color(0xFF2C3E50),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return const Color(0xFF27AE60);
      case 'cancelled':
        return const Color(0xFFE74C3C);
      case 'in_progress':
        return const Color(0xFF3498DB);
      case 'accepted':
        return const Color(0xFFF39C12);
      case 'pending':
        return const Color(0xFF9B59B6);
      default:
        return const Color(0xFF7F8C8D);
    }
  }

  String _getStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return 'COMPLETED';
      case 'cancelled':
        return 'CANCELLED';
      case 'in_progress':
        return 'IN PROGRESS';
      case 'accepted':
        return 'ACCEPTED';
      case 'pending':
        return 'PENDING';
      default:
        return 'UNKNOWN';
    }
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return 'Unknown Date';
    }
  }

  void _rateRide(Map<String, dynamic> ride) async {
    double tempRating = 5;
    final commentController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Rate your ride'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Simple star row 1..5
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final filled = i < tempRating.round();
                  return IconButton(
                    onPressed: () {
                      tempRating = (i + 1).toDouble();
                      (context as Element).markNeedsBuild();
                    },
                    icon: Icon(
                      filled ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: commentController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Optional comment',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Submit'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      final response = await http.post(
        Uri.parse('${ApiConstants.baseUrl}/feedback'),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'ride_id': ride['id'],
          'rating': tempRating.round(),
          'comment':
              commentController.text.trim().isEmpty
                  ? null
                  : commentController.text.trim(),
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Thanks for your feedback!')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Rating failed: ${response.statusCode}')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }
}
