import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/chat_message.dart';
import 'chat_screen.dart';
import '../../../config/api_constants.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  List<Map<String, dynamic>> _activeRides = [];
  bool _isLoading = true;
  String? _currentUserId;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadActiveRides();
  }

  Future<void> _loadActiveRides() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      final prefs = await SharedPreferences.getInstance();
      _currentUserId =
          prefs.getString('user_id') ??
          prefs.getString('customer_id') ??
          prefs.getString('id');

      print('Loading active rides for user: $_currentUserId');

      if (_currentUserId != null) {
        final token = prefs.getString('auth_token');
        print('Token available: ${token != null}');

        final response = await http.get(
          Uri.parse(ApiConstants.customerActiveRidesUrl),
          headers: {
            'Content-Type': 'application/json',
            if (token != null) 'Authorization': 'Bearer $token',
          },
        );

        print('API Response Status: ${response.statusCode}');
        print('API Response Body: ${response.body}');

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final rides = List<Map<String, dynamic>>.from(data['rides'] ?? []);

          setState(() {
            _activeRides = rides;
            _isLoading = false;
          });

          print('Loaded ${rides.length} active rides');
        } else {
          print('API Error: ${response.statusCode} - ${response.body}');
          // Fallback to mock data if API fails
          _loadMockRides();
        }
      } else {
        print('No user ID found, using mock data');
        _loadMockRides();
      }
    } catch (e) {
      print('Error loading active rides: $e');
      setState(() {
        _errorMessage = 'Failed to load rides: $e';
        _isLoading = false;
      });
      // Fallback to mock data
      _loadMockRides();
    }
  }

  void _loadMockRides() {
    print('Loading mock rides data');
    setState(() {
      _activeRides = [
        {
          'id': '109',
          'driver_name': 'John Driver',
          'driver_id': 'driver_1',
          'status': 'in_progress',
          'pickup_location': '123 Main St, City',
          'dropoff_location': '456 Oak Ave, Downtown',
        },
        {
          'id': '110',
          'driver_name': 'Sarah Smith',
          'driver_id': 'driver_2',
          'status': 'accepted',
          'pickup_location': '789 Pine Rd, Suburb',
          'dropoff_location': '321 Elm St, Center',
        },
      ];
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chats'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadActiveRides,
          ),
          IconButton(
            icon: const Icon(Icons.bug_report),
            onPressed: _showDebugInfo,
          ),
        ],
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _activeRides.isEmpty
              ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.chat_bubble_outline,
                      size: 64,
                      color: Colors.grey[400],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No active rides',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Start a ride to chat with your driver',
                      style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.symmetric(horizontal: 24),
                        decoration: BoxDecoration(
                          color: Colors.red[50],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red[200]!),
                        ),
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.red[700],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () {
                        // Navigate to home to book a ride
                        Navigator.of(context).pushReplacementNamed('/home');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                      ),
                      child: const Text('Book a Ride'),
                    ),
                  ],
                ),
              )
              : RefreshIndicator(
                onRefresh: _loadActiveRides,
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _activeRides.length,
                  itemBuilder: (context, index) {
                    final ride = _activeRides[index];
                    return _buildChatCard(ride);
                  },
                ),
              ),
    );
  }

  Widget _buildChatCard(Map<String, dynamic> ride) {
    final driverName = ride['driver_name'] ?? 'Driver';
    final rideId = ride['id'].toString();
    final status = ride['status'] ?? 'unknown';
    final pickupLocation = ride['pickup_location'] ?? 'Pickup location';
    final dropoffLocation = ride['dropoff_location'] ?? 'Dropoff location';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () {
          print('Opening chat for ride: $rideId with driver: $driverName');
          Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (context) => ChatScreen(
                    rideId: rideId,
                    driverName: driverName,
                    driverId: ride['driver_id']?.toString() ?? '',
                  ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Driver avatar
              CircleAvatar(
                radius: 24,
                backgroundColor: Colors.blue,
                child: Text(
                  driverName.isNotEmpty ? driverName[0].toUpperCase() : 'D',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 16),

              // Ride info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          driverName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _getStatusColor(status),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _getStatusText(status),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'From: $pickupLocation',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'To: $dropoffLocation',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              // Chat icon
              const Icon(
                Icons.chat_bubble_outline,
                color: Colors.blue,
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDebugInfo() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Chat List Debug Info'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('User ID: $_currentUserId'),
                Text('Active Rides: ${_activeRides.length}'),
                Text('Is Loading: $_isLoading'),
                if (_errorMessage != null) Text('Error: $_errorMessage'),
                const SizedBox(height: 16),
                const Text('Rides:'),
                ..._activeRides.map(
                  (ride) => Text(
                    '• ${ride['driver_name']} (ID: ${ride['id']}) - ${ride['status']}',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _loadMockRides();
                },
                child: const Text('Load Mock Data'),
              ),
            ],
          ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'accepted':
        return Colors.green;
      case 'in_progress':
        return Colors.orange;
      case 'picked_up':
        return Colors.blue;
      case 'completed':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  String _getStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'accepted':
        return 'Accepted';
      case 'in_progress':
        return 'On Way';
      case 'picked_up':
        return 'Picked Up';
      case 'completed':
        return 'Completed';
      default:
        return 'Unknown';
    }
  }
}
