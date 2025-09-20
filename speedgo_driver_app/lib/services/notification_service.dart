import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_constants.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  // Local Notifications
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  // Stream controllers for real-time updates
  final StreamController<Map<String, dynamic>> _notificationController =
      StreamController<Map<String, dynamic>>.broadcast();

  bool _isInitialized = false;

  // Getters
  Stream<Map<String, dynamic>> get notificationStream =>
      _notificationController.stream;
  bool get isInitialized => _isInitialized;

  /// Initialize Local Notifications
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Request notification permissions
      await _requestPermissions();

      // Initialize local notifications
      await _initializeLocalNotifications();

      _isInitialized = true;
      print('🔔 Driver NotificationService initialized successfully');
    } catch (e) {
      print('❌ Error initializing Driver NotificationService: $e');
    }
  }

  /// Request notification permissions
  Future<void> _requestPermissions() async {
    try {
      // Request local notification permissions
      if (Platform.isAndroid) {
        final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
            _localNotifications
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >();

        await androidImplementation?.requestNotificationsPermission();
      }
    } catch (e) {
      print('❌ Error requesting driver permissions: $e');
    }
  }

  /// Initialize local notifications
  Future<void> _initializeLocalNotifications() async {
    try {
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
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );

      print('🔔 Driver local notifications initialized');
    } catch (e) {
      print('❌ Error initializing driver local notifications: $e');
    }
  }

  /// Show local notification
  Future<void> showNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    try {
      const AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
            'speedgo_driver_channel',
            'SpeedGo Driver Notifications',
            channelDescription: 'Notifications for SpeedGo driver updates',
            importance: Importance.high,
            priority: Priority.high,
            showWhen: true,
            enableVibration: true,
            playSound: true,
            icon: '@mipmap/ic_launcher',
            color: Color(0xFF3498DB),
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

      final id = DateTime.now().millisecondsSinceEpoch.remainder(100000);

      await _localNotifications.show(
        id,
        title,
        body,
        platformChannelSpecifics,
        payload: payload,
      );

      print('🔔 Driver local notification shown: $title');

      // Add to stream for real-time updates
      _notificationController.add({
        'type': 'local',
        'title': title,
        'body': body,
        'payload': payload,
      });
    } catch (e) {
      print('❌ Error showing driver local notification: $e');
    }
  }

  /// Handle local notification taps
  void _onNotificationTapped(NotificationResponse response) {
    try {
      _notificationController.add({'type': 'tap', 'payload': response.payload});
      print('🔔 Driver notification tapped: ${response.payload}');
    } catch (e) {
      print('❌ Error handling driver notification tap: $e');
    }
  }

  /// Send notification to specific user via backend
  Future<bool> sendNotificationToUser({
    required String userId,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      final response = await http.post(
        Uri.parse('${ApiConstants.baseUrl}/notifications/send'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'user_id': userId,
          'title': title,
          'body': body,
          'data': data ?? {},
        }),
      );

      if (response.statusCode == 200) {
        print('🔔 Driver notification sent successfully to user $userId');
        return true;
      } else {
        print('❌ Driver failed to send notification: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      print('❌ Error sending driver notification: $e');
      return false;
    }
  }

  /// Send chat notification
  Future<bool> sendChatNotification({
    required String recipientId,
    required String senderName,
    required String message,
    required String rideId,
  }) async {
    return await sendNotificationToUser(
      userId: recipientId,
      title: 'New message from $senderName',
      body: message,
      data: {
        'type': 'chat_message',
        'ride_id': rideId,
        'sender_name': senderName,
        'message': message,
      },
    );
  }

  /// Send new ride request notification
  Future<bool> sendNewRideRequestNotification({
    required String driverId,
    required String customerName,
    required String pickupLocation,
    required String dropoffLocation,
    required String rideId,
  }) async {
    return await sendNotificationToUser(
      userId: driverId,
      title: 'New Ride Request! 🚗',
      body:
          'Customer $customerName needs a ride from $pickupLocation to $dropoffLocation',
      data: {
        'type': 'new_ride_request',
        'ride_id': rideId,
        'customer_name': customerName,
        'pickup_location': pickupLocation,
        'dropoff_location': dropoffLocation,
      },
    );
  }

  /// Send ride status notification
  Future<bool> sendRideStatusNotification({
    required String userId,
    required String status,
    required String rideId,
    String? customerName,
  }) async {
    String title = 'Ride Update';
    String body = '';

    switch (status.toLowerCase()) {
      case 'started':
        title = 'Ride Started! 🚗';
        body = 'Your ride with $customerName has started';
        break;
      case 'completed':
        title = 'Ride Completed! ✅';
        body = 'Your ride has been completed. Earnings updated!';
        break;
      case 'cancelled':
        title = 'Ride Cancelled ❌';
        body = 'Your ride has been cancelled';
        break;
      case 'rejected':
        title = 'Ride Request Rejected ❌';
        body = 'Your ride request has been rejected';
        break;
      default:
        body = 'Your ride status has been updated to $status';
    }

    return await sendNotificationToUser(
      userId: userId,
      title: title,
      body: body,
      data: {
        'type': 'ride_status',
        'ride_id': rideId,
        'status': status,
        'customer_name': customerName,
      },
    );
  }

  /// Show new ride request notification locally
  Future<void> showNewRideRequestNotification(
    String customerName,
    String pickupLocation,
  ) async {
    await showNotification(
      title: 'New Ride Request! 🚗',
      body: 'Customer $customerName needs a ride from $pickupLocation',
      payload: 'new_ride_request',
    );
  }

  /// Show chat notification locally
  Future<void> showChatNotification(String senderName, String message) async {
    await showNotification(
      title: 'New message from $senderName',
      body: message,
      payload: 'chat_message',
    );
  }

  /// Show ride status notification locally
  Future<void> showRideStatusNotification(
    String status,
    String? customerName,
  ) async {
    String title = 'Ride Update';
    String body = '';

    switch (status.toLowerCase()) {
      case 'started':
        title = 'Ride Started! 🚗';
        body = 'Your ride with $customerName has started';
        break;
      case 'completed':
        title = 'Ride Completed! ✅';
        body = 'Your ride has been completed. Earnings updated!';
        break;
      case 'cancelled':
        title = 'Ride Cancelled ❌';
        body = 'Your ride has been cancelled';
        break;
      case 'rejected':
        title = 'Ride Request Rejected ❌';
        body = 'Your ride request has been rejected';
        break;
      default:
        body = 'Your ride status has been updated to $status';
    }

    await showNotification(
      title: title,
      body: body,
      payload: 'ride_status_$status',
    );
  }

  /// Clear all notifications
  Future<void> clearAllNotifications() async {
    try {
      await _localNotifications.cancelAll();
      print('🔔 Driver all notifications cleared');
    } catch (e) {
      print('❌ Error clearing driver notifications: $e');
    }
  }

  /// Dispose resources
  void dispose() {
    _notificationController.close();
  }
}
