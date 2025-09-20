import 'package:flutter/material.dart';
import 'package:speedgo_customer_app/features/notifications/screens/notifications_screen.dart';
import 'package:speedgo_customer_app/features/notifications/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:math'; // Added for Haversine formula
import '../../../config/api_constants.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _userProfile;
  bool _isLoading = true;
  int _totalRides = 0;
  int _completedRides = 0;
  double _totalSpent = 0.0;
  final NotificationService _notificationService = NotificationService();
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    // Show cached user info instantly, then refresh from backend in parallel
    _loadCachedProfile();
    // OPTIMIZED: Load all data in parallel for faster loading
    _loadAllDataInParallel();
  }

  // OPTIMIZED: Load all profile data in parallel
  Future<void> _loadAllDataInParallel() async {
    try {
      await Future.wait([
        _loadUserProfile(),
        _loadRideStats(),
        _loadUnreadCount(),
      ]);
    } catch (e) {
      print('Error loading profile data: $e');
    }
  }

  Future<void> _pickAndUploadAvatar() async {
    try {
      // Request runtime permissions on Android (Photos on Android 13+)
      if (Theme.of(context).platform == TargetPlatform.android) {
        final photos = await Permission.photos.request();
        if (!photos.isGranted) {
          // Fallback for older Android versions
          final storage = await Permission.storage.request();
          if (!storage.isGranted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Permission denied. Enable Photos permission in Settings.',
                ),
              ),
            );
            return;
          }
        }
      }

      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        imageQuality: 85,
      );
      if (picked == null) return;

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Not authenticated. Please log in.')),
        );
        return;
      }

      final request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiConstants.customerAvatarUploadUrl),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.files.add(
        await http.MultipartFile.fromPath('avatar', picked.path),
      );

      request.headers['Accept'] = 'application/json';
      final streamed = await request.send();
      final resp = await http.Response.fromStream(streamed);
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        final String newUrl = data['avatar']?.toString() ?? '';
        setState(() {
          _userProfile = {
            ...?_userProfile,
            'avatar':
                newUrl.isNotEmpty
                    ? '$newUrl?ts=${DateTime.now().millisecondsSinceEpoch}'
                    : null,
          };
        });
        // Reload profile to sync other fields and ensure avatar URL is current
        _loadUserProfile();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile photo updated'),
            backgroundColor: Color(0xFF27AE60),
          ),
        );
      } else {
        String message = 'Failed to upload photo (${resp.statusCode})';
        try {
          final data = jsonDecode(resp.body);
          if (data is Map) {
            if (data['message'] != null) message = data['message'];
            if (data['errors'] != null) message = data['errors'].toString();
          }
        } catch (_) {}
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _loadUnreadCount() async {
    final count = await _notificationService.getUnreadCount();
    setState(() {
      _unreadCount = count;
    });
  }

  // Load cached name/phone immediately so UI shows real user info even if network is slow
  Future<void> _loadCachedProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedName = prefs.getString('user_name');
      final cachedPhone = prefs.getString('user_phone');

      if ((cachedName != null && cachedName.isNotEmpty) ||
          (cachedPhone != null && cachedPhone.isNotEmpty)) {
        setState(() {
          _userProfile = {
            'name': cachedName ?? (_userProfile?['name'] ?? 'Customer'),
            'phone': cachedPhone ?? (_userProfile?['phone'] ?? ''),
            'email': _userProfile?['email'],
          };
          _isLoading = false;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadUserProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token != null) {
        print('👤 Loading profile from: ${ApiConstants.customerProfileUrl}');
        final response = await http
            .get(
              Uri.parse(ApiConstants.customerProfileUrl),
              headers: {
                'Authorization': 'Bearer $token',
                'Accept': 'application/json',
              },
            )
            .timeout(
              const Duration(seconds: 12),
            ); // Increased timeout for slower networks

        print('👤 Profile response status: ${response.statusCode}');
        print('👤 Profile response body: ${response.body}');

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          setState(() {
            _userProfile = data;
            _isLoading = false;
          });
        } else {
          // Fall back to cached data (already loaded in _loadCachedProfile)
        }
      }
    } catch (e) {
      print('Error loading profile: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadRideStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token != null) {
        print('📊 Loading ride stats from: ${ApiConstants.customerRidesUrl}');
        final response = await http
            .get(
              Uri.parse(ApiConstants.customerRidesUrl),
              headers: {
                'Authorization': 'Bearer $token',
                'Accept': 'application/json',
              },
            )
            .timeout(
              const Duration(seconds: 12),
            ); // Increased timeout to reduce false timeouts

        print('📊 Ride stats response status: ${response.statusCode}');
        print('📊 Ride stats response body: ${response.body}');

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final rides = data['rides'] ?? [];

          print('📊 Loading ride stats for ${rides.length} rides');

          double totalSpent = 0.0;
          int completedRides = 0;

          for (var ride in rides) {
            // PRIORITY 1: Get AI fare estimation that was generated during booking
            double? fare;

            // PRIORITY 1: Check for AI fare (fixed upfront price from booking)
            if (ride['ai_fare'] != null) {
              fare = double.tryParse(ride['ai_fare'].toString()) ?? 0.0;
              print(
                '🤖 AI Fare (Fixed Upfront Price): \$${fare.toStringAsFixed(2)} for ride ${ride['id']}',
              );
            }
            // PRIORITY 2: Check for final fare (what was actually paid)
            else if (ride['final_fare'] != null) {
              fare = double.tryParse(ride['final_fare'].toString()) ?? 0.0;
              print(
                '💰 Final Fare (Actual Paid): \$${fare.toStringAsFixed(2)} for ride ${ride['id']}',
              );
            }
            // PRIORITY 3: Fallback to other fare fields
            else if (ride['estimated_fare'] != null) {
              fare = double.tryParse(ride['estimated_fare'].toString()) ?? 0.0;
              print(
                '🤖 Estimated Fare from booking: \$${fare.toStringAsFixed(2)} for ride ${ride['id']}',
              );
            } else if (ride['booking_fare'] != null) {
              fare = double.tryParse(ride['booking_fare'].toString()) ?? 0.0;
              print(
                '🤖 Booking Fare: \$${fare.toStringAsFixed(2)} for ride ${ride['id']}',
              );
            }
            // PRIORITY 4: Fallback to other fare fields
            else if (ride['fare'] != null) {
              fare = double.tryParse(ride['fare'].toString()) ?? 0.0;
              print(
                '💰 Final Fare: \$${fare.toStringAsFixed(2)} for ride ${ride['id']}',
              );
            } else if (ride['amount'] != null) {
              fare = double.tryParse(ride['amount'].toString()) ?? 0.0;
              print(
                '💰 Amount: \$${fare.toStringAsFixed(2)} for ride ${ride['id']}',
              );
            }

            // PRIORITY 3: If no fare found, estimate from distance
            if (fare == null || fare <= 0) {
              fare = _estimateFareFromDistance(ride);
              print(
                '📍 Distance-based estimation: \$${fare.toStringAsFixed(2)} for ride ${ride['id']}',
              );
            }

            // Add AI fare estimation to total spent when ride completes
            if (fare > 0 && ride['status'] == 'completed') {
              totalSpent += fare;
              completedRides++;
              print(
                '✅ COMPLETED: Added \$${fare.toStringAsFixed(2)} to total spent (${ride['status']})',
              );
            } else if (fare > 0) {
              print(
                '⏳ PENDING: Ride ${ride['id']} has AI fare \$${fare.toStringAsFixed(2)} but status is ${ride['status']}',
              );
            } else {
              print(
                '❌ Ride ${ride['id']}: No valid fare found (${ride['status']})',
              );
            }
          }

          print(
            '📊 Total spent: \$${totalSpent.toStringAsFixed(2)} from $completedRides completed rides',
          );

          setState(() {
            _totalRides = rides.length;
            _completedRides = completedRides;
            _totalSpent = totalSpent;
          });
        } else {
          print('❌ Failed to load rides: ${response.statusCode}');
        }
      }
    } catch (e) {
      print('❌ Error loading ride stats: $e');
      // Set default values on error
      setState(() {
        _totalRides = 0;
        _completedRides = 0;
        _totalSpent = 0.0;
      });
    }
  }

  // Fallback fare calculation based on distance
  double _estimateFareFromDistance(Map<String, dynamic> ride) {
    try {
      // Try to get coordinates for distance calculation
      final pickupLat = ride['pickup_latitude'];
      final pickupLng = ride['pickup_longitude'];
      final dropoffLat = ride['destination_latitude'];
      final dropoffLng = ride['destination_longitude'];

      if (pickupLat != null &&
          pickupLng != null &&
          dropoffLat != null &&
          dropoffLng != null) {
        // Calculate distance using Haversine formula
        final distance = _calculateDistance(
          pickupLat.toDouble(),
          pickupLng.toDouble(),
          dropoffLat.toDouble(),
          dropoffLng.toDouble(),
        );

        // Estimate fare: $2 base + $0.8 per km
        final estimatedFare = 2.0 + (distance * 0.8);
        print(
          '📍 Estimated fare for ride ${ride['id']}: \$${estimatedFare.toStringAsFixed(2)} (${distance.toStringAsFixed(1)} km)',
        );
        return estimatedFare;
      }
    } catch (e) {
      print('❌ Error estimating fare: $e');
    }

    // Default fare if no coordinates
    return 5.0;
  }

  // Haversine formula to calculate distance between two points
  double _calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double earthRadius = 6371; // Earth's radius in kilometers

    final dLat = _degreesToRadians(lat2 - lat1);
    final dLon = _degreesToRadians(lon2 - lon1);

    final a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_degreesToRadians(lat1)) *
            cos(_degreesToRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  double _degreesToRadians(double degrees) {
    return degrees * (pi / 180);
  }

  // Test method for debugging fare calculation
  void _testFareCalculation() {
    print('🧪 Testing fare calculation...');

    // Sample ride data for testing
    final testRide = {
      'id': 'test_001',
      'status': 'completed',
      'pickup_latitude': 33.8935,
      'pickup_longitude': 35.5018,
      'destination_latitude': 33.8938,
      'destination_longitude': 35.5020,
      'fare': null, // No fare data
    };

    final estimatedFare = _estimateFareFromDistance(testRide);
    print('🧪 Test ride estimated fare: \$${estimatedFare.toStringAsFixed(2)}');

    // Test with actual fare data
    final testRideWithFare = {
      'id': 'test_002',
      'status': 'completed',
      'fare': 15.50,
    };

    print('🧪 Test ride with fare: \$${testRideWithFare['fare']}');

    // Show test results in UI
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Test completed! Check console for details.'),
        backgroundColor: Colors.blue,
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: _buildAppBar(),
      body: _isLoading ? _buildLoadingState() : _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
      elevation: 0,
      title: Text(
        'Profile',
        style: Theme.of(context).appBarTheme.titleTextStyle,
      ),
      actions: [
        IconButton(
          onPressed: _testFareCalculation,
          icon: Icon(Icons.bug_report, color: Colors.orange, size: 20),
        ),
        IconButton(
          onPressed: () {
            _loadRideStats();
            _loadUserProfile();
          },
          icon: Icon(
            Icons.refresh,
            color: Theme.of(context).primaryColor,
            size: 20,
          ),
        ),
        IconButton(
          onPressed: () => Navigator.pushNamed(context, '/settings'),
          icon: Icon(
            Icons.settings,
            color: Theme.of(context).primaryColor,
            size: 20,
          ),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: CircularProgressIndicator(
        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3498DB)),
      ),
    );
  }

  Widget _buildBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Profile Header
          _buildProfileHeader(),
          const SizedBox(height: 24),

          // Stats Cards
          _buildStatsSection(),
          const SizedBox(height: 24),

          // Menu Items
          _buildMenuSection(),
        ],
      ),
    );
  }

  Widget _buildProfileHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color:
            Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF2C2C2C)
                : Theme.of(context).cardTheme.color,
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
      child: Row(
        children: [
          // Profile Picture
          _buildAvatar(),
          const SizedBox(width: 16),

          // User Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _userProfile?['name'] ?? 'User Name',
                  style: TextStyle(
                    color:
                        Theme.of(context).brightness == Brightness.dark
                            ? Colors.white
                            : const Color(0xFF2C3E50),
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _userProfile?['phone'] ?? 'Phone Number',
                  style: TextStyle(
                    color:
                        Theme.of(context).brightness == Brightness.dark
                            ? Colors.white.withOpacity(0.7)
                            : const Color(0xFF7F8C8D),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF27AE60).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF27AE60).withOpacity(0.3),
                    ),
                  ),
                  child: const Text(
                    'Verified',
                    style: TextStyle(
                      color: Color(0xFF27AE60),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Edit Button
          IconButton(
            onPressed: () => Navigator.pushNamed(context, '/edit-profile'),
            icon: const Icon(Icons.edit, color: Color(0xFF3498DB), size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar() {
    final avatarUrl = _userProfile?['avatar'] as String?;
    final displayUrl =
        (avatarUrl != null && avatarUrl.isNotEmpty)
            ? (avatarUrl.contains('?')
                ? '$avatarUrl&v=${DateTime.now().millisecondsSinceEpoch}'
                : '$avatarUrl?v=${DateTime.now().millisecondsSinceEpoch}')
            : null;
    return GestureDetector(
      onTap: _pickAndUploadAvatar,
      child: Stack(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF3498DB),
              gradient:
                  avatarUrl == null
                      ? const LinearGradient(
                        colors: [Color(0xFF3498DB), Color(0xFF2980B9)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                      : null,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF3498DB).withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
              image:
                  displayUrl != null
                      ? DecorationImage(
                        image: NetworkImage(displayUrl),
                        fit: BoxFit.cover,
                      )
                      : null,
            ),
            child:
                displayUrl == null
                    ? const Icon(Icons.person, size: 40, color: Colors.white)
                    : null,
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.camera_alt,
                size: 16,
                color: Color(0xFF3498DB),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsSection() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                icon: Icons.local_taxi,
                title: 'Total Rides',
                value: _totalRides.toString(),
                subtitle: 'All rides',
                color: const Color(0xFF3498DB),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                icon: Icons.check_circle,
                title: 'Completed',
                value: _completedRides.toString(),
                subtitle: 'Successful rides',
                color: const Color(0xFF9B59B6),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildStatCard(
          icon: Icons.attach_money,
          title: 'Total Spent',
          value:
              _totalSpent > 0
                  ? '\$${_totalSpent.toStringAsFixed(2)}'
                  : 'No rides yet',
          subtitle:
              _totalSpent > 0 ? 'On completed rides' : 'Start your first ride!',
          color: const Color(0xFF27AE60),
          isFullWidth: true,
        ),
        if (_totalSpent > 0) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF27AE60).withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: const Color(0xFF27AE60).withOpacity(0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: const Color(0xFF27AE60),
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Fare Calculation Summary',
                      style: TextStyle(
                        color: const Color(0xFF27AE60),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '• ${_completedRides} completed rides with fixed AI fare pricing',
                  style: TextStyle(
                    color: const Color(0xFF27AE60),
                    fontSize: 11,
                  ),
                ),
                Text(
                  '• ${_totalRides - _completedRides} rides pending or cancelled',
                  style: TextStyle(
                    color: const Color(0xFF27AE60),
                    fontSize: 11,
                  ),
                ),
                if (_totalRides > 0)
                  Text(
                    '• Average fare: \$${(_totalSpent / _completedRides).toStringAsFixed(2)}',
                    style: TextStyle(
                      color: const Color(0xFF27AE60),
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String title,
    required String value,
    String? subtitle,
    required Color color,
    bool isFullWidth = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color:
            Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF2C2C2C)
                : Colors.white,
        borderRadius: BorderRadius.circular(12),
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
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              color:
                  Theme.of(context).brightness == Brightness.dark
                      ? Colors.white.withOpacity(0.7)
                      : const Color(0xFF7F8C8D),
              fontSize: 12,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildMenuSection() {
    return Container(
      decoration: BoxDecoration(
        color:
            Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF2C2C2C)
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
          _buildMenuItem(
            icon: Icons.history,
            title: 'Ride History',
            subtitle: 'View your past rides',
            onTap: () => Navigator.pushNamed(context, '/ride-history'),
            showDivider: true,
          ),
          _buildMenuItem(
            icon: Icons.contacts,
            title: 'Emergency Contacts',
            subtitle: 'Manage your emergency contacts',
            onTap: () => Navigator.pushNamed(context, '/emergency-contacts'),
            showDivider: true,
          ),
          _buildMenuItem(
            icon: Icons.attach_money,
            title: 'Payment Method',
            subtitle: 'Cash only',
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Payment method is Cash only.'),
                  backgroundColor: const Color(0xFF27AE60),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              );
            },
            showDivider: true,
          ),
          _buildMenuItem(
            icon: Icons.notifications,
            title: 'Notifications',
            subtitle: 'View all your ride notifications and messages',
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const NotificationsScreen(),
                ),
              );
              // Refresh unread count when returning from notifications screen
              _loadUnreadCount();
            },
            showDivider: true,
            badge: _unreadCount > 0 ? _unreadCount.toString() : null,
          ),
          _buildMenuItem(
            icon: Icons.security,
            title: 'Privacy & Security',
            subtitle: 'Manage your privacy settings',
            onTap: () => Navigator.pushNamed(context, '/privacy-security'),
            showDivider: true,
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required bool showDivider,
    String? badge,
  }) {
    return Column(
      children: [
        ListTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF3498DB).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: const Color(0xFF3498DB), size: 20),
          ),
          title: Text(
            title,
            style: TextStyle(
              color:
                  Theme.of(context).brightness == Brightness.dark
                      ? Colors.white
                      : const Color(0xFF2C3E50),
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: TextStyle(
              color:
                  Theme.of(context).brightness == Brightness.dark
                      ? Colors.white.withOpacity(0.7)
                      : const Color(0xFF7F8C8D),
              fontSize: 14,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              Icon(
                Icons.arrow_forward_ios,
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white.withOpacity(0.7)
                        : const Color(0xFF7F8C8D),
                size: 16,
              ),
            ],
          ),
          onTap: onTap,
        ),
        if (showDivider)
          Divider(
            height: 1,
            indent: 56,
            endIndent: 16,
            color:
                Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey[700]
                    : const Color(0xFFE0E0E0),
          ),
      ],
    );
  }

  void _showComingSoon() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('This feature is coming soon!'),
        backgroundColor: const Color(0xFF3498DB),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
