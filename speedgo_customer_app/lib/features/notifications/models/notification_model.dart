import 'package:flutter/material.dart';

class NotificationItem {
  final String id;
  final String
  type; // 'ride_accepted', 'ride_cancelled', 'ride_rejected', 'chat', etc.
  final String title;
  final String message;
  final DateTime timestamp;
  final Map<String, dynamic>?
  data; // Additional data like ride_id, driver_id, etc.
  final bool isRead;

  NotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.timestamp,
    this.data,
    this.isRead = false,
  });

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    return NotificationItem(
      id: json['id'] ?? '',
      type: json['type'] ?? '',
      title: json['title'] ?? '',
      message: json['message'] ?? '',
      timestamp: DateTime.parse(
        json['timestamp'] ?? DateTime.now().toIso8601String(),
      ),
      data: json['data'],
      isRead: json['isRead'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'title': title,
      'message': message,
      'timestamp': timestamp.toIso8601String(),
      'data': data,
      'isRead': isRead,
    };
  }

  NotificationItem copyWith({
    String? id,
    String? type,
    String? title,
    String? message,
    DateTime? timestamp,
    Map<String, dynamic>? data,
    bool? isRead,
  }) {
    return NotificationItem(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      message: message ?? this.message,
      timestamp: timestamp ?? this.timestamp,
      data: data ?? this.data,
      isRead: isRead ?? this.isRead,
    );
  }

  String get formattedTime {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  String get formattedDate {
    return '${timestamp.day}/${timestamp.month}/${timestamp.year} at ${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
  }

  IconData get icon {
    switch (type) {
      case 'ride_accepted':
        return Icons.check_circle;
      case 'ride_cancelled':
        return Icons.cancel;
      case 'ride_rejected':
        return Icons.close;
      case 'chat':
        return Icons.chat;
      case 'driver_arrived':
        return Icons.location_on;
      case 'ride_completed':
        return Icons.done_all;
      case 'payment':
        return Icons.payment;
      default:
        return Icons.notifications;
    }
  }

  Color get color {
    switch (type) {
      case 'ride_accepted':
        return Colors.green;
      case 'ride_cancelled':
        return Colors.red;
      case 'ride_rejected':
        return Colors.orange;
      case 'chat':
        return Colors.blue;
      case 'driver_arrived':
        return Colors.purple;
      case 'ride_completed':
        return Colors.green;
      case 'payment':
        return Colors.amber;
      default:
        return Colors.grey;
    }
  }
}
