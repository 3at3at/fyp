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
      print('🔔 NotificationService initialized successfully');
    } catch (e) {
      print('❌ Error initializing NotificationService: $e');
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
      print('❌ Error requesting permissions: $e');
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

      print('🔔 Local notifications initialized');
    } catch (e) {
      print('❌ Error initializing local notifications: $e');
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
            'speedgo_channel',
            'SpeedGo Notifications',
            channelDescription: 'Notifications for SpeedGo ride updates',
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

      print('🔔 Local notification shown: $title');

      // Add to stream for real-time updates
      _notificationController.add({
        'type': 'local',
        'title': title,
        'body': body,
        'payload': payload,
      });
    } catch (e) {
      print('❌ Error showing local notification: $e');
    }
  }

  /// Handle local notification taps
  void _onNotificationTapped(NotificationResponse response) {
    try {
      _notificationController.add({'type': 'tap', 'payload': response.payload});
      print('🔔 Notification tapped: ${response.payload}');
    } catch (e) {
      print('❌ Error handling notification tap: $e');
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
        print('🔔 Notification sent successfully to user $userId');
        return true;
      } else {
        print('❌ Failed to send notification: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      print('❌ Error sending notification: $e');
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

  /// Send ride acceptance notification
  Future<bool> sendRideAcceptedNotification({
    required String customerId,
    required String driverName,
    required String rideId,
  }) async {
    return await sendNotificationToUser(
      userId: customerId,
      title: 'Ride Accepted! 🚗',
      body: 'Driver $driverName has accepted your ride request',
      data: {
        'type': 'ride_accepted',
        'ride_id': rideId,
        'driver_name': driverName,
      },
    );
  }

  /// Send ride status notification
  Future<bool> sendRideStatusNotification({
    required String userId,
    required String status,
    required String rideId,
    String? driverName,
  }) async {
    String title = 'Ride Update';
    String body = '';

    switch (status.toLowerCase()) {
      case 'started':
        title = 'Ride Started! 🚗';
        body = 'Your ride with $driverName has started';
        break;
      case 'completed':
        title = 'Ride Completed! ✅';
        body = 'Your ride has been completed. Rate your experience!';
        break;
      case 'cancelled':
        title = 'Ride Cancelled ❌';
        body = 'Your ride has been cancelled';
        break;
      case 'rejected':
        title = 'Ride Request Rejected ❌';
        body = 'Your ride request has been rejected by the driver';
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
        'driver_name': driverName,
      },
    );
  }

  /// Show ride acceptance notification locally
  Future<void> showRideAcceptedNotification(String driverName) async {
    await showNotification(
      title: 'Ride Accepted! 🚗',
      body: 'Driver $driverName has accepted your ride request',
      payload: 'ride_accepted',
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
    String? driverName,
  ) async {
    String title = 'Ride Update';
    String body = '';

    switch (status.toLowerCase()) {
      case 'started':
        title = 'Ride Started! 🚗';
        body = 'Your ride with $driverName has started';
        break;
      case 'completed':
        title = 'Ride Completed! ✅';
        body = 'Your ride has been completed. Rate your experience!';
        break;
      case 'cancelled':
        title = 'Ride Cancelled ❌';
        body = 'Your ride has been cancelled';
        break;
      case 'rejected':
        title = 'Ride Request Rejected ❌';
        body = 'Your ride request has been rejected by the driver';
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
      print('🔔 All notifications cleared');
    } catch (e) {
      print('❌ Error clearing notifications: $e');
    }
  }

  /// Dispose resources
  void dispose() {
    _notificationController.close();
  }
}
