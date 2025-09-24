import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'auth/repository/auth_repository.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'config/api_constants.dart';
import 'features/home/screens/available_rides_screen.dart';
import 'features/home/screens/driver_location_updater.dart';
import 'features/home/screens/manual_location_screen.dart';
import 'features/home/screens/my_rides_screen.dart';
import 'services/notification_service.dart';
import 'features/notifications/screens/notifications_screen.dart';
import 'features/notifications/services/notification_service.dart'
    as notification_service;
import 'services/stats_events.dart';
import 'features/landing/landing_screen.dart';
import 'l10n/app_localizations.dart';
import 'services/app_locale.dart';
import 'features/profile/driver_profile_screen.dart';
import 'features/settings/driver_settings_screen.dart';
import 'services/availability_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase and get FCM token
  try {
    await Firebase.initializeApp();
    final settings = await FirebaseMessaging.instance.requestPermission();
    print('🔔 FCM permission status: ${settings.authorizationStatus}');

    final token = await FirebaseMessaging.instance.getToken();
    print('🔔 Driver FCM token: $token');
  } catch (e) {
    print('❌ Firebase init/messaging failed: $e');
  }

  // Initialize local notifications (for in-app alerts)
  NotificationService().initialize().catchError((error) {
    print('❌ Notification service initialization failed: $error');
  });

  await AppLocale.load();
  runApp(const SpeedGoDriverApp());
}

class SpeedGoDriverApp extends StatelessWidget {
  const SpeedGoDriverApp({super.key});

  @override
  Widget build(BuildContext context) {
    // React to runtime locale changes
    return ValueListenableBuilder<String>(
      valueListenable: AppLocale.localeCode,
      builder: (context, localeCode, _) {
        return MaterialApp(
          title: 'SpeedGo Driver',
          theme: ThemeData(primarySwatch: Colors.blue),
          locale: Locale(localeCode),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: AppLocalizations.globalDelegates,
          initialRoute: '/landing',
          routes: {
            '/landing': (context) => const LandingScreen(),
            '/': (context) => const AuthGateDriver(),
            '/login': (context) => const LoginScreen(),
            '/home': (context) => const HomeScreen(),
            '/ride_requests': (context) => const RideRequestsScreen(),
            '/manual_location': (context) => const ManualLocationScreen(),
            '/my_rides': (context) => const MyRidesScreen(),
            '/notifications': (context) => const NotificationsScreen(),
            '/driver_profile': (context) => const DriverProfileScreen(),
            '/driver_settings': (context) => const DriverSettingsScreen(),
          },
        );
      },
    );
  }
}

class AuthGateDriver extends StatelessWidget {
  const AuthGateDriver({super.key});

  Future<bool> _hasToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    return token != null && token.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _hasToken(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final loggedIn = snapshot.data == true;
        return loggedIn ? const HomeScreen() : const LoginScreen();
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _loading = false;
  String? _error;

  late AnimationController _welcomeController;
  late AnimationController _logoController;
  late AnimationController _formController;

  late Animation<double> _welcomeOpacity;
  late Animation<Offset> _welcomeSlide;
  late Animation<double> _logoScale;
  late Animation<double> _formOpacity;
  late Animation<Offset> _formSlide;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _startAnimations();
  }

  void _initializeAnimations() {
    // Welcome message animations
    _welcomeController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _welcomeOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _welcomeController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
      ),
    );

    _welcomeSlide = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _welcomeController,
        curve: const Interval(0.2, 0.8, curve: Curves.easeOutCubic),
      ),
    );

    // Logo animations
    _logoController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _logoScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.elasticOut),
    );

    // Form animations
    _formController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _formOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _formController,
        curve: const Interval(0.0, 0.8, curve: Curves.easeInOut),
      ),
    );

    _formSlide = Tween<Offset>(
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _formController,
        curve: const Interval(0.2, 1.0, curve: Curves.easeOutCubic),
      ),
    );
  }

  void _startAnimations() {
    // Start welcome animation
    _welcomeController.forward();

    // Start logo animation after a short delay
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        _logoController.forward();
      }
    });

    // Start form animation after welcome animation
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        _formController.forward();
      }
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    _welcomeController.dispose();
    _logoController.dispose();
    _formController.dispose();
    super.dispose();
  }

  void _login() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final repo = AuthRepository();
    try {
      await repo.login(_phoneController.text, _passwordController.text);
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/home');
      }
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Localizations instance
                // Ensure localization is initialized in tree
                Builder(builder: (context) => const SizedBox.shrink()),
                // Animated Welcome Message
                SlideTransition(
                  position: _welcomeSlide,
                  child: FadeTransition(
                    opacity: _welcomeOpacity,
                    child: Column(
                      children: [
                        Text(
                          AppLocalizations.of(context).t('welcome_to_speedgo'),
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2C3E50),
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppLocalizations.of(context).t('ready_to_drive'),
                          style: const TextStyle(
                            fontSize: 16,
                            color: Color(0xFF7F8C8D),
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 40),

                // Animated Motorcycle Logo
                ScaleTransition(
                  scale: _logoScale,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: const Color(0xFF3498DB).withOpacity(0.1),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF3498DB).withOpacity(0.3),
                        width: 2,
                      ),
                    ),
                    child: const Icon(
                      Icons.motorcycle,
                      size: 50,
                      color: Color(0xFF3498DB),
                    ),
                  ),
                ),
                const SizedBox(height: 32),

                // SpeedGo Driver Text
                Text(
                  AppLocalizations.of(context).t('speedgo_driver'),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2C3E50),
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 40),

                // Animated Form Elements
                SlideTransition(
                  position: _formSlide,
                  child: FadeTransition(
                    opacity: _formOpacity,
                    child: Column(
                      children: [
                        // Phone Field
                        _buildTextField(
                          controller: _phoneController,
                          hintText: 'Phone Number',
                          icon: Icons.phone_android,
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: 20),

                        // Password Field
                        _buildPasswordField(),
                        const SizedBox(height: 8),

                        // Error Message
                        if (_error != null)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 20),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE74C3C).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFE74C3C).withOpacity(0.3),
                              ),
                            ),
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                color: Color(0xFFE74C3C),
                                fontSize: 14,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),

                        const SizedBox(height: 32),

                        // Login Button
                        _buildLoginButton(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType? keyboardType,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE0E0E0), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C3E50).withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        style: const TextStyle(
          color: Color(0xFF2C3E50),
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(color: const Color(0xFF7F8C8D), fontSize: 16),
          prefixIcon: Icon(icon, color: const Color(0xFF3498DB), size: 22),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 16,
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE0E0E0), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C3E50).withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _passwordController,
        obscureText: _obscurePassword,
        style: const TextStyle(
          color: Color(0xFF2C3E50),
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: AppLocalizations.of(context).t('password'),
          hintStyle: TextStyle(color: const Color(0xFF7F8C8D), fontSize: 16),
          prefixIcon: const Icon(
            Icons.lock_outline,
            color: Color(0xFF3498DB),
            size: 22,
          ),
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword ? Icons.visibility_off : Icons.visibility,
              color: const Color(0xFF7F8C8D),
              size: 22,
            ),
            onPressed: () {
              setState(() {
                _obscurePassword = !_obscurePassword;
              });
            },
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 16,
          ),
        ),
      ),
    );
  }

  Widget _buildLoginButton() {
    return Container(
      width: double.infinity,
      height: 52,
      decoration: BoxDecoration(
        color: const Color(0xFF3498DB),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3498DB).withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _loading ? null : _login,
          child: Center(
            child:
                _loading
                    ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        strokeWidth: 2,
                      ),
                    )
                    : Text(
                      AppLocalizations.of(context).t('sign_in'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _rideRequestTimer;
  List<Map<String, dynamic>> _previousRideRequests = [];
  final notification_service.NotificationService _notificationService =
      notification_service.NotificationService();
  int _unreadCount = 0;
  int _todayRides = 0;
  double _todayEarnings = 0.0;

  @override
  void initState() {
    super.initState();
    _startRideRequestPolling();
    _loadUnreadCount();
    _loadDriverStats();
    // Refresh stats immediately when other screens report changes
    StatsEvents.onChanged.listen((_) {
      if (mounted) _loadDriverStats();
    });

    // OPTIMIZATION: Reduced unread count refresh frequency
    Timer.periodic(const Duration(seconds: 30), (timer) {
      if (mounted) {
        _loadUnreadCount();
        _loadDriverStats();
      }
    });
  }

  Future<void> _loadUnreadCount() async {
    final count = await _notificationService.getUnreadCount();
    setState(() {
      _unreadCount = count;
    });
  }

  Future<void> _loadDriverStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null) return;

      final response = await http
          .get(
            Uri.parse(ApiConstants.driverStatsUrl),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        int parsedTodayRides = 0;
        double parsedTodayEarnings = 0.0;
        // Prefer server provided values if present and valid
        if (data['today_rides'] != null) {
          parsedTodayRides =
              (data['today_rides'] is int)
                  ? data['today_rides'] as int
                  : int.tryParse(data['today_rides'].toString()) ?? 0;
        }
        if (data['today_earnings'] != null) {
          final val = data['today_earnings'];
          parsedTodayEarnings =
              (val is num)
                  ? val.toDouble()
                  : double.tryParse(val.toString()) ?? 0.0;
        }

        // If backend totals are off due to timezone, recompute from ride history today
        try {
          final historyResponse = await http
              .get(
                Uri.parse('${ApiConstants.driverRideHistoryUrl}?limit=50'),
                headers: {
                  'Authorization': 'Bearer $token',
                  'Accept': 'application/json',
                },
              )
              .timeout(const Duration(seconds: 10));
          if (historyResponse.statusCode == 200) {
            final history = jsonDecode(historyResponse.body);
            final List rides =
                (history['rides'] ?? history['data'] ?? []) as List? ?? [];
            // Use LOCAL day to match what you expect in UI and profile
            final nowLocal = DateTime.now();
            int todayCount = 0;
            double todayEarnings = 0.0;
            final List<String> todaysRideIds = [];
            final Set<String> countedIds = <String>{};
            for (final r in rides) {
              if (r is Map) {
                final status = (r['status'] ?? '').toString().toLowerCase();
                if (status != 'completed') continue;
                final createdRaw = r['created_at']?.toString();
                if (createdRaw == null || createdRaw.isEmpty) continue;
                DateTime? created;
                try {
                  created = DateTime.parse(createdRaw);
                } catch (_) {}
                if (created == null) continue;
                final local = created.toLocal();
                if (local.year == nowLocal.year &&
                    local.month == nowLocal.month &&
                    local.day == nowLocal.day) {
                  final idStr = (r['id'] ?? '').toString();
                  if (!countedIds.contains(idStr)) {
                    todayCount++;
                    countedIds.add(idStr);
                  }
                  final add = _extractFare(r);
                  if (add > 0)
                    todayEarnings += add;
                  else {
                    final id = r['id']?.toString();
                    if (id != null && id.isNotEmpty) todaysRideIds.add(id);
                  }
                }
              }
            }
            // Use recomputed values when they differ
            parsedTodayRides = todayCount;
            parsedTodayEarnings = todayEarnings;

            // If earnings still zero or incomplete, fetch details per ride id to sum fares
            if (todaysRideIds.isNotEmpty) {
              for (final rideId in todaysRideIds) {
                try {
                  final detailsResp = await http
                      .get(
                        Uri.parse(ApiConstants.getRideUrl(rideId)),
                        headers: {
                          'Authorization': 'Bearer $token',
                          'Accept': 'application/json',
                        },
                      )
                      .timeout(const Duration(seconds: 5));
                  if (detailsResp.statusCode == 200) {
                    final det = jsonDecode(detailsResp.body);
                    dynamic source = det;
                    if (source is Map && source['data'] != null)
                      source = source['data'];
                    if (source is Map && source['ride'] != null)
                      source = source['ride'];
                    double add = _extractFare(source);
                    parsedTodayEarnings += add;
                  }
                } catch (_) {}
              }
            }
          }
        } catch (_) {}

        if (mounted) {
          setState(() {
            _todayRides = parsedTodayRides;
            _todayEarnings = parsedTodayEarnings;
          });
        }
      }
    } catch (_) {}
  }

  double _extractFare(dynamic source) {
    if (source is Map) {
      final List<dynamic> candidates = [
        source['fare'],
        source['ai_fare'],
        source['base_fare'],
        source['final_fare'],
        source['fare_amount'],
        source['amount'],
        source['paid_amount'],
        source['cash_collected'],
        source['collected_amount'],
        source['total_fare'],
        source['driver_earnings'],
        source['earnings'],
        source['driver_share'],
        source['price'],
        source['total'],
        source['payment_amount'],
      ];
      for (final c in candidates) {
        final parsed = _parseAmount(c);
        if (parsed != null && parsed > 0) return parsed;
      }
      // Common nested containers
      final nestedMaps =
          [
            source['payment'],
            source['summary'],
            source['billing'],
            source['totals'],
          ].whereType<Map>();
      for (final m in nestedMaps) {
        final v = _extractFare(m);
        if (v > 0) return v;
      }
    }
    return 0.0;
  }

  double? _parseAmount(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    final s = value.toString().trim();
    if (s.isEmpty) return null;
    // Remove currency symbols/letters, keep digits, dot, comma, minus
    final cleaned = s.replaceAll(RegExp(r'[^0-9,.-]'), '');
    if (cleaned.isEmpty) return null;
    // Normalize comma/dot locales
    String normalized = cleaned;
    final commaCount = ",".allMatches(cleaned).length;
    final dotCount = ".".allMatches(cleaned).length;
    if (commaCount == 1 && dotCount == 0) {
      normalized = cleaned.replaceAll(',', '.');
    } else if (commaCount > 0 && dotCount > 0) {
      normalized = cleaned.replaceAll(',', '');
    }
    return double.tryParse(normalized);
  }

  @override
  void dispose() {
    _rideRequestTimer?.cancel();
    super.dispose();
  }

  void _startRideRequestPolling() {
    // OPTIMIZATION: Reduced polling frequency for better performance
    _rideRequestTimer = Timer.periodic(const Duration(seconds: 20), (timer) {
      AvailabilityService.isAvailable().then((on) {
        if (!on) return;
        _checkForNewRideRequests();
      });
    });
  }

  Future<void> _checkForNewRideRequests() async {
    try {
      if (_nextRideRequestAllowedAt != null &&
          DateTime.now().isBefore(_nextRideRequestAllowedAt!)) {
        return;
      }
      // Quick ping reachability
      final reachable = await _pingBackend();
      if (!reachable) return;
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token == null) return;

      final response = await http
          .get(
            Uri.parse(ApiConstants.driverRideRequestsUrl),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final currentRideRequests = List<Map<String, dynamic>>.from(
          data['ride_requests'] ?? [],
        );

        // Check for cancelled ride requests (requests that were in previous list but not in current)
        for (final previousRequest in _previousRideRequests) {
          final rideId = previousRequest['id'].toString();
          final isStillActive = currentRideRequests.any(
            (request) => request['id'].toString() == rideId,
          );

          if (!isStillActive) {
            // Ride request was cancelled - show notification
            final customerName = previousRequest['customer_name'] ?? 'Customer';
            await _notificationService.addRideCancelledNotification(
              rideId: rideId,
              customerName: customerName,
              reason: 'Cancelled by customer',
              cancelledBy: 'customer',
            );

            print(
              '🚫 Ride request $rideId was cancelled by customer $customerName',
            );
          }
        }

        // Check for new ride requests
        for (final rideRequest in currentRideRequests) {
          final rideId = rideRequest['id'].toString();
          final isNew =
              !_previousRideRequests.any(
                (prev) => prev['id'].toString() == rideId,
              );

          if (isNew) {
            // Show notification for new ride request
            final customerName = rideRequest['customer_name'] ?? 'Customer';
            final pickupLocation =
                rideRequest['pickup_location'] ?? 'Unknown location';
            final destination =
                rideRequest['destination'] ?? 'Unknown destination';
            final fare = rideRequest['fare']?.toDouble();

            // Store notification in history
            await _notificationService.addNewRideRequestNotification(
              rideId: rideId,
              customerName: customerName,
              pickupLocation: pickupLocation,
              destination: destination,
              fare: fare,
            );

            // Show local notification
            await NotificationService().showNewRideRequestNotification(
              customerName,
              pickupLocation,
            );

            // Refresh unread count
            _loadUnreadCount();

            print('🔔 New ride request notification shown for ride $rideId');
          }
        }

        // Update previous ride requests
        _previousRideRequests = currentRideRequests;
      }
    } catch (e) {
      print('❌ Error checking for new ride requests: $e');
      if (e.toString().contains('TimeoutException')) {
        _nextRideRequestAllowedAt = DateTime.now().add(
          const Duration(seconds: 20),
        );
      }
    }
  }

  DateTime? _nextRideRequestAllowedAt;

  Future<bool> _pingBackend() async {
    try {
      final resp = await http
          .get(Uri.parse(ApiConstants.baseUrl))
          .timeout(const Duration(seconds: 3));
      return resp.statusCode > 0;
    } catch (_) {
      return false;
    }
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
      title: Text(
        AppLocalizations.of(context).t('speedgo_driver'),
        style: const TextStyle(
          color: Color(0xFF2C3E50),
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      actions: [
        IconButton(
          onPressed: () => Navigator.pushNamed(context, '/driver_profile'),
          icon: const Icon(Icons.person, color: Color(0xFF3498DB), size: 20),
        ),
        // Notification history button with badge
        Stack(
          children: [
            IconButton(
              icon: const Icon(
                Icons.notifications,
                color: Color(0xFF3498DB),
                size: 20,
              ),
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
        IconButton(
          onPressed: _showLogoutDialog,
          icon: const Icon(Icons.logout, color: Color(0xFFE74C3C), size: 20),
        ),
        const SizedBox(width: 8),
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

  void _logout() async {
    try {
      print('Starting logout process...');
      final repo = AuthRepository();
      await repo.logout();
      print('Logout completed successfully');
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/login');
      }
    } catch (e) {
      print('Logout error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error logging out: $e'),
            backgroundColor: const Color(0xFFE74C3C),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    }
  }

  Widget _buildBody() {
    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Welcome Section
              _buildWelcomeSection(),
              const SizedBox(height: 24),

              // Stats Section
              _buildStatsSection(),
              const SizedBox(height: 24),

              // Action Buttons
              _buildActionButtons(),
            ],
          ),
        ),
        // Add automatic location tracking
        const DriverLocationUpdater(),
      ],
    );
  }

  Widget _buildWelcomeSection() {
    return Container(
      padding: const EdgeInsets.all(20),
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
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF3498DB).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.motorcycle,
              color: Color(0xFF3498DB),
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).t('welcome_back'),
                  style: const TextStyle(
                    color: Color(0xFF2C3E50),
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.of(context).t('ready_pickup'),
                  style: const TextStyle(
                    color: Color(0xFF7F8C8D),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsSection() {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            icon: Icons.trending_up,
            title: AppLocalizations.of(context).t('todays_rides'),
            value: AppLocalizations.of(context).formatNumber(_todayRides),
            color: const Color(0xFFE67E22),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            icon: Icons.attach_money,
            title: AppLocalizations.of(context).t('earnings'),
            value: AppLocalizations.of(context).formatNumber(_todayEarnings),
            color: const Color(0xFF27AE60),
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String title,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C3E50).withOpacity(0.08),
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
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            title,
            style: const TextStyle(color: Color(0xFF7F8C8D), fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalizations.of(context).t('quick_actions'),
          style: const TextStyle(
            color: Color(0xFF2C3E50),
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 16),

        // Ride Requests Button
        _buildActionButton(
          title: AppLocalizations.of(context).t('ride_requests'),
          subtitle: AppLocalizations.of(context).t('view_available_rides'),
          icon: Icons.motorcycle,
          color: const Color(0xFF3498DB),
          onTap: () => Navigator.pushNamed(context, '/ride_requests'),
        ),
        const SizedBox(height: 12),

        // My Rides Button
        _buildActionButton(
          title: AppLocalizations.of(context).t('my_rides'),
          subtitle: AppLocalizations.of(context).t('track_current_rides'),
          icon: Icons.route,
          color: const Color(0xFF27AE60),
          onTap: () => Navigator.pushNamed(context, '/my_rides'),
        ),
        const SizedBox(height: 12),

        // Manual Location Button - DISABLED FOR GPS ONLY
        _buildActionButton(
          title: AppLocalizations.of(context).t('gps_only'),
          subtitle: AppLocalizations.of(context).t('gps_active'),
          icon: Icons.gps_fixed,
          color: const Color(0xFF27AE60),
          onTap:
              () => ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(AppLocalizations.of(context).t('gps_active')),
                  backgroundColor: Colors.green,
                ),
              ),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C3E50).withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Color(0xFF2C3E50),
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Color(0xFF7F8C8D),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_ios, color: color, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
