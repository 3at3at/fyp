import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/notification_model.dart';

class NotificationService {
  static const String _notificationsKey = 'driver_notifications';

  // Add a new notification
  Future<void> addNotification(NotificationItem notification) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notificationsJson = prefs.getStringList(_notificationsKey) ?? [];

      // Add new notification to the beginning of the list
      notificationsJson.insert(0, jsonEncode(notification.toJson()));

      // Keep only the last 100 notifications to prevent storage issues
      if (notificationsJson.length > 100) {
        notificationsJson.removeRange(100, notificationsJson.length);
      }

      await prefs.setStringList(_notificationsKey, notificationsJson);
      print('✅ Driver notification added: ${notification.title}');
    } catch (e) {
      print('❌ Error adding driver notification: $e');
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
      print('❌ Error getting driver notifications: $e');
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
      print('✅ Driver notification marked as read: $notificationId');
    } catch (e) {
      print('❌ Error marking driver notification as read: $e');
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
      print('✅ All driver notifications marked as read');
    } catch (e) {
      print('❌ Error marking all driver notifications as read: $e');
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
      print('✅ Driver notification deleted: $notificationId');
    } catch (e) {
      print('❌ Error deleting driver notification: $e');
    }
  }

  // Clear all notifications
  Future<void> clearAllNotifications() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_notificationsKey);
      print('✅ All driver notifications cleared');
    } catch (e) {
      print('❌ Error clearing driver notifications: $e');
    }
  }

  // Get unread count
  Future<int> getUnreadCount() async {
    try {
      final notifications = await getNotifications();
      return notifications.where((notification) => !notification.isRead).length;
    } catch (e) {
      print('❌ Error getting driver unread count: $e');
      return 0;
    }
  }

  // Add new ride request notification
  Future<void> addNewRideRequestNotification({
    required String rideId,
    required String customerName,
    required String pickupLocation,
    required String destination,
    double? fare,
  }) async {
    final notification = NotificationItem(
      id: 'new_ride_request_$rideId',
      type: 'new_ride_request',
      title: 'New Ride Request! 🚗',
      message: 'Customer $customerName needs a ride from $pickupLocation',
      timestamp: DateTime.now(),
      data: {
        'ride_id': rideId,
        'customer_name': customerName,
        'pickup_location': pickupLocation,
        'destination': destination,
        'fare': fare,
      },
    );

    await addNotification(notification);
  }

  // Add ride cancelled notification
  Future<void> addRideCancelledNotification({
    required String rideId,
    required String customerName,
    required String reason,
    String? cancelledBy = 'customer',
  }) async {
    final notification = NotificationItem(
      id: 'ride_cancelled_$rideId',
      type: 'ride_cancelled',
      title: 'Ride Cancelled',
      message: cancelledBy == 'customer'
          ? 'Customer $customerName cancelled the ride'
          : 'You cancelled the ride for $customerName',
      timestamp: DateTime.now(),
      data: {
        'ride_id': rideId,
        'customer_name': customerName,
        'reason': reason,
        'cancelled_by': cancelledBy,
      },
    );

    await addNotification(notification);
  }

  // Add ride completed notification
  Future<void> addRideCompletedNotification({
    required String rideId,
    required String customerName,
    required double fare,
  }) async {
    final notification = NotificationItem(
      id: 'ride_completed_$rideId',
      type: 'ride_completed',
      title: 'Ride Completed! ✅',
      message: 'Ride with $customerName completed. Fare: \$${fare.toStringAsFixed(2)}',
      timestamp: DateTime.now(),
      data: {
        'ride_id': rideId,
        'customer_name': customerName,
        'fare': fare,
      },
    );

    await addNotification(notification);
  }

  // Add chat notification
  Future<void> addChatNotification({
    required String rideId,
    required String customerName,
    required String message,
  }) async {
    final notification = NotificationItem(
      id: 'chat_${rideId}_${DateTime.now().millisecondsSinceEpoch}',
      type: 'chat',
      title: 'New Message from $customerName',
      message: message.length > 50 ? '${message.substring(0, 50)}...' : message,
      timestamp: DateTime.now(),
      data: {
        'ride_id': rideId,
        'customer_name': customerName,
        'full_message': message,
      },
    );

    await addNotification(notification);
  }

  // Add payment received notification
  Future<void> addPaymentReceivedNotification({
    required String rideId,
    required String customerName,
    required double amount,
  }) async {
    final notification = NotificationItem(
      id: 'payment_received_$rideId',
      type: 'payment_received',
      title: 'Payment Received! 💰',
      message: 'Received \$${amount.toStringAsFixed(2)} from $customerName',
      timestamp: DateTime.now(),
      data: {
        'ride_id': rideId,
        'customer_name': customerName,
        'amount': amount,
      },
    );

    await addNotification(notification);
  }

  // Add customer arrived notification
  Future<void> addCustomerArrivedNotification({
    required String rideId,
    required String customerName,
  }) async {
    final notification = NotificationItem(
      id: 'customer_arrived_$rideId',
      type: 'customer_arrived',
      title: 'Customer Has Arrived! 👋',
      message: 'Customer $customerName has arrived at pickup location',
      timestamp: DateTime.now(),
      data: {
        'ride_id': rideId,
        'customer_name': customerName,
      },
    );

    await addNotification(notification);
  }
}
