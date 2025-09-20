import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class SimpleNotificationService {
  static final SimpleNotificationService _instance =
      SimpleNotificationService._internal();
  factory SimpleNotificationService() => _instance;
  SimpleNotificationService._internal();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final StreamController<Map<String, dynamic>> _notificationController =
      StreamController<Map<String, dynamic>>.broadcast();

  bool _isInitialized = false;

  // Track recent notifications to prevent duplicates
  final Map<String, DateTime> _recentNotifications = {};

  Stream<Map<String, dynamic>> get notificationStream =>
      _notificationController.stream;
  bool get isInitialized => _isInitialized;

  /// Initialize local notifications
  Future<void> initialize() async {
    if (_isInitialized) return;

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

      _isInitialized = true;
      print('🔔 SimpleNotificationService initialized successfully');
    } catch (e) {
      print('❌ Error initializing SimpleNotificationService: $e');
    }
  }

  /// Show local notification
  Future<void> showNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    try {
      // Check for duplicate notifications (same title and body within last 30 seconds)
      final notificationKey = '$title|$body';
      final now = DateTime.now();
      final recentTime = now.subtract(const Duration(seconds: 30));

      if (_recentNotifications.containsKey(notificationKey) &&
          _recentNotifications[notificationKey]!.isAfter(recentTime)) {
        print('🚫 Duplicate local notification prevented: $title');
        return;
      }

      // Store this notification
      _recentNotifications[notificationKey] = now;

      // Clean up old entries (older than 1 minute)
      _recentNotifications.removeWhere(
        (key, time) => time.isBefore(now.subtract(const Duration(minutes: 1))),
      );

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

  /// Handle notification taps
  void _onNotificationTapped(NotificationResponse response) {
    try {
      _notificationController.add({'type': 'tap', 'payload': response.payload});
      print('🔔 Notification tapped: ${response.payload}');
    } catch (e) {
      print('❌ Error handling notification tap: $e');
    }
  }

  /// Show ride acceptance notification
  Future<void> showRideAcceptedNotification(String driverName) async {
    await showNotification(
      title: 'Ride Accepted! 🚗',
      body: 'Driver $driverName has accepted your ride request',
      payload: 'ride_accepted',
    );
  }

  /// Show chat notification
  Future<void> showChatNotification(String senderName, String message) async {
    await showNotification(
      title: 'New message from $senderName',
      body: message,
      payload: 'chat_message',
    );
  }

  /// Show ride status notification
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
