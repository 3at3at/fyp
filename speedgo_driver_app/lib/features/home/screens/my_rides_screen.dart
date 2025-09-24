import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../chat/screens/driver_chat_screen.dart';
import '../../notifications/services/notification_service.dart';
import '../../../config/api_constants.dart';
import '../../../services/api_client.dart';
import '../../../services/stats_events.dart';
import '../../../services/availability_service.dart';
import '../../../l10n/app_localizations.dart';

class MyRidesScreen extends StatefulWidget {
  const MyRidesScreen({super.key});

  @override
  State<MyRidesScreen> createState() => _MyRidesScreenState();
}

class _MyRidesScreenState extends State<MyRidesScreen> {
  List<Map<String, dynamic>> _rides = [];
  bool _loading = true;
  String _error = '';
  final NotificationService _notificationService = NotificationService();
  Timer? _pollingTimer;
  Timer? _refreshTimer;
  List<Map<String, dynamic>> _previousRides = [];
  bool _isCheckingRides = false; // Prevent multiple simultaneous API calls
  bool _isFetchingRides = false; // Prevent overlapping _fetchRides calls
  bool _everLoaded = false; // Track if we ever loaded successfully

  // Local notifications for ride updates
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  @override
  void initState() {
    super.initState();
    _initializeLocalNotifications();
    _loadCachedRides();
    _fetchRides();
    _startPolling();
    _refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) {
        _fetchRides();
      }
    });
  }

  // Initialize local notifications for ride updates
  Future<void> _initializeLocalNotifications() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
        );

    const InitializationSettings initializationSettings =
        InitializationSettings(
          android: initializationSettingsAndroid,
          iOS: initializationSettingsIOS,
        );

    await _localNotifications.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        print('Ride notification tapped: ${response.payload}');
      },
    );
  }

  // Show real notification for ride status change
  Future<void> _showRideNotification(
    String title,
    String body,
    String rideId,
  ) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
          'ride_updates',
          'Ride Updates',
          channelDescription: 'Notifications for ride status changes',
          importance: Importance.high,
          priority: Priority.high,
          showWhen: true,
          enableVibration: true,
          playSound: true,
        );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
        DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000), // Unique ID
      title,
      body,
      platformChannelSpecifics,
      payload: 'ride_$rideId',
    );
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _refreshTimer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    // OPTIMIZATION: Reduced polling frequency and added smart polling
    _pollingTimer = Timer.periodic(const Duration(seconds: 15), (timer) {
      if (mounted) {
        AvailabilityService.isAvailable().then((on) {
          if (!on) return; // Skip when offline
          _checkForRideStatusChanges();
          if (!_isFetchingRides) {
            _fetchRides();
          }
        });
      }
    });

    // Also check immediately when starting for instant response
    _checkForRideStatusChanges();
  }

  Future<void> _checkForRideStatusChanges() async {
    // Skip if already checking to prevent multiple simultaneous calls
    if (_isCheckingRides) {
      print('⚠️ Driver: Skipping ride check - previous call still in progress');
      return;
    }

    _isCheckingRides = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token == null) {
        _isCheckingRides = false;
        return;
      }

      print('🚗 Driver: Loading rides from: ${ApiConstants.driverRidesUrl}');
      final response = await http
          .get(
            Uri.parse(ApiConstants.driverRidesUrl),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 25));

      print('🚗 Driver: Rides response status: ${response.statusCode}');
      print('🚗 Driver: Rides response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        List<Map<String, dynamic>> currentRides = [];

        // Handle different possible response formats
        dynamic ridesData;
        if (data is Map) {
          ridesData = data['rides'];
        } else if (data is List) {
          ridesData = data;
        } else {
          ridesData = [];
        }

        if (ridesData is List) {
          for (int i = 0; i < ridesData.length; i++) {
            try {
              var ride = ridesData[i];
              if (ride is Map) {
                Map<String, dynamic> safeRide = {
                  'id': ride['id']?.toString() ?? '',
                  'customer_name':
                      ride['customer_name']?.toString() ?? 'Unknown',
                  'customer_phone': ride['customer_phone']?.toString() ?? 'N/A',
                  'pickup_location':
                      ride['pickup_location']?.toString() ?? 'N/A',
                  'dropoff_location':
                      ride['dropoff_location']?.toString() ?? 'N/A',
                  'status': ride['status']?.toString() ?? 'pending',
                  'scheduled_at': ride['scheduled_at']?.toString(),
                };
                currentRides.add(safeRide);
              }
            } catch (e) {
              print('Error processing ride $i: $e');
            }
          }
        }

        // Removed naïve cancellation detection based on disappearance.
        // Disappearance can mean the ride was completed (not just cancelled)
        // because backend returns only active rides. Avoid false alerts.

        // Check for status changes
        for (final currentRide in currentRides) {
          final rideId = currentRide['id'].toString();
          final currentStatus = currentRide['status'];
          final previousRide = _previousRides.firstWhere(
            (ride) => ride['id'].toString() == rideId,
            orElse: () => <String, dynamic>{},
          );

          if (previousRide.isNotEmpty) {
            final previousStatus = previousRide['status'];
            if (currentStatus != previousStatus) {
              print(
                '🔄 Ride $rideId status changed from $previousStatus to $currentStatus',
              );

              // Handle specific status changes
              if (currentStatus == 'completed') {
                final customerName = currentRide['customerName'] ?? 'Customer';

                // Show real notification at top of phone
                await _showRideNotification(
                  'Ride Completed',
                  'Ride $rideId with $customerName has been completed!',
                  rideId,
                );

                // Store notification in history
                await _notificationService.addRideCompletedNotification(
                  rideId: rideId,
                  customerName: customerName,
                  fare:
                      0.0, // Default fare, you might want to get actual fare from ride data
                );

                print(
                  '✅ Ride $rideId completed with $customerName - REAL NOTIFICATION SHOWN!',
                );
              }
            }
          }
        }

        // Filter out completed rides - only show active rides
        final activeRides =
            currentRides.where((ride) {
              final status = ride['status']?.toString() ?? '';
              return status != 'completed' && status != 'cancelled';
            }).toList();

        // Update the rides list and previous rides
        setState(() {
          _rides = activeRides;
          _previousRides = currentRides; // Keep all rides for comparison
        });

        print(
          '🚗 Driver: Showing ${activeRides.length} active rides (filtered out completed/cancelled)',
        );
      }
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        print(
          '⚠️ Driver: Ride status check timeout - server may be slow, will retry next cycle',
        );
      } else {
        print('❌ Error checking for ride status changes: $e');
      }
    } finally {
      _isCheckingRides = false; // Always reset the flag
    }
  }

  Future<void> _fetchRides() async {
    if (!await AvailabilityService.isAvailable()) {
      // When offline, keep existing list but stop loading indicator
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
      return;
    }
    if (_isFetchingRides) return;
    _isFetchingRides = true;
    if (mounted) {
      setState(() {
        _loading = !_everLoaded && _rides.isEmpty;
        _error = '';
      });
    }

    // Quick ping to avoid long hangs if server is unreachable
    final reachable = await _pingBackend();
    if (!reachable) {
      if (_everLoaded) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Server unreachable. Will retry.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
          setState(() {
            _loading = false;
            // Keep previous rides visible, avoid blocking error panel
          });
        }
      } else {
        // Try cached rides; if none, show empty state instead of error panel
        await _loadCachedRides();
        if (mounted) {
          setState(() {
            _loading = false;
            _error = '';
          });
        }
      }
      _isFetchingRides = false;
      return;
    }

    int retryCount = 0;
    const maxRetries = 3;

    while (retryCount < maxRetries) {
      try {
        print(
          '🚗 Driver: Loading rides (attempt ${retryCount + 1}/$maxRetries) from: ${ApiConstants.driverRidesUrl}',
        );
        final response = await ApiClient.get(
          ApiConstants.driverRidesUrl,
          timeout: const Duration(seconds: 25),
        );

        print('🚗 Driver: Rides response status: ${response.statusCode}');
        print('🚗 Driver: Rides response body: ${response.body}');

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          print('DEBUG: Raw API response: $data'); // Debug print

          List<Map<String, dynamic>> rides = [];

          // Handle different possible response formats
          dynamic ridesData;
          if (data is Map) {
            ridesData = data['rides'];
          } else if (data is List) {
            ridesData = data;
          } else {
            ridesData = [];
          }

          print(
            'DEBUG: Rides data type: ${ridesData.runtimeType}',
          ); // Debug print
          print('DEBUG: Rides data: $ridesData'); // Debug print

          if (ridesData is List) {
            print('DEBUG: Processing ${ridesData.length} rides'); // Debug print
            for (int i = 0; i < ridesData.length; i++) {
              try {
                var ride = ridesData[i];
                print('DEBUG: Processing ride $i: $ride'); // Debug print

                if (ride is Map) {
                  // Ensure all required fields are present and properly typed
                  Map<String, dynamic> safeRide = {
                    'id': ride['id']?.toString() ?? '',
                    'customer_name':
                        ride['customer_name']?.toString() ?? 'Unknown',
                    'customer_phone':
                        ride['customer_phone']?.toString() ?? 'N/A',
                    'pickup_location':
                        ride['pickup_location']?.toString() ?? 'N/A',
                    'dropoff_location':
                        ride['dropoff_location']?.toString() ?? 'N/A',
                    'status': ride['status']?.toString() ?? 'pending',
                    'scheduled_at': ride['scheduled_at']?.toString(),
                  };
                  rides.add(safeRide);
                  print('DEBUG: Added safe ride: $safeRide'); // Debug print
                } else {
                  print(
                    'DEBUG: Ride $i is not a Map, type: ${ride.runtimeType}',
                  ); // Debug print
                }
              } catch (e) {
                print('DEBUG: Error processing ride $i: $e'); // Debug print
                // Continue with next ride
              }
            }
          } else {
            print(
              'DEBUG: Rides data is not a List, type: ${ridesData.runtimeType}',
            ); // Debug print
          }

          // Filter out completed rides - only show active rides
          final activeRides =
              rides.where((ride) {
                final status = ride['status']?.toString() ?? '';
                return status != 'completed' && status != 'cancelled';
              }).toList();

          if (mounted) {
            setState(() {
              _rides = activeRides;
              _loading = false;
              _everLoaded = true;
            });
          }

          // Cache active rides for instant next open
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(
              'driver_cached_active_rides',
              jsonEncode(activeRides),
            );
          } catch (_) {}

          print(
            '✅ Driver: Loaded ${activeRides.length} active rides (filtered out completed/cancelled)',
          );
          break; // Success, exit the retry loop
        } else {
          throw Exception('Failed to load rides: ${response.statusCode}');
        }
      } catch (e) {
        retryCount++;
        if (e.toString().contains('TimeoutException')) {
          print(
            '⚠️ Driver: Rides loading timeout (attempt $retryCount/$maxRetries)',
          );
        } else {
          print(
            '❌ Driver: Rides loading error (attempt $retryCount/$maxRetries): $e',
          );
        }

        if (retryCount >= maxRetries) {
          print('❌ Driver: Rides loading failed after $maxRetries attempts');
          // On failure after we had a successful load before → show snack only
          if (_everLoaded) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Could not refresh rides. Will retry.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          } else {
            // Show cached rides if any; otherwise show empty state (no error panel)
            await _loadCachedRides();
            if (mounted) {
              setState(() {
                _loading = false;
                _error = '';
              });
            }
          }
          break;
        }

        // Wait before retrying
        await Future.delayed(Duration(seconds: retryCount));
      }
    }
    _isFetchingRides = false;
  }

  // Load last known rides from cache for instant UI
  Future<void> _loadCachedRides() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('driver_cached_active_rides');
      if (cached != null && cached.isNotEmpty) {
        final List<dynamic> data = jsonDecode(cached);
        final cachedRides =
            data
                .whereType<Map<String, dynamic>>()
                .map(
                  (e) => {
                    'id': e['id']?.toString() ?? '',
                    'customer_name':
                        e['customer_name']?.toString() ?? 'Customer',
                    'customer_phone': e['customer_phone']?.toString() ?? 'N/A',
                    'pickup_location':
                        e['pickup_location']?.toString() ?? 'N/A',
                    'dropoff_location':
                        e['dropoff_location']?.toString() ?? 'N/A',
                    'status': e['status']?.toString() ?? 'pending',
                    'scheduled_at': e['scheduled_at']?.toString(),
                  },
                )
                .toList();
        if (mounted) {
          setState(() {
            _rides = cachedRides;
            _previousRides = cachedRides;
            _loading = false;
          });
        }
      }
    } catch (_) {}
  }

  // Fast backend reachability check (more permissive)
  Future<bool> _pingBackend() async {
    try {
      final uri = Uri.parse(ApiConstants.baseUrl);
      final response = await http.get(uri).timeout(const Duration(seconds: 3));
      // Consider any HTTP response as reachable (even 404/405)
      return response.statusCode > 0;
    } on TimeoutException {
      return false;
    } on SocketException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: _buildAppBar(),
      body: _loading ? _buildLoadingState() : _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      leading: IconButton(
        onPressed: () => Navigator.pop(context),
        icon: const Icon(
          Icons.arrow_back_ios,
          color: Color(0xFF2C3E50),
          size: 20,
        ),
      ),
      title: Text(
        AppLocalizations.of(context).t('my_rides_title'),
        style: const TextStyle(
          color: Color(0xFF2C3E50),
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      actions: [
        IconButton(
          onPressed: _fetchRides,
          icon: const Icon(Icons.refresh, color: Color(0xFF3498DB), size: 20),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3498DB)),
          ),
          const SizedBox(height: 16),
          Text(
            AppLocalizations.of(context).t('loading_your_rides'),
            style: const TextStyle(color: Color(0xFF7F8C8D), fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_error.isNotEmpty) {
      return Center(
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2C3E50).withOpacity(0.08),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                  size: 32,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Error Loading Rides',
                style: TextStyle(
                  color: Color(0xFF2C3E50),
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _error,
                style: const TextStyle(color: Color(0xFF7F8C8D), fontSize: 14),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              _buildActionButton(
                title: 'Retry',
                icon: Icons.refresh,
                onTap: _fetchRides,
                isEnabled: true,
                color: const Color(0xFF3498DB),
              ),
            ],
          ),
        ),
      );
    }

    if (_rides.isEmpty) {
      return Center(
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2C3E50).withOpacity(0.08),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF7F8C8D).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.route,
                  color: Color(0xFF7F8C8D),
                  size: 32,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                AppLocalizations.of(context).t('no_active_rides'),
                style: const TextStyle(
                  color: Color(0xFF2C3E50),
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'You don\'t have any active rides at the moment.\nCompleted rides are automatically removed from this list.\nCheck ride requests to get started.',
                style: TextStyle(color: Color(0xFF7F8C8D), fontSize: 14),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              _buildActionButton(
                title: 'View Ride Requests',
                icon: Icons.list,
                onTap: () => Navigator.pushNamed(context, '/ride_requests'),
                isEnabled: true,
                color: const Color(0xFF3498DB),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _rides.length,
      itemBuilder: (context, index) {
        if (index >= _rides.length) {
          return const SizedBox.shrink();
        }

        final ride = _rides[index];

        try {
          final status = (ride['status'] ?? 'pending').toString();
          final isScheduled =
              ride['scheduled_at'] != null &&
              ride['scheduled_at'].toString().isNotEmpty;

          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2C3E50).withOpacity(0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header with status
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _getStatusColor(status).withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _getStatusIcon(status),
                          color: _getStatusColor(status),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Customer: ${ride['customer_name']}',
                              style: const TextStyle(
                                color: Color(0xFF2C3E50),
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Phone: ${ride['customer_phone']}',
                              style: const TextStyle(
                                color: Color(0xFF7F8C8D),
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _getStatusColor(status).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _getStatusColor(status).withOpacity(0.3),
                          ),
                        ),
                        child: Text(
                          status.toUpperCase(),
                          style: TextStyle(
                            color: _getStatusColor(status),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Location details
                  _buildLocationRow(
                    icon: Icons.location_on,
                    label: 'Pickup',
                    location: ride['pickup_location'],
                    color: const Color(0xFF27AE60),
                  ),
                  const SizedBox(height: 8),
                  _buildLocationRow(
                    icon: Icons.location_off,
                    label: 'Dropoff',
                    location: ride['dropoff_location'],
                    color: const Color(0xFFE74C3C),
                  ),
                  if (isScheduled) ...[
                    const SizedBox(height: 8),
                    _buildLocationRow(
                      icon: Icons.schedule,
                      label: 'Scheduled',
                      location: _formatTime(ride['scheduled_at']),
                      color: const Color(0xFFF39C12),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Action buttons
                  _buildActionButtons(ride, status, isScheduled),
                ],
              ),
            ),
          );
        } catch (e) {
          print('DEBUG: Error in _buildBody: $e');
          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFE74C3C).withOpacity(0.3),
              ),
            ),
            child: const Text(
              'Error displaying ride information',
              style: TextStyle(color: Color(0xFFE74C3C)),
            ),
          );
        }
      },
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
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: '$label: ',
                  style: TextStyle(
                    color: const Color(0xFF7F8C8D),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                TextSpan(
                  text: location,
                  style: const TextStyle(
                    color: Color(0xFF2C3E50),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons(
    Map<String, dynamic> ride,
    String status,
    bool isScheduled,
  ) {
    try {
      final rideId = ride['id'];
      if (rideId == null || rideId.toString().isEmpty) {
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFE74C3C).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE74C3C).withOpacity(0.3)),
          ),
          child: const Text(
            'Invalid ride ID',
            style: TextStyle(color: Color(0xFFE74C3C), fontSize: 14),
            textAlign: TextAlign.center,
          ),
        );
      }

      switch (status) {
        case 'pending':
        case 'accepted':
          final canStart = _canStartRide(ride, isScheduled);
          String buttonTitle = 'Start Ride';

          if (isScheduled && !canStart) {
            final scheduledAt = ride['scheduled_at'];
            if (scheduledAt != null && scheduledAt.toString().isNotEmpty) {
              try {
                final formattedTime = _formatTime(scheduledAt.toString());
                buttonTitle = 'Start Ride at $formattedTime';
              } catch (e) {
                buttonTitle = 'Start Ride (Scheduled)';
              }
            }
          }

          return Row(
            children: [
              Expanded(
                flex: 1,
                child: _buildActionButton(
                  title: buttonTitle,
                  icon: Icons.play_arrow,
                  onTap:
                      canStart
                          ? () => _updateRideStatus(rideId, 'in_progress')
                          : null,
                  isEnabled: canStart,
                  color: const Color(0xFF27AE60),
                ),
              ),
              const SizedBox(width: 8), // Reduced spacing
              Expanded(
                flex: 1,
                child: _buildActionButton(
                  title: 'Chat',
                  icon: Icons.chat,
                  onTap: () => _openChat(ride),
                  isEnabled: true,
                  color: const Color(0xFF3498DB),
                ),
              ),
              const SizedBox(width: 8), // Reduced spacing
              Expanded(
                flex: 1,
                child: _buildActionButton(
                  title: 'Cancel',
                  icon: Icons.close,
                  onTap: () => _updateRideStatus(rideId, 'cancelled'),
                  isEnabled: true,
                  color: const Color(0xFFE74C3C),
                ),
              ),
            ],
          );
        case 'in_progress':
          return Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _buildActionButton(
                      title: 'Cash collected',
                      icon: Icons.check_circle,
                      onTap: () => _confirmCashCollected(rideId),
                      isEnabled: true,
                      color: const Color(0xFF27AE60),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildActionButton(
                      title: 'Chat',
                      icon: Icons.chat,
                      onTap: () => _openChat(ride),
                      isEnabled: true,
                      color: const Color(0xFF3498DB),
                    ),
                  ),
                ],
              ),
            ],
          );
        case 'completed':
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF27AE60).withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: const Color(0xFF27AE60).withOpacity(0.3),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle, color: Color(0xFF27AE60), size: 18),
                SizedBox(width: 8),
                Text(
                  'Ride Completed',
                  style: TextStyle(
                    color: Color(0xFF27AE60),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        case 'cancelled':
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFE74C3C).withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: const Color(0xFFE74C3C).withOpacity(0.3),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.cancel, color: Color(0xFFE74C3C), size: 18),
                SizedBox(width: 8),
                Text(
                  'Ride Cancelled',
                  style: TextStyle(
                    color: Color(0xFFE74C3C),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        default:
          return const SizedBox.shrink();
      }
    } catch (e) {
      print('DEBUG: Error in _buildActionButtons: $e');
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFE74C3C).withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE74C3C).withOpacity(0.3)),
        ),
        child: const Text(
          'Error loading actions',
          style: TextStyle(color: Color(0xFFE74C3C), fontSize: 14),
          textAlign: TextAlign.center,
        ),
      );
    }
  }

  Widget _buildActionButton({
    required String title,
    required IconData icon,
    required VoidCallback? onTap,
    required bool isEnabled,
    required Color color,
  }) {
    return Container(
      height: 42, // Reduced from 48
      decoration: BoxDecoration(
        color: isEnabled ? color : const Color(0xFFD0D3D4),
        borderRadius: BorderRadius.circular(10), // Reduced from 12
        boxShadow:
            isEnabled
                ? [
                  BoxShadow(
                    color: color.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
                : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10), // Reduced from 12
          onTap: isEnabled ? onTap : null,
          child: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: isEnabled ? Colors.white : const Color(0xFF7F8C8D),
                  size: 16, // Reduced from 18
                ),
                const SizedBox(width: 4), // Reduced from 6
                Flexible(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: isEnabled ? Colors.white : const Color(0xFF7F8C8D),
                      fontSize: 12, // Reduced from 14
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
      case 'accepted':
        return const Color(0xFFE67E22);
      case 'in_progress':
        return const Color(0xFF3498DB);
      case 'completed':
        return const Color(0xFF27AE60);
      case 'cancelled':
        return const Color(0xFFE74C3C);
      default:
        return const Color(0xFF7F8C8D);
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'pending':
      case 'accepted':
        return Icons.schedule;
      case 'in_progress':
        return Icons.play_arrow;
      case 'completed':
        return Icons.check_circle;
      case 'cancelled':
        return Icons.cancel;
      default:
        return Icons.info;
    }
  }

  bool _canStartRide(Map<String, dynamic> ride, bool isScheduled) {
    if (!isScheduled) return true;

    try {
      final scheduledAt = ride['scheduled_at'];
      if (scheduledAt == null || scheduledAt.toString().isEmpty) return true;

      print('DEBUG: Checking if ride can start - scheduled time: $scheduledAt');

      final scheduledTime = DateTime.parse(scheduledAt.toString()).toLocal();
      final now = DateTime.now();

      print('DEBUG: Scheduled time (local): $scheduledTime');
      print('DEBUG: Current time (local): $now');
      print(
        'DEBUG: Can start ride: ${now.isAfter(scheduledTime) || now.isAtSameMomentAs(scheduledTime)}',
      );

      // Allow starting if current time is after or at the scheduled time
      return now.isAfter(scheduledTime) || now.isAtSameMomentAs(scheduledTime);
    } catch (e) {
      // If there's an error parsing the date, allow starting the ride
      print('Error parsing scheduled time: $e');
      return true;
    }
  }

  String _formatTime(dynamic isoTime) {
    try {
      if (isoTime == null || isoTime.toString().isEmpty) {
        return 'Not scheduled';
      }

      // Parse UTC time and convert to local
      final dateTime = DateTime.parse(isoTime.toString()).toLocal();

      final hour = dateTime.hour;
      final minute = dateTime.minute;
      final period = hour >= 12 ? 'PM' : 'AM';
      final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
      return '${displayHour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
    } catch (e) {
      print('Error formatting time: $e');
      return 'Invalid time';
    }
  }

  Future<void> _confirmCashCollected(dynamic rideId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Confirm cash collection'),
          content: const Text(
            'Have you collected the full cash amount from the customer?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Not yet'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Yes, collected'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await _updateRideStatus(rideId, 'completed');
    }
  }

  Future<void> _updateRideStatus(dynamic rideId, String status) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      // Get current phone time
      final now = DateTime.now();
      final currentTime = now.toIso8601String();

      // Convert rideId to string if it's not already
      final rideIdString = rideId.toString();

      final response = await http
          .post(
            Uri.parse('${ApiConstants.baseUrl}/ride/update-status'),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'ride_id': rideIdString,
              'status': status,
              'current_time': currentTime,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        print(
          '🚗 Driver: update-status 200 OK for ride ' +
              rideIdString +
              ' -> ' +
              status,
        );
        print('🚗 Driver: update-status body: ' + response.body);
        if (mounted) {
          // Store notification based on status
          final ride = _rides.firstWhere((ride) {
            final rideIdFromList = ride['id'];
            if (rideIdFromList is int) {
              return rideIdFromList == int.tryParse(rideIdString);
            } else if (rideIdFromList is String) {
              return rideIdFromList == rideIdString;
            }
            return false;
          }, orElse: () => <String, dynamic>{});

          if (ride.isNotEmpty) {
            final customerName = ride['customer_name'] ?? 'Customer';

            if (status == 'completed') {
              // Store ride completed notification
              await _notificationService.addRideCompletedNotification(
                rideId: rideIdString,
                customerName: customerName,
                fare:
                    0.0, // You might want to get the actual fare from the ride data
              );
            } else if (status == 'cancelled') {
              // Store ride cancelled notification
              await _notificationService.addRideCancelledNotification(
                rideId: rideIdString,
                customerName: customerName,
                reason: 'Cancelled by driver',
                cancelledBy: 'driver',
              );
            }
          }

          // If ride is completed or cancelled, remove it from the list immediately
          if (status == 'completed' || status == 'cancelled') {
            setState(() {
              _rides.removeWhere((ride) {
                final rideIdFromList = ride['id'];
                // Handle both string and int types
                if (rideIdFromList is int) {
                  return rideIdFromList == int.tryParse(rideIdString);
                } else if (rideIdFromList is String) {
                  return rideIdFromList == rideIdString;
                }
                return false;
              });
            });

            // Notify home screen to refresh stats immediately on completion
            if (status == 'completed') {
              StatsEvents.notifyChanged();
            }
          } else {
            // Optimistically update status locally, then refresh in background
            setState(() {
              for (var i = 0; i < _rides.length; i++) {
                final rid = _rides[i]['id'];
                final matches =
                    (rid is int
                        ? rid == int.tryParse(rideIdString)
                        : (rid is String ? rid == rideIdString : false));
                if (matches) {
                  _rides[i] = Map<String, dynamic>.from(_rides[i])
                    ..['status'] = status;
                  break;
                }
              }
            });
            _fetchRides();
          }

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Ride ' + status + ' successfully!'),
              backgroundColor: const Color(0xFF27AE60),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );
        }
      } else if (response.statusCode == 400) {
        final data = jsonDecode(response.body);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? 'Failed to update ride status'),
              backgroundColor: const Color(0xFFE74C3C),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to update ride status: ${response.body}'),
              backgroundColor: const Color(0xFFE74C3C),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        String errorMessage = 'Error updating ride status';
        if (e.toString().contains('TimeoutException')) {
          errorMessage =
              'Request timeout - server may be slow. Please try again.';
        } else if (e.toString().contains('SocketException')) {
          errorMessage = 'Connection error - check your internet connection.';
        } else {
          errorMessage = 'Error: $e';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: const Color(0xFFE74C3C),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  void _openChat(Map<String, dynamic> ride) {
    final rideId = ride['id'].toString();
    final customerName = ride['customer_name'] ?? 'Customer';
    final customerId = ride['customer_id']?.toString() ?? '';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => DriverChatScreen(
              rideId: rideId,
              customerName: customerName,
              customerId: customerId,
            ),
      ),
    );
  }
}
