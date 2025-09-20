import 'package:flutter/material.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final NotificationService _notificationService = NotificationService();
  List<NotificationItem> _notifications = [];
  List<NotificationItem> _filteredNotifications = [];
  String _selectedFilter = 'all';
  String _searchQuery = '';
  bool _isLoading = true;

  final List<String> _filterOptions = [
    'all',
    'ride_accepted',
    'ride_cancelled',
    'ride_rejected',
    'chat',
    'driver_arrived',
    'ride_completed',
    'payment',
  ];

  @override
  void initState() {
    super.initState();
    _loadNotifications();

    // Clear any test notifications on first load
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _clearTestNotifications();
    });
  }

  Future<void> _clearTestNotifications() async {
    try {
      final notifications = await _notificationService.getNotifications();
      final testNotifications =
          notifications
              .where(
                (n) =>
                    n.id.startsWith('test_') ||
                    n.title.contains('Test Notification'),
              )
              .toList();

      for (final notification in testNotifications) {
        await _notificationService.deleteNotification(notification.id);
      }

      if (testNotifications.isNotEmpty) {
        await _loadNotifications();
        print('🧹 Cleared ${testNotifications.length} test notifications');
      }
    } catch (e) {
      print('❌ Error clearing test notifications: $e');
    }
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final notifications = await _notificationService.getNotifications();
      setState(() {
        _notifications = notifications;
        _filteredNotifications = notifications;
        _isLoading = false;
      });
      _applyFilters();
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      print('❌ Error loading notifications: $e');
    }
  }

  void _applyFilters() {
    List<NotificationItem> filtered = _notifications;

    // Apply type filter
    if (_selectedFilter != 'all') {
      filtered =
          filtered
              .where((notification) => notification.type == _selectedFilter)
              .toList();
    }

    // Apply search filter
    if (_searchQuery.isNotEmpty) {
      filtered =
          filtered.where((notification) {
            return notification.title.toLowerCase().contains(
                  _searchQuery.toLowerCase(),
                ) ||
                notification.message.toLowerCase().contains(
                  _searchQuery.toLowerCase(),
                );
          }).toList();
    }

    setState(() {
      _filteredNotifications = filtered;
    });
  }

  Future<void> _markAsRead(NotificationItem notification) async {
    await _notificationService.markAsRead(notification.id);
    await _loadNotifications();
  }

  Future<void> _deleteNotification(NotificationItem notification) async {
    await _notificationService.deleteNotification(notification.id);
    await _loadNotifications();
  }

  Future<void> _markAllAsRead() async {
    await _notificationService.markAllAsRead();
    await _loadNotifications();
  }

  Future<void> _clearAllNotifications() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Clear All Notifications'),
            content: const Text(
              'Are you sure you want to clear all notifications? This action cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  'Clear All',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
    );

    if (confirmed == true) {
      await _notificationService.clearAllNotifications();
      await _loadNotifications();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        elevation: 0,
        title: Text(
          'Notifications',
          style: Theme.of(context).appBarTheme.titleTextStyle,
        ),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(
            Icons.arrow_back,
            color: Theme.of(context).appBarTheme.foregroundColor,
          ),
        ),
        actions: [
          if (_notifications.isNotEmpty)
            PopupMenuButton<String>(
              onSelected: (value) async {
                switch (value) {
                  case 'mark_all_read':
                    await _markAllAsRead();
                    break;
                  case 'clear_all':
                    await _clearAllNotifications();
                    break;
                }
              },
              itemBuilder:
                  (context) => [
                    const PopupMenuItem(
                      value: 'mark_all_read',
                      child: Row(
                        children: [
                          Icon(Icons.mark_email_read, color: Colors.blue),
                          SizedBox(width: 8),
                          Text('Mark All as Read'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'clear_all',
                      child: Row(
                        children: [
                          Icon(Icons.clear_all, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Clear All'),
                        ],
                      ),
                    ),
                  ],
              icon: const Icon(Icons.more_vert),
            ),
        ],
      ),
      body: Column(
        children: [
          // Search and Filter Section
          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Search Bar
                TextField(
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value;
                    });
                    _applyFilters();
                  },
                  decoration: InputDecoration(
                    hintText: 'Search notifications...',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Theme.of(context).cardTheme.color,
                  ),
                ),
                const SizedBox(height: 12),
                // Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children:
                        _filterOptions.map((filter) {
                          final isSelected = _selectedFilter == filter;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(_getFilterLabel(filter)),
                              selected: isSelected,
                              onSelected: (selected) {
                                setState(() {
                                  _selectedFilter = filter;
                                });
                                _applyFilters();
                              },
                              backgroundColor:
                                  Theme.of(context).cardTheme.color,
                              selectedColor: const Color(
                                0xFF3498DB,
                              ).withOpacity(0.2),
                              checkmarkColor: const Color(0xFF3498DB),
                            ),
                          );
                        }).toList(),
                  ),
                ),
              ],
            ),
          ),
          // Notifications List
          Expanded(
            child:
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _filteredNotifications.isEmpty
                    ? _buildEmptyState()
                    : RefreshIndicator(
                      onRefresh: _loadNotifications,
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _filteredNotifications.length,
                        itemBuilder: (context, index) {
                          final notification = _filteredNotifications[index];
                          return _buildNotificationCard(notification);
                        },
                      ),
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.notifications_none, size: 64, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            _searchQuery.isNotEmpty || _selectedFilter != 'all'
                ? 'No notifications found'
                : 'No notifications yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _searchQuery.isNotEmpty || _selectedFilter != 'all'
                ? 'Try adjusting your search or filter'
                : 'You\'ll see ride updates and messages here',
            style: TextStyle(fontSize: 14, color: Colors.grey[500]),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationCard(NotificationItem notification) {
    return GestureDetector(
      onTap: () async {
        print('🔔 Notification card tapped: ${notification.title}');
        if (!notification.isRead) {
          await _markAsRead(notification);
        }
        _showNotificationDetails(notification);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color:
                  Theme.of(context).brightness == Brightness.dark
                      ? Colors.black.withOpacity(0.3)
                      : const Color(0xFF2C3E50).withOpacity(0.08),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
          border:
              !notification.isRead
                  ? Border.all(
                    color: notification.color.withOpacity(0.3),
                    width: 1,
                  )
                  : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Leading icon
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: notification.color.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  notification.icon,
                  color: notification.color,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notification.title,
                      style: TextStyle(
                        fontWeight:
                            notification.isRead
                                ? FontWeight.w500
                                : FontWeight.w600,
                        fontSize: 16,
                        color: Theme.of(context).textTheme.titleMedium?.color,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.message,
                      style: TextStyle(
                        fontSize: 14,
                        color: Theme.of(context).textTheme.bodyMedium?.color,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 12,
                          color: Colors.grey[500],
                        ),
                        const SizedBox(width: 4),
                        Text(
                          notification.formattedTime,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[500],
                          ),
                        ),
                        if (!notification.isRead) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: notification.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              // Trailing menu
              GestureDetector(
                onTap: () {
                  print('🔔 Menu button tapped');
                  // This prevents the parent GestureDetector from being triggered
                },
                child: PopupMenuButton<String>(
                  onSelected: (value) async {
                    print('🔔 Menu item selected: $value');
                    switch (value) {
                      case 'mark_read':
                        await _markAsRead(notification);
                        break;
                      case 'delete':
                        await _deleteNotification(notification);
                        break;
                    }
                  },
                  itemBuilder:
                      (context) => [
                        if (!notification.isRead)
                          const PopupMenuItem(
                            value: 'mark_read',
                            child: Row(
                              children: [
                                Icon(Icons.mark_email_read, color: Colors.blue),
                                SizedBox(width: 8),
                                Text('Mark as Read'),
                              ],
                            ),
                          ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete, color: Colors.red),
                              SizedBox(width: 8),
                              Text('Delete'),
                            ],
                          ),
                        ),
                      ],
                  icon: const Icon(Icons.more_vert),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showNotificationDetails(NotificationItem notification) {
    print('🔔 Showing notification details for: ${notification.title}');

    // Ensure we have a valid context
    if (!context.mounted) {
      print('❌ Context not mounted, cannot show dialog');
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: true,
      builder:
          (BuildContext dialogContext) => AlertDialog(
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: notification.color.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(notification.icon, color: notification.color),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(notification.title)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.message,
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Date: ${notification.formattedDate}',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                  if (notification.data != null &&
                      notification.data!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Additional Details:',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    ...notification.data!.entries.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${entry.key}: ${entry.value}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  print('🔔 Closing notification details dialog');
                  Navigator.of(dialogContext).pop();
                },
                child: const Text('Close'),
              ),
            ],
          ),
    ).then((_) {
      print('🔔 Notification details dialog closed');
    });
  }

  String _getFilterLabel(String filter) {
    switch (filter) {
      case 'all':
        return 'All';
      case 'ride_accepted':
        return 'Accepted';
      case 'ride_cancelled':
        return 'Cancelled';
      case 'ride_rejected':
        return 'Rejected';
      case 'chat':
        return 'Chat';
      case 'driver_arrived':
        return 'Arrived';
      case 'ride_completed':
        return 'Completed';
      case 'payment':
        return 'Payment';
      default:
        return filter;
    }
  }
}
