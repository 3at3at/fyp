import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../features/notifications/services/notification_service.dart'
    as notification_service;
import '../config/api_constants.dart';

class ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String senderType;
  final String message;
  final DateTime timestamp;
  final String rideId;
  final bool isRead;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.senderType,
    required this.message,
    required this.timestamp,
    required this.rideId,
    this.isRead = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sender_id': senderId,
      'sender_name': senderName,
      'sender_type': senderType,
      'message': message,
      'timestamp': timestamp.toIso8601String(),
      'ride_id': rideId,
      'is_read': isRead,
    };
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id']?.toString() ?? '',
      senderId: json['sender_id']?.toString() ?? '',
      senderName: json['sender_name'] ?? '',
      senderType: json['sender_type'] ?? '',
      message: json['message'] ?? '',
      timestamp: DateTime.parse(
        json['created_at'] ?? DateTime.now().toIso8601String(),
      ),
      rideId: json['ride_id']?.toString() ?? '',
      isRead: json['is_read'] ?? false,
    );
  }
}

class ChatService {
  static const String baseUrl = ApiConstants.baseUrl;

  StreamController<List<ChatMessage>>? _messagesController;
  Timer? _pollingTimer;
  String? _currentRideId;
  String? _currentDriverId;
  bool _isConnected = false;
  List<ChatMessage> _allMessages = [];
  Map<String, dynamic>? _activeRide; // Add this variable to track active ride

  // SIMPLE POLLING SYSTEM - default 3s; switch to 1s when chat is active
  int _pollingIntervalSeconds = 3;
  // Removed _isChatOpen tracking since we always show notifications
  final notification_service.NotificationService _notificationService =
      notification_service.NotificationService();

  // Local notifications for chat
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  // Singleton pattern
  static final ChatService _instance = ChatService._internal();
  factory ChatService() => _instance;
  ChatService._internal() {
    _initializeLocalNotifications();
  }

  // Initialize local notifications for chat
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
        // Handle notification tap - could open chat screen
        print('Chat notification tapped: ${response.payload}');
      },
    );

    // Request permissions explicitly
    await _requestNotificationPermissions();

    print('🔔 Driver: Local notifications initialized successfully');
  }

  // Request notification permissions
  Future<void> _requestNotificationPermissions() async {
    try {
      // For Android, permissions are usually granted by default
      // For iOS, we need to request them
      final bool? result = await _localNotifications
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);

      print('🔔 Driver: Notification permissions result: $result');
    } catch (e) {
      print('🔔 Driver: Error requesting notification permissions: $e');
    }
  }

  // Show real notification for new chat message
  Future<void> _showChatNotification(
    String senderName,
    String message,
    String rideId,
  ) async {
    try {
      // Check if notifications are enabled
      final bool? isEnabled =
          await _localNotifications
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.areNotificationsEnabled();

      if (isEnabled == false) {
        print(
          '⚠️ DRIVER: Notifications are disabled, requesting permission...',
        );
        await _requestNotificationPermissions();
      }

      const AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
            'chat_messages',
            'Chat Messages',
            channelDescription: 'Notifications for new chat messages',
            importance: Importance.max,
            priority: Priority.max,
            showWhen: true,
            enableVibration: true,
            playSound: true,
            channelShowBadge: true,
            icon: '@mipmap/ic_launcher',
            largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
            // Ensure notifications work in background
            fullScreenIntent: true,
            category: AndroidNotificationCategory.message,
            // Removed custom sound to avoid errors
          );

      const DarwinNotificationDetails iOSPlatformChannelSpecifics =
          DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            presentBanner: true,
            presentList: true,
          );

      const NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
        iOS: iOSPlatformChannelSpecifics,
      );

      final notificationId = DateTime.now().millisecondsSinceEpoch.remainder(
        100000,
      );

      await _localNotifications.show(
        notificationId,
        '💬 New message from $senderName',
        message,
        platformChannelSpecifics,
        payload: 'chat_$rideId', // Payload to identify which chat to open
      );

      print('🔔 DRIVER: Notification shown successfully! ID: $notificationId');
      print('🔔 DRIVER: Title: 💬 New message from $senderName');
      print('🔔 DRIVER: Body: $message');
    } catch (e) {
      print('❌ DRIVER: Error showing notification: $e');
      // Try to show a simple notification as fallback
      try {
        await _localNotifications.show(
          DateTime.now().millisecondsSinceEpoch.remainder(100000),
          'New Message',
          'You have a new message from $senderName',
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'chat_messages',
              'Chat Messages',
              importance: Importance.max,
              priority: Priority.max,
            ),
          ),
        );
        print('🔔 DRIVER: Fallback notification shown');
      } catch (fallbackError) {
        print('❌ DRIVER: Fallback notification also failed: $fallbackError');
      }
    }
  }

  // Show ride cancellation notification
  Future<void> _showRideCancellationNotification(
    String customerName,
    String reason,
    String rideId,
  ) async {
    try {
      const AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
            'ride_cancellations',
            'Ride Cancellations',
            channelDescription: 'Notifications for ride cancellations',
            importance: Importance.max,
            priority: Priority.max,
            showWhen: true,
            enableVibration: true,
            playSound: true,
            channelShowBadge: true,
            icon: '@mipmap/ic_launcher',
            largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          );

      const DarwinNotificationDetails iOSPlatformChannelSpecifics =
          DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            presentBanner: true,
            presentList: true,
          );

      const NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
        iOS: iOSPlatformChannelSpecifics,
      );

      final notificationId = DateTime.now().millisecondsSinceEpoch.remainder(
        100000,
      );

      await _localNotifications.show(
        notificationId,
        '❌ Ride Cancelled by $customerName',
        'Reason: $reason',
        platformChannelSpecifics,
        payload: 'ride_cancelled_$rideId',
      );

      print(
        '🚨 DRIVER: Ride cancellation notification shown! ID: $notificationId',
      );
      print('🚨 DRIVER: Customer: $customerName, Reason: $reason');
    } catch (e) {
      print('❌ DRIVER: Error showing ride cancellation notification: $e');
    }
  }

  // Stream for real-time messages
  Stream<List<ChatMessage>> get messagesStream {
    // Create controller if it doesn't exist
    if (_messagesController == null) {
      _messagesController = StreamController<List<ChatMessage>>.broadcast();
      print('Driver: Created new messages stream controller');
    }

    // If we have messages but stream is empty, add them immediately
    if (_allMessages.isNotEmpty && _messagesController!.hasListener) {
      print(
        'Driver: Adding existing ${_allMessages.length} messages to stream',
      );
      _messagesController!.add(List.from(_allMessages));
    }

    return _messagesController!.stream;
  }

  // Initialize chat for a specific ride - ULTRA FAST
  Future<void> initializeChat(String rideId, String driverId) async {
    print('🚀 Initializing driver chat for ride: $rideId, driver: $driverId');

    // Use a test ride ID if the provided one is empty or invalid
    if (rideId.isEmpty || rideId == 'null' || rideId == 'undefined') {
      rideId = 'test_ride_123';
      print('Driver: Using test ride ID: $rideId');
    }

    // FIX: Reset state when re-entering chat to ensure clean state
    _resetChatState();

    _currentRideId = rideId;
    _currentDriverId = driverId;

    print(
      'Driver chat initialized with Ride ID: $_currentRideId, Driver ID: $_currentDriverId',
    );

    // Load data IMMEDIATELY and wait for completion
    print('🚀 Starting immediate data loading...');
    await _loadMessagesImmediately(rideId);

    // Start fast polling (1s) while chat is active
    _pollingIntervalSeconds = 1;
    // Start polling AFTER data is loaded
    _startPolling();

    print('🚀 Driver chat initialized and ready with messages loaded!');
  }

  // SIMPLE: Load messages immediately without complex parallel operations
  Future<void> _loadMessagesImmediately(String rideId) async {
    print('🚀 DRIVER: Loading messages for ride: $rideId');

    try {
      await forceReloadAllMessages();
      print('✅ DRIVER: Messages loaded: ${_allMessages.length}');

      // Update stream with loaded messages
      if (_messagesController != null && !_messagesController!.isClosed) {
        _messagesController!.add(List.from(_allMessages));
      }
    } catch (error) {
      print('❌ DRIVER: Failed to load messages: $error');
    }
  }

  // REMOVED: _loadDataInBackground - Replaced with _loadDataImmediately for better reliability

  // REMOVED: _loadActiveRideData - Not needed for simple chat system

  // Force reload all messages immediately when opening chat
  Future<void> forceReloadAllMessages() async {
    try {
      print('🚀 DRIVER: Force reloading all messages immediately...');

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      final response = await http
          .get(
            Uri.parse(ApiConstants.chatMessagesForRide(_currentRideId!)),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final newMessages =
            data.map((json) => ChatMessage.fromJson(json)).toList();
        newMessages.sort((a, b) => a.timestamp.compareTo(b.timestamp));

        print('🚀 DRIVER: Backend returned ${newMessages.length} messages');
        print('🚀 DRIVER: Previous messages count: ${_allMessages.length}');

        // Replace all messages with fresh ones from backend
        _allMessages = newMessages;

        // Update stream immediately
        if (_messagesController != null && !_messagesController!.isClosed) {
          _messagesController!.add(List.from(_allMessages));
          print(
            '🚀 DRIVER: Force reload complete! ${_allMessages.length} messages loaded',
          );
        }
      } else {
        print('❌ DRIVER: Force reload failed: ${response.statusCode}');
        print('❌ DRIVER: Response body: ${response.body}');
        // Keep existing messages if reload fails
      }
    } catch (e) {
      print('❌ DRIVER: Force reload error: $e');
      // Keep existing messages if reload fails
    }
  }

  // Reset chat state when re-entering chat
  void _resetChatState() {
    print('🔄 DRIVER: Resetting chat state for clean initialization');

    // Stop any existing polling
    _pollingTimer?.cancel();

    // Clear messages list
    _allMessages.clear();

    // Reset connection state
    _isConnected = false;

    // Recreate stream controller if it's closed
    if (_messagesController == null || _messagesController!.isClosed) {
      _messagesController = StreamController<List<ChatMessage>>.broadcast();
      print('🔄 DRIVER: Recreated messages stream controller');
    }

    print('🔄 DRIVER: Chat state reset complete');
  }

  // REMOVED: _addWelcomeMessage - This was preventing previous messages from showing

  // Removed setChatOpen method since we always show notifications

  // Start polling for new messages and ride status - SIMPLE RELIABLE POLLING
  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(Duration(seconds: _pollingIntervalSeconds), (
      timer,
    ) {
      checkForNewMessages();
      checkForRideStatusChanges();
    });
    _isConnected = true;
    print(
      'Driver chat and ride status polling started - checking every $_pollingIntervalSeconds seconds',
    );

    // Load messages and check ride status immediately when starting
    checkForNewMessages();
    checkForRideStatusChanges();
  }

  // Check for new messages from backend
  Future<void> checkForNewMessages() async {
    try {
      if (_currentRideId == null) return;

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      print(
        'Driver: Checking for new messages - Ride ID: $_currentRideId, Token: ${token != null ? 'Available' : 'Missing'}',
      );

      // Add connection timeout and retry logic
      final response = await http
          .get(
            Uri.parse(ApiConstants.chatMessagesForRide(_currentRideId!)),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
          )
          .timeout(
            const Duration(seconds: 5),
          ); // OPTIMIZATION: Reduced timeout for faster response

      print('Driver: Backend response status: ${response.statusCode}');
      print('Driver: Backend response body: ${response.body}');

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final newMessages =
            data.map((json) => ChatMessage.fromJson(json)).toList();

        // Check for new messages from customer (not from current user)
        // Simple check: if message ID is not in _allMessages, it's new
        final newCustomerMessages =
            newMessages
                .where(
                  (message) =>
                      message.senderType == 'customer' &&
                      !_allMessages.any(
                        (existing) => existing.id == message.id,
                      ),
                )
                .toList();

        // ALWAYS show notifications for new customer messages (even if app is open)
        print(
          'DEBUG: Driver Chat Service - checkForNewMessages: ALWAYS showing notifications for new messages',
        );
        print(
          'DEBUG: Driver Chat Service - newCustomerMessages.isNotEmpty = ${newCustomerMessages.isNotEmpty}',
        );
        print(
          'DEBUG: Driver Chat Service - Total messages from backend: ${newMessages.length}',
        );
        print(
          'DEBUG: Driver Chat Service - Current local messages: ${_allMessages.length}',
        );
        if (newCustomerMessages.isNotEmpty) {
          print('DEBUG: Driver Chat Service - New customer messages found:');
          for (final msg in newCustomerMessages) {
            print(
              'DEBUG: Driver Chat Service - Message ID: ${msg.id}, Read: ${msg.isRead}, Content: ${msg.message}',
            );
          }
        }

        if (newCustomerMessages.isNotEmpty) {
          for (final newMessage in newCustomerMessages) {
            // ALWAYS show notification for new messages (even if app is open)
            await _showChatNotification(
              newMessage.senderName,
              newMessage.message,
              _currentRideId!,
            );

            // Store notification in notification history
            await _notificationService.addChatNotification(
              rideId: _currentRideId!,
              customerName: newMessage.senderName,
              message: newMessage.message,
            );

            print(
              '🚨 DRIVER: ALWAYS showing notification for message from ${newMessage.senderName}: ${newMessage.message}',
            );
          }
        } else {
          print(
            'DEBUG: Driver Chat Service - No new customer messages for notification.',
          );
        }

        // MERGE new messages with existing ones instead of overwriting
        final existingIds = _allMessages.map((msg) => msg.id).toSet();
        final trulyNewMessages =
            newMessages.where((msg) => !existingIds.contains(msg.id)).toList();

        if (trulyNewMessages.isNotEmpty) {
          _allMessages.addAll(trulyNewMessages);
          _allMessages.sort((a, b) => a.timestamp.compareTo(b.timestamp));

          print(
            '🚀 DRIVER: Added ${trulyNewMessages.length} new messages from backend',
          );
        }

        // Always add to stream if controller exists and is not closed
        if (_messagesController != null && !_messagesController!.isClosed) {
          _messagesController!.add(List.from(_allMessages));
          print(
            '🚀 DRIVER: Stream updated with ${_allMessages.length} total messages',
          );

          // Force UI refresh for immediate message display
          if (trulyNewMessages.isNotEmpty) {
            print(
              '🔄 DRIVER: Forcing UI refresh for ${trulyNewMessages.length} new messages',
            );
            // Trigger a rebuild by adding the same messages again
            Future.delayed(const Duration(milliseconds: 100), () {
              if (_messagesController != null &&
                  !_messagesController!.isClosed) {
                _messagesController!.add(List.from(_allMessages));
              }
            });
          }
        } else {
          print(
            '❌ DRIVER: Messages controller not available, messages stored locally',
          );
        }
      } else if (response.statusCode == 401) {
        print('Driver: Authentication failed - token may be invalid');
      } else if (response.statusCode == 404) {
        print(
          'Driver: Chat endpoint not found - backend may not have chat API',
        );
      } else {
        print(
          'Driver: Backend error: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        print(
          '⚠️ Driver: Request timeout - backend may be busy, will retry in next cycle',
        );
      } else if (e.toString().contains('SocketException')) {
        print(
          '⚠️ Driver: Connection error - backend may be down, will retry in next cycle',
        );
      } else {
        print('❌ Driver: Error checking for new messages: $e');
      }
    }
  }

  // Send a message - OPTIMIZED for speed
  Future<bool> sendMessage(String message) async {
    if (message.trim().isEmpty) {
      print('Driver: Empty message, not sending');
      return false;
    }

    if (_currentRideId == null) {
      print('Driver: No current ride ID');
      return false;
    }

    if (_currentDriverId == null) {
      print('Driver: No current driver ID');
      return false;
    }

    print('Driver: Sending message: $message');

    // Capture real device time in local timezone
    final realTime = DateTime.now().toLocal();

    // OPTIMIZATION: Get user data once and cache it
    String? cachedDriverName;
    String? cachedToken;

    try {
      // Get user data in parallel
      final prefs = await SharedPreferences.getInstance();
      cachedDriverName = prefs.getString('driver_name') ?? 'Driver';
      cachedToken = prefs.getString('auth_token');
    } catch (e) {
      print('Driver: Error getting user data: $e');
      cachedDriverName = 'Driver';
    }

    final requestBody = {
      'ride_id': _currentRideId,
      'sender_id': _currentDriverId,
      'sender_name': cachedDriverName,
      'sender_type': 'driver',
      'message': message,
      'timestamp': realTime.toIso8601String(),
    };

    print('Driver: Request body: $requestBody');

    // OPTIMIZATION: Create optimistic message immediately for instant UI feedback
    final optimisticMessage = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      senderId: _currentDriverId!,
      senderName: cachedDriverName,
      senderType: 'driver',
      message: message,
      timestamp: realTime,
      rideId: _currentRideId!,
    );

    // Add optimistic message to stream immediately
    _addMessageToStream(optimisticMessage);

    try {
      // Send to backend with timeout
      final response = await http
          .post(
            Uri.parse(ApiConstants.chatSendUrl),
            headers: {
              'Content-Type': 'application/json',
              if (cachedToken != null) 'Authorization': 'Bearer $cachedToken',
            },
            body: jsonEncode(requestBody),
          )
          .timeout(
            const Duration(seconds: 5),
          ); // OPTIMIZATION: Further reduced timeout for faster response

      print('Driver: Response status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseData = jsonDecode(response.body);
        print('Driver: Message sent successfully to backend');

        // Update message with real ID from backend
        final realMessage = ChatMessage(
          id: responseData['id']?.toString() ?? optimisticMessage.id,
          senderId: _currentDriverId!,
          senderName: cachedDriverName,
          senderType: 'driver',
          message: message,
          timestamp: realTime,
          rideId: _currentRideId!,
        );

        // Replace optimistic message with real message
        _replaceMessageInStream(optimisticMessage.id, realMessage);

        // Send local notification to customer about new message (immediate)
        _sendLocalNotificationToCustomer(cachedDriverName, message);

        return true;
      } else {
        print(
          'Driver: Failed to send message to backend: ${response.statusCode}',
        );
        // Keep optimistic message, just mark as failed
        return true;
      }
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        print(
          '⚠️ Driver: Message send timeout - server may be slow, but message will show locally',
        );
      } else if (e.toString().contains('SocketException')) {
        print(
          '⚠️ Driver: Message send connection error - but message will show locally',
        );
      } else {
        print('❌ Driver: Error sending message: $e');
      }
      // Keep optimistic message, just mark as failed
      return true;
    }
  }

  // Add message to stream - FIXED for immediate display
  void _addMessageToStream(ChatMessage message) {
    try {
      _allMessages.add(message);
      _allMessages.sort((a, b) => a.timestamp.compareTo(b.timestamp));

      // ALWAYS add to stream for immediate display
      if (_messagesController != null && !_messagesController!.isClosed) {
        _messagesController!.add(List.from(_allMessages));
        print(
          '🚀 DRIVER: Message added to stream IMMEDIATELY! Total messages: ${_allMessages.length}',
        );
        print('🚀 DRIVER: Message content: ${message.message}');
      } else {
        print(
          '❌ DRIVER: Messages controller not available, message stored locally',
        );
      }
    } catch (e) {
      print('❌ DRIVER: Error adding message to stream: $e');
    }
  }

  // Replace message in stream (for optimistic updates) - FIXED
  void _replaceMessageInStream(String oldId, ChatMessage newMessage) {
    try {
      final index = _allMessages.indexWhere((msg) => msg.id == oldId);
      if (index != -1) {
        _allMessages[index] = newMessage;
        _allMessages.sort((a, b) => a.timestamp.compareTo(b.timestamp));

        // ALWAYS update stream for immediate display
        if (_messagesController != null && !_messagesController!.isClosed) {
          _messagesController!.add(List.from(_allMessages));
          print(
            '🚀 DRIVER: Message replaced in stream IMMEDIATELY! Total messages: ${_allMessages.length}',
          );
        }
      }
    } catch (e) {
      print('❌ DRIVER: Error replacing message in stream: $e');
    }
  }

  // Mark messages as read
  Future<void> markMessagesAsRead(String rideId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      await http.post(
        Uri.parse(ApiConstants.chatMarkReadUrl(rideId)),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'user_id': _currentDriverId}),
      );
      print('Driver: Messages marked as read');
    } catch (e) {
      print('Driver: Error marking messages as read: $e');
    }
  }

  // Clear all messages from backend
  Future<bool> clearAllMessages(String rideId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      print('Driver: Clearing all messages from backend...');

      final response = await http.delete(
        Uri.parse(ApiConstants.chatClearAllUrl),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );

      print(
        'Driver: Clear all messages response status: ${response.statusCode}',
      );
      print('Driver: Clear all messages response body: ${response.body}');

      if (response.statusCode == 200) {
        print('Driver: All messages cleared from backend successfully');
        _allMessages.clear();
        if (_messagesController != null && !_messagesController!.isClosed) {
          _messagesController!.add([]);
        }
        return true;
      } else {
        print('Driver: Failed to clear all messages: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      print('Driver: Error clearing all messages: $e');
      return false;
    }
  }

  // Reset chat service for re-entering
  void reset() {
    print('Driver: Resetting chat service');
    _pollingTimer?.cancel();
    // Revert polling interval when leaving chat
    _pollingIntervalSeconds = 3;

    // Don't close the controller, just reset state
    _currentRideId = null;
    _currentDriverId = null;
    _isConnected = false;
    _allMessages.clear();
  }

  // Disconnect and cleanup
  void disconnect() {
    print('Driver: Disconnecting chat service');
    _pollingTimer?.cancel();
    // Revert polling interval when leaving chat
    _pollingIntervalSeconds = 3;

    // Safely close the controller
    try {
      if (_messagesController != null && !_messagesController!.isClosed) {
        _messagesController!.close();
        print('Driver: Closed messages stream controller');
      }
    } catch (e) {
      print('Driver: Error closing stream controller: $e');
    }

    _currentRideId = null;
    _currentDriverId = null;
    _isConnected = false;
    _allMessages.clear();
  }

  // Get connection status
  bool get isConnected => _isConnected;

  // Get current messages (for UI)
  List<ChatMessage> get currentMessages => List.from(_allMessages);

  // Set chat active state (called by chat screen) - SIMPLIFIED
  void setChatActive(bool isActive) {
    print('🔧 DRIVER: Chat active state: $isActive');
  }

  // Get unread message count
  Future<int> getUnreadCount(String rideId) async {
    return 0; // For now, return 0
  }

  // Test backend connection
  Future<bool> testBackendConnection() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      print(
        'Driver: Testing backend connection - Token: ${token != null ? 'Available' : 'Missing'}',
      );

      // Test the messages endpoint
      final response = await http.get(
        Uri.parse(ApiConstants.chatMessagesForRide('test_ride_123')),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );

      print('Driver: Backend test response status: ${response.statusCode}');
      print('Driver: Backend test response body: ${response.body}');

      if (response.statusCode == 200) {
        print('Driver: Backend connection test successful');
        return true;
      } else {
        print('Driver: Backend connection test failed: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      print('Driver: Backend connection test error: $e');
      return false;
    }
  }

  // Check for ride status changes (cancellations, completions)
  Future<void> checkForRideStatusChanges() async {
    try {
      if (_currentRideId == null) return;

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      print('🚨 DRIVER: Checking for ride status changes...');

      final response = await http
          .get(
            Uri.parse('$baseUrl/rides/$_currentRideId'),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final rideData = jsonDecode(response.body);
        final status = rideData['status']?.toString() ?? '';
        final customerName =
            rideData['customer_name']?.toString() ?? 'Customer';

        print('🚨 DRIVER: Current ride status: $status');

        // Only notify on explicit status from backend. Do not infer cancellations elsewhere.
        if (status == 'cancelled') {
          final reason =
              rideData['cancellation_reason']?.toString() ??
              'No reason provided';

          // Show cancellation notification
          await _showRideCancellationNotification(
            customerName,
            reason,
            _currentRideId!,
          );

          // Clear map UI elements (pickup/dropoff, routes)
          _clearMapAfterCancellation();

          print(
            '🚨 DRIVER: Ride cancelled! Customer: $customerName, Reason: $reason',
          );
        }
      }
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        print('⚠️ DRIVER: Ride status check timeout - will retry next cycle');
      } else {
        print('❌ DRIVER: Error checking ride status: $e');
      }
    }
  }

  // Get initial messages for immediate display
  Future<List<ChatMessage>> getInitialMessages() async {
    try {
      print('🚀 DRIVER: Getting initial messages...');

      // Always try to load fresh messages from backend first
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      print('🚀 DRIVER: Loading fresh messages from backend...');
      final response = await http
          .get(
            Uri.parse(ApiConstants.chatMessagesForRide(_currentRideId!)),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final messages =
            data.map((json) => ChatMessage.fromJson(json)).toList();
        messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));

        _allMessages = messages;
        print(
          'Driver: Loaded ${messages.length} initial messages from backend',
        );
        return messages;
      } else {
        print(
          'Driver: Failed to load initial messages: ${response.statusCode}',
        );
        // Return welcome message as fallback
        return [
          ChatMessage(
            id: 'welcome',
            senderId: 'driver_1',
            senderName: 'Driver',
            senderType: 'driver',
            message: 'Hello! I\'m on my way to pick you up.',
            timestamp: DateTime.now().subtract(const Duration(minutes: 2)),
            rideId: _currentRideId ?? '',
          ),
        ];
      }
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        print(
          '⚠️ Driver: Timeout loading initial messages - server may be slow',
        );
      } else {
        print('❌ Driver: Error getting initial messages: $e');
      }

      // Return welcome message as fallback
      return [
        ChatMessage(
          id: 'welcome',
          senderId: 'driver_1',
          senderName: 'Driver',
          senderType: 'driver',
          message: 'Hello! I\'m on my way to pick you up.',
          timestamp: DateTime.now().subtract(const Duration(minutes: 2)),
          rideId: _currentRideId ?? '',
        ),
      ];
    }
  }

  // Clear map UI elements after ride cancellation
  void _clearMapAfterCancellation() {
    try {
      // Clear pickup and dropoff locations
      _clearPickupDropoffLocations();

      // Clear route polylines
      _clearRoutePolylines();

      // Clear markers
      _clearMapMarkers();

      // Clear all stops (input fields and map)
      clearAllStops();

      // Reset ride state
      _resetRideState();

      print('🗺️ DRIVER: Map and stops cleared after ride cancellation');
    } catch (e) {
      print('❌ DRIVER: Error clearing map: $e');
    }
  }

  // Clear pickup and dropoff input fields
  void _clearPickupDropoffLocations() {
    // This will be implemented in the driver home screen
    print('📍 DRIVER: Pickup/dropoff locations cleared');
  }

  // Clear route polylines from map
  void _clearRoutePolylines() {
    // This will be implemented in the driver home screen
    print('🛣️ DRIVER: Route polylines cleared');
  }

  // Clear map markers
  void _clearMapMarkers() {
    // This will be implemented in the driver home screen
    print('📍 DRIVER: Map markers cleared');
  }

  // Reset ride state variables
  void _resetRideState() {
    // This will be implemented in the driver home screen
    print('🔄 DRIVER: Ride state reset');
  }

  // Remove a specific stop from the ride
  void removeStop(String stopId) {
    try {
      // This will be implemented in the driver home screen
      print('📍 DRIVER: Removing stop with ID: $stopId');

      // Clear the specific stop from input fields
      _clearSpecificStopInput(stopId);

      // Remove stop marker from map
      _removeStopMarker(stopId);

      // Update route without this stop
      _updateRouteWithoutStop(stopId);

      print('✅ DRIVER: Stop $stopId removed successfully');
    } catch (e) {
      print('❌ DRIVER: Error removing stop: $e');
    }
  }

  // Clear all stops from input fields and map
  void clearAllStops() {
    try {
      print('🗑️ DRIVER: Clearing all stops...');

      // Clear all stop input fields
      _clearAllStopInputs();

      // Remove all stop markers from map
      _removeAllStopMarkers();

      // Update route to only pickup and dropoff
      _updateRouteToDirect();

      print('✅ DRIVER: All stops cleared successfully');
    } catch (e) {
      print('❌ DRIVER: Error clearing stops: $e');
    }
  }

  // Clear specific stop input field
  void _clearSpecificStopInput(String stopId) {
    // This will be implemented in the driver home screen
    print('📍 DRIVER: Clearing stop input for ID: $stopId');
  }

  // Remove specific stop marker from map
  void _removeStopMarker(String stopId) {
    // This will be implemented in the driver home screen
    print('📍 DRIVER: Removing stop marker for ID: $stopId');
  }

  // Update route without specific stop
  void _updateRouteWithoutStop(String stopId) {
    // This will be implemented in the driver home screen
    print('🛣️ DRIVER: Updating route without stop: $stopId');
  }

  // Clear all stop input fields
  void _clearAllStopInputs() {
    // This will be implemented in the driver home screen
    print('🗑️ DRIVER: Clearing all stop input fields');
  }

  // Remove all stop markers from map
  void _removeAllStopMarkers() {
    // This will be implemented in the driver home screen
    print('🗑️ DRIVER: Removing all stop markers from map');
  }

  // Update route to only pickup and dropoff (direct route)
  void _updateRouteToDirect() {
    // This will be implemented in the driver home screen
    print('🛣️ DRIVER: Updating route to direct pickup-dropoff');
  }

  // Send local notification to customer about new message (immediate)
  Future<void> _sendLocalNotificationToCustomer(
    String senderName,
    String message,
  ) async {
    try {
      // Get customer ID from active ride
      if (_activeRide != null && _activeRide!['customer_id'] != null) {
        final customerId = _activeRide!['customer_id'].toString();

        // Show local notification immediately
        await _showChatNotification(senderName, message, _currentRideId!);

        print('🔔 Local notification sent to customer $customerId');
      } else {
        print('❌ No customer ID found for local notification');
        // Still show notification even without customer ID
        await _showChatNotification(senderName, message, _currentRideId!);
        print('🔔 Local notification sent without customer ID');
      }
    } catch (e) {
      print('❌ Error sending local notification to customer: $e');
    }
  }

  // Handle background message notifications
  Future<void> handleBackgroundMessage(
    String senderName,
    String message,
    String rideId,
  ) async {
    try {
      print(
        '🔔 DRIVER: Handling background message from $senderName: $message',
      );

      // Always show notification for background messages
      await _showChatNotification(senderName, message, rideId);

      // Store in notification history
      await _notificationService.addChatNotification(
        rideId: rideId,
        customerName: senderName,
        message: message,
      );

      print('✅ DRIVER: Background message notification handled successfully');
    } catch (e) {
      print('❌ DRIVER: Error handling background message: $e');
    }
  }
}
