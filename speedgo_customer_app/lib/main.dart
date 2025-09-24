import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';
import 'package:speedgo_customer_app/auth/bloc/auth_bloc.dart';
import 'package:speedgo_customer_app/auth/bloc/auth_state.dart';
import 'package:speedgo_customer_app/auth/repository/auth_repository.dart';
import 'package:speedgo_customer_app/auth/screens/login_screen.dart';
import 'package:speedgo_customer_app/auth/screens/registration_screen.dart';
import 'package:speedgo_customer_app/features/profile/screens/profile_screen.dart';
import 'package:speedgo_customer_app/features/profile/screens/ride_history_screen.dart';
import 'package:speedgo_customer_app/features/profile/screens/settings_screen.dart';
import 'package:speedgo_customer_app/features/profile/screens/edit_profile_screen.dart';
import 'package:speedgo_customer_app/features/profile/screens/change_password_screen.dart';
import 'package:speedgo_customer_app/auth/screens/forgot_password_screen.dart';
import 'package:speedgo_customer_app/auth/screens/reset_password_screen.dart';
import 'package:speedgo_customer_app/auth/screens/set_new_password_screen.dart';
import 'package:speedgo_customer_app/features/support/screens/help_center_screen.dart';
import 'package:speedgo_customer_app/features/support/screens/contact_support_screen.dart';
import 'package:speedgo_customer_app/features/profile/screens/privacy_security_screen.dart';
import 'package:speedgo_customer_app/features/profile/screens/emergency_contacts_screen.dart';
import 'package:speedgo_customer_app/features/tracking/screens/tracking_test_screen.dart';
import 'package:speedgo_customer_app/features/tracking/screens/active_rides_screen.dart';
import 'package:speedgo_customer_app/features/main/screens/main_screen.dart';
import 'package:speedgo_customer_app/services/theme_service.dart';
import 'package:speedgo_customer_app/services/notification_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:speedgo_customer_app/features/landing/landing_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase & request permission, log token
  try {
    await Firebase.initializeApp();
    final settings = await FirebaseMessaging.instance.requestPermission();
    print(
      '🔔 CUSTOMER: FCM permission status: ${settings.authorizationStatus}',
    );
    final token = await FirebaseMessaging.instance.getToken();
    print('🔔 CUSTOMER: FCM token: $token');
  } catch (e) {
    print('❌ CUSTOMER: Firebase init/messaging failed: $e');
  }

  // Initialize local notifications with timeout
  try {
    await NotificationService().initialize().timeout(
      const Duration(seconds: 3),
    );
  } catch (e) {
    print('Warning: Notification service initialization failed: $e');
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        BlocProvider(
          create: (context) => AuthBloc(authRepository: AuthRepository()),
        ),
        ChangeNotifierProvider(create: (context) => ThemeService()),
      ],
      child: Consumer<ThemeService>(
        builder: (context, themeService, child) {
          return MaterialApp(
            title: 'SpeedGo Customer',
            theme: themeService.currentTheme,
            initialRoute: '/landing',
            routes: {
              '/landing': (context) => const LandingScreen(),
              '/': (context) => const AuthWrapper(),
              '/login': (context) => const LoginScreen(),
              '/register': (context) => const RegistrationScreen(),
              '/home': (context) => const MainScreen(),
              '/profile': (context) => const ProfileScreen(),
              '/ride-history': (context) => const RideHistoryScreen(),
              '/settings': (context) => const SettingsScreen(),
              '/edit-profile': (context) => const EditProfileScreen(),
              '/change-password': (context) => const ChangePasswordScreen(),
              '/forgot-password': (context) => const ForgotPasswordScreen(),
              '/reset-password': (context) => const ResetPasswordScreen(),
              '/set-new-password': (context) {
                final args = ModalRoute.of(context)!.settings.arguments as Map?;
                final email = args?['email'] as String? ?? '';
                final code = args?['code'] as String? ?? '';
                return SetNewPasswordScreen(email: email, code: code);
              },
              '/help-center': (context) => const HelpCenterScreen(),
              '/contact-support': (context) => const ContactSupportScreen(),
              '/privacy-security': (context) => const PrivacySecurityScreen(),
              '/emergency-contacts':
                  (context) => const EmergencyContactsScreen(),
              '/tracking-test': (context) => const TrackingTestScreen(),
              '/active-rides': (context) => const ActiveRidesScreen(),
            },
          );
        },
      ),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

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
        if (loggedIn) {
          return const MainScreen();
        }
        return BlocListener<AuthBloc, AuthState>(
          listener: (context, state) {
            if (state is AuthSuccess) {
              Navigator.of(context).pushReplacementNamed('/home');
            }
          },
          child: const LoginScreen(),
        );
      },
    );
  }
}

Future<bool> _hasToken() async {
  final prefs = await SharedPreferences.getInstance();
  final token = prefs.getString('auth_token');
  return token != null && token.isNotEmpty;
}
