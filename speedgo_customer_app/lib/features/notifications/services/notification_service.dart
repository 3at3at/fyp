import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/notification_model.dart';

class NotificationService {
  static const String _notificationsKey = 'user_notifications';

  // Add a new notification
  Future<void> addNotification(NotificationItem notification) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notificationsJson = prefs.getStringList(_notificationsKey) ?? [];

      // Check for duplicate notifications (same type, title, and within last 30 seconds)
      final now = DateTime.now();
      final recentTime = now.subtract(const Duration(seconds: 30));

      final isDuplicate = notificationsJson.any((json) {
        try {
          final existingNotification = NotificationItem.fromJson(
            jsonDecode(json),
          );
          return existingNotification.type == notification.type &&
              existingNotification.title == notification.title &&
              existingNotification.timestamp.isAfter(recentTime);
        } catch (e) {
          return false;
        }
      });

      if (isDuplicate) {
        print('🚫 Duplicate notification prevented: ${notification.title}');
        return;
      }

      // Add new notification to the beginning of the list
      notificationsJson.insert(0, jsonEncode(notification.toJson()));

      // Keep only the last 100 notifications to prevent storage issues
      if (notificationsJson.length > 100) {
        notificationsJson.removeRange(100, notificationsJson.length);
      }

      await prefs.setStringList(_notificationsKey, notificationsJson);
      print('✅ Notification added: ${notification.title}');
    } catch (e) {
      print('❌ Error adding notification: $e');
    }
  }

  // Get all notifications
  Future<List<NotificationItem>> getNotifications() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notificationsJson = prefs.getStringList(_notificationsKey) ?? [];

      final notifications =
          notificationsJson
              .map((json) => NotificationItem.fromJson(jsonDecode(json)))
              .toList();

      return notifications;
    } catch (e) {
      print('❌ Error getting notifications: $e');
      return [];
    }
  }

  // Mark notification as read
  Future<void> markAsRead(String notificationId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notificationsJson = prefs.getStringList(_notificationsKey) ?? [];

      final updatedNotifications =
          notificationsJson.map((json) {
            final notification = NotificationItem.fromJson(jsonDecode(json));
            if (notification.id == notificationId) {
              return jsonEncode(notification.copyWith(isRead: true).toJson());
            }
            return json;
          }).toList();

      await prefs.setStringList(_notificationsKey, updatedNotifications);
      print('✅ Notification marked as read: $notificationId');
    } catch (e) {
      print('❌ Error marking notification as read: $e');
    }
  }

  // Mark all notifications as read
  Future<void> markAllAsRead() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notificationsJson = prefs.getStringList(_notificationsKey) ?? [];

      final updatedNotifications =
          notificationsJson.map((json) {
            final notification = NotificationItem.fromJson(jsonDecode(json));
            return jsonEncode(notification.copyWith(isRead: true).toJson());
          }).toList();

      await prefs.setStringList(_notificationsKey, updatedNotifications);
      print('✅ All notifications marked as read');
    } catch (e) {
      print('❌ Error marking all notifications as read: $e');
    }
  }

  // Delete a notification
  Future<void> deleteNotification(String notificationId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notificationsJson = prefs.getStringList(_notificationsKey) ?? [];

      final updatedNotifications =
          notificationsJson.where((json) {
            final notification = NotificationItem.fromJson(jsonDecode(json));
            return notification.id != notificationId;
          }).toList();

      await prefs.setStringList(_notificationsKey, updatedNotifications);
      print('✅ Notification deleted: $notificationId');
    } catch (e) {
      print('❌ Error deleting notification: $e');
    }
  }

  // Clear all notifications
  Future<void> clearAllNotifications() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_notificationsKey);
      print('✅ All notifications cleared');
    } catch (e) {
      print('❌ Error clearing notifications: $e');
    }
  }

  // Get unread count
  Future<int> getUnreadCount() async {
    try {
      final notifications = await getNotifications();
      return notifications.where((notification) => !notification.isRead).length;
    } catch (e) {
      print('❌ Error getting unread count: $e');
      return 0;
    }
  }

  // Add ride accepted notification
  Future<void> addRideAcceptedNotification({
    required String rideId,
    required String driverName,
    required String driverPhone,
    Map<String, dynamic>? motorcycleInfo,
  }) async {
    final notification = NotificationItem(
      id: 'ride_accepted_$rideId',
      type: 'ride_accepted',
      title: 'Ride Accepted! 🎉',
      message:
          'Driver $driverName has accepted your ride request. They will arrive shortly.',
      timestamp: DateTime.now(),
      data: {
        'ride_id': rideId,
        'driver_name': driverName,
        'driver_phone': driverPhone,
        'motorcycle_info': motorcycleInfo,
      },
    );

    await addNotification(notification);
  }

  // Add ride cancelled notification
  Future<void> addRideCancelledNotification({
    required String rideId,
    required String reason,
    String? cancelledBy = 'customer',
  }) async {
    final notification = NotificationItem(
      id: 'ride_cancelled_$rideId',
      type: 'ride_cancelled',
      title: 'Ride Cancelled',
      message:
          cancelledBy == 'driver'
              ? 'Your ride has been cancelled by the driver.'
              : 'You have cancelled your ride request.',
      timestamp: DateTime.now(),
      data: {'ride_id': rideId, 'reason': reason, 'cancelled_by': cancelledBy},
    );

    await addNotification(notification);
  }

  // Add ride rejected notification
  Future<void> addRideRejectedNotification({
    required String rideId,
    required String driverName,
  }) async {
    final notification = NotificationItem(
      id: 'ride_rejected_$rideId',
      type: 'ride_rejected',
      title: 'Ride Request Rejected',
      message:
          'Driver $driverName has rejected your ride request. You can book another ride.',
      timestamp: DateTime.now(),
      data: {'ride_id': rideId, 'driver_name': driverName},
    );

    await addNotification(notification);
  }

  // Add chat notification
  Future<void> addChatNotification({
    required String rideId,
    required String driverName,
    required String message,
  }) async {
    final notification = NotificationItem(
      id: 'chat_${rideId}_${DateTime.now().millisecondsSinceEpoch}',
      type: 'chat',
      title: 'New Message from $driverName',
      message: message.length > 50 ? '${message.substring(0, 50)}...' : message,
      timestamp: DateTime.now(),
      data: {
        'ride_id': rideId,
        'driver_name': driverName,
        'full_message': message,
      },
    );

    await addNotification(notification);
  }

  // Add driver arrived notification
  Future<void> addDriverArrivedNotification({
    required String rideId,
    required String driverName,
  }) async {
    final notification = NotificationItem(
      id: 'driver_arrived_$rideId',
      type: 'driver_arrived',
      title: 'Driver Has Arrived! 🚗',
      message: 'Driver $driverName has arrived at your pickup location.',
      timestamp: DateTime.now(),
      data: {'ride_id': rideId, 'driver_name': driverName},
    );

    await addNotification(notification);
  }

  // Add ride completed notification
  Future<void> addRideCompletedNotification({
    required String rideId,
    required double fare,
    String? driverName,
  }) async {
    final notification = NotificationItem(
      id: 'ride_completed_$rideId',
      type: 'ride_completed',
      title: 'Ride Completed! ✅',
      message:
          driverName != null
              ? 'Your ride with $driverName has been completed. Total fare: \$${fare.toStringAsFixed(2)}'
              : 'Your ride has been completed. Total fare: \$${fare.toStringAsFixed(2)}',
      timestamp: DateTime.now(),
      data: {'ride_id': rideId, 'fare': fare, 'driver_name': driverName},
    );

    await addNotification(notification);
  }
}
