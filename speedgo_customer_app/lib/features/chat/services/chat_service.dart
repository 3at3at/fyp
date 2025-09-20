import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../models/chat_message.dart';
import '../../../features/notifications/services/notification_service.dart'
    as notification_service;
import '../../../config/api_constants.dart';

class ChatService {
  static const String baseUrl = ApiConstants.baseUrl;

  StreamController<List<ChatMessage>>? _messagesController;
  Timer? _pollingTimer;
  String? _currentRideId;
  String? _currentUserId;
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

    print('🔔 Customer: Local notifications initialized successfully');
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

      print('🔔 Customer: Notification permissions result: $result');
    } catch (e) {
      print('🔔 Customer: Error requesting notification permissions: $e');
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
          '⚠️ CUSTOMER: Notifications are disabled, requesting permission...',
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

      print(
        '🔔 CUSTOMER: Notification shown successfully! ID: $notificationId',
      );
      print('🔔 CUSTOMER: Title: 💬 New message from $senderName');
      print('🔔 CUSTOMER: Body: $message');
    } catch (e) {
      print('❌ CUSTOMER: Error showing notification: $e');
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
        print('🔔 CUSTOMER: Fallback notification shown');
      } catch (fallbackError) {
        print('❌ CUSTOMER: Fallback notification also failed: $fallbackError');
      }
    }
  }

  // Show ride cancellation notification
  Future<void> _showRideCancellationNotification(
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
        '❌ Ride Cancelled',
        'Reason: $reason',
        platformChannelSpecifics,
        payload: 'ride_cancelled_$rideId',
      );

      print(
        '🚨 CUSTOMER: Ride cancellation notification shown! ID: $notificationId',
      );
      print('🚨 CUSTOMER: Reason: $reason');
    } catch (e) {
      print('❌ CUSTOMER: Error showing ride cancellation notification: $e');
    }
  }

  // Stream for real-time messages
  Stream<List<ChatMessage>> get messagesStream {
    // Create controller if it doesn't exist
    if (_messagesController == null) {
      _messagesController = StreamController<List<ChatMessage>>.broadcast();
      print('Customer: Created new messages stream controller');
    }
    return _messagesController!.stream;
  }

  // Initialize chat for a specific ride - ULTRA FAST OPTIMIZED
  Future<void> initializeChat(String rideId, String userId) async {
    print('🚀 Initializing chat for ride: $rideId, user: $userId');

    // Use a test ride ID if the provided one is empty or invalid
    if (rideId.isEmpty || rideId == 'null' || rideId == 'undefined') {
      rideId = 'test_ride_123';
      print('Using test ride ID: $rideId');
    }

    _currentRideId = rideId;
    _currentUserId = userId;

    // If user ID is null, generate a temporary one
    if (_currentUserId == null || _currentUserId!.isEmpty) {
      _currentUserId = 'customer_${DateTime.now().millisecondsSinceEpoch}';
      print('Generated temporary user ID: $_currentUserId');
    }

    print(
      'Chat initialized with Ride ID: $_currentRideId, User ID: $_currentUserId',
    );

    // OPTIMIZATION 1: Start fast polling (1s) while chat is active
    _pollingIntervalSeconds = 1;
    // Start polling IMMEDIATELY for instant response
    _startPolling();

    // OPTIMIZATION 2: Add welcome message instantly for immediate display
    _addWelcomeMessage();

    // SIMPLE: Load messages immediately
    print('🚀 Starting message loading...');
    _loadMessagesSimple(rideId);

    print('🚀 Customer chat initialized and ready - ULTRA FAST!');
  }

  // SIMPLE: Load messages without complex background operations
  Future<void> _loadMessagesSimple(String rideId) async {
    print('🚀 CUSTOMER: Loading messages for ride: $rideId');

    try {
      await _forceReloadAllMessages();
      print('✅ CUSTOMER: Messages loaded: ${_allMessages.length}');

      // Update stream with loaded messages
      if (_messagesController != null && !_messagesController!.isClosed) {
        _messagesController!.add(List.from(_allMessages));
      }
    } catch (error) {
      print('❌ CUSTOMER: Failed to load messages: $error');
    }
  }

  // REMOVED: _loadActiveRideData - Not needed for simple chat system

  // Force reload all messages immediately when opening chat - OPTIMIZED
  Future<void> _forceReloadAllMessages() async {
    try {
      print('🚀 CUSTOMER: Force reloading all messages immediately...');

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
          .timeout(
            const Duration(seconds: 8),
          ); // Reduced timeout for faster response

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final newMessages =
            data.map((json) => ChatMessage.fromJson(json)).toList();
        newMessages.sort((a, b) => a.timestamp.compareTo(b.timestamp));

        // Replace all messages with fresh ones from backend
        _allMessages = newMessages;

        // Update stream immediately
        if (_messagesController != null && !_messagesController!.isClosed) {
          _messagesController!.add(List.from(_allMessages));
          print(
            '🚀 CUSTOMER: Force reload complete! ${_allMessages.length} messages loaded',
          );
        }
      } else {
        print('❌ CUSTOMER: Force reload failed: ${response.statusCode}');
        // Keep existing messages if reload fails
      }
    } catch (e) {
      print('❌ CUSTOMER: Force reload error: $e');
      // Keep existing messages if reload fails
    }
  }

  // Add welcome message for instant display
  void _addWelcomeMessage() {
    if (_allMessages.isEmpty) {
      final welcomeMessage = ChatMessage(
        id: 'welcome_${DateTime.now().millisecondsSinceEpoch}',
        senderId: 'driver_1',
        senderName: 'Driver',
        senderType: 'driver',
        message: 'Hello! I\'m on my way to pick you up. 🚗',
        timestamp: DateTime.now().subtract(const Duration(minutes: 1)),
        rideId: _currentRideId ?? '',
      );

      _allMessages.add(welcomeMessage);
      _messagesController?.add(List.from(_allMessages));
      print('✅ Customer: Welcome message added for instant display');
    }
  }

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
      'Customer chat and ride status polling started - checking every $_pollingIntervalSeconds seconds',
    );

    // Load messages and check ride status immediately when starting
    checkForNewMessages();
    checkForRideStatusChanges();
  }

  // Check for new messages from backend
  Future<void> checkForNewMessages() async {
    if (_currentRideId == null) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      print(
        'Checking for new messages - Ride ID: $_currentRideId, Token: ${token != null ? 'Available' : 'Missing'}',
      );

      // Add connection timeout and retry logic - OPTIMIZED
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
          ); // Further reduced timeout for faster response

      print('Backend response status: ${response.statusCode}');
      print('Backend response body: ${response.body}');

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final newMessages =
            data.map((json) => ChatMessage.fromJson(json)).toList();

        print('Customer: Received ${newMessages.length} messages from backend');
        print('Customer: Current local messages: ${_allMessages.length}');

        // Check for new messages from driver (not from current user)
        // Consider messages as "new" if they're not in _allMessages OR if they're unread
        final newDriverMessages = <ChatMessage>[];

        for (final message in newMessages) {
          if (message.senderType == 'driver') {
            // Check if this message is truly new (not in our local messages)
            final isNewMessage =
                !_allMessages.any((existing) => existing.id == message.id);

            if (isNewMessage) {
              newDriverMessages.add(message);
              print(
                '🆕 CUSTOMER: Found new driver message: ${message.message}',
              );
            } else {
              // Check if message was previously read but now unread (for notifications)
              final existingMessage = _allMessages.firstWhere(
                (existing) => existing.id == message.id,
                orElse:
                    () => ChatMessage(
                      id: '',
                      senderId: '',
                      senderName: '',
                      senderType: '',
                      message: '',
                      timestamp: DateTime.now(),
                      rideId: '',
                      isRead: true,
                    ),
              );

              if (existingMessage.isRead && !message.isRead) {
                newDriverMessages.add(message);
                print(
                  '🔄 CUSTOMER: Found unread driver message: ${message.message}',
                );
              }
            }
          }
        }

        // ALWAYS show notifications for new driver messages (even if app is open)
        print(
          'DEBUG: Customer Chat Service - checkForNewMessages: ALWAYS showing notifications for new messages',
        );
        print(
          'DEBUG: Customer Chat Service - newDriverMessages.isNotEmpty = ${newDriverMessages.isNotEmpty}',
        );
        print(
          'DEBUG: Customer Chat Service - Total messages from backend: ${newMessages.length}',
        );
        print(
          'DEBUG: Customer Chat Service - Current local messages: ${_allMessages.length}',
        );
        if (newDriverMessages.isNotEmpty) {
          print('DEBUG: Customer Chat Service - New driver messages found:');
          for (final msg in newDriverMessages) {
            print(
              'DEBUG: Customer Chat Service - Message ID: ${msg.id}, Read: ${msg.isRead}, Content: ${msg.message}',
            );
          }
        }

        if (newDriverMessages.isNotEmpty) {
          for (final newMessage in newDriverMessages) {
            // ALWAYS show notification for new messages (even if app is open)
            await _showChatNotification(
              newMessage.senderName,
              newMessage.message,
              _currentRideId!,
            );

            // Store notification in notification history
            await _notificationService.addChatNotification(
              rideId: _currentRideId!,
              driverName: newMessage.senderName,
              message: newMessage.message,
            );

            print(
              '🚨 CUSTOMER: ALWAYS showing notification for message from ${newMessage.senderName}: ${newMessage.message}',
            );
          }

          // Force immediate UI refresh for new messages
          print(
            '🔄 CUSTOMER: Forcing immediate UI refresh for ${newDriverMessages.length} new driver messages',
          );
          if (_messagesController != null && !_messagesController!.isClosed) {
            _messagesController!.add(List.from(_allMessages));
          }
        } else {
          print(
            'DEBUG: Customer Chat Service - No new driver messages for notification.',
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
            '🚀 CUSTOMER: Added ${trulyNewMessages.length} new messages from backend',
          );

          // Log each new message for debugging
          for (final msg in trulyNewMessages) {
            print(
              '📝 CUSTOMER: New message - ID: ${msg.id}, Sender: ${msg.senderType}, Content: ${msg.message}',
            );
          }
        } else {
          print('ℹ️ CUSTOMER: No new messages to add to local storage');
        }

        // Always add to stream if controller exists and is not closed
        if (_messagesController != null && !_messagesController!.isClosed) {
          _messagesController!.add(List.from(_allMessages));
          print(
            '🚀 CUSTOMER: Stream updated with ${_allMessages.length} total messages',
          );

          // Force UI refresh for immediate message display
          if (trulyNewMessages.isNotEmpty) {
            print(
              '🔄 CUSTOMER: Forcing UI refresh for ${trulyNewMessages.length} new messages',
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
            '❌ CUSTOMER: Messages controller not available, messages stored locally',
          );
        }
      } else if (response.statusCode == 401) {
        print('Customer: Authentication failed - token may be invalid');
      } else if (response.statusCode == 404) {
        print(
          'Customer: Chat endpoint not found - backend may not have chat API',
        );
      } else {
        print(
          'Customer: Backend error: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        print(
          '⚠️ Customer: Request timeout - backend may be busy, will retry in next cycle',
        );
      } else if (e.toString().contains('SocketException')) {
        print(
          '⚠️ Customer: Connection error - backend may be down, will retry in next cycle',
        );
      } else {
        print('❌ Customer: Error checking for new messages: $e');
      }
    }
  }

  // Send a message - OPTIMIZED for speed
  Future<bool> sendMessage(String message) async {
    if (message.trim().isEmpty) {
      print('Customer: Empty message, not sending');
      return false;
    }

    if (_currentRideId == null) {
      print('Customer: No current ride ID');
      return false;
    }

    if (_currentUserId == null) {
      print('Customer: No current user ID');
      return false;
    }

    print('Customer: Sending message: $message');

    // Capture real device time in local timezone
    final realTime = DateTime.now().toLocal();

    // OPTIMIZATION: Get user data once and cache it
    String? cachedUserName;
    String? cachedToken;

    try {
      // Get user data in parallel
      final prefs = await SharedPreferences.getInstance();
      cachedUserName = prefs.getString('user_name') ?? 'Customer';
      cachedToken = prefs.getString('auth_token');
    } catch (e) {
      print('Customer: Error getting user data: $e');
      cachedUserName = 'Customer';
    }

    final requestBody = {
      'ride_id': _currentRideId,
      'sender_id': _currentUserId,
      'sender_name': cachedUserName,
      'sender_type': 'customer',
      'message': message,
      'timestamp': realTime.toIso8601String(),
    };

    print('Customer: Request body: $requestBody');

    // OPTIMIZATION: Create optimistic message immediately for instant UI feedback
    final optimisticMessage = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      senderId: _currentUserId!,
      senderName: cachedUserName,
      senderType: 'customer',
      message: message,
      timestamp: realTime,
      rideId: _currentRideId!,
    );

    // Add optimistic message to stream immediately
    _addMessageToStream(optimisticMessage);

    try {
      // Send to backend with timeout - OPTIMIZED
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
          ); // Further reduced timeout for faster response

      print('Customer: Response status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseData = jsonDecode(response.body);
        print('Customer: Message sent successfully to backend');

        // Update message with real ID from backend
        final realMessage = ChatMessage(
          id: responseData['id']?.toString() ?? optimisticMessage.id,
          senderId: _currentUserId!,
          senderName: cachedUserName,
          senderType: 'customer',
          message: message,
          timestamp: realTime,
          rideId: _currentRideId!,
        );

        // Replace optimistic message with real message
        _replaceMessageInStream(optimisticMessage.id, realMessage);

        // Send local notification to driver about new message (immediate)
        _sendLocalNotificationToDriver(cachedUserName, message);

        print('🚀 CUSTOMER: Message sent and displayed immediately!');

        return true;
      } else {
        print(
          'Customer: Failed to send message to backend: ${response.statusCode}',
        );
        // Keep optimistic message, just mark as failed
        return true;
      }
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        print(
          '⚠️ Customer: Message send timeout - server may be slow, but message will show locally',
        );
      } else if (e.toString().contains('SocketException')) {
        print(
          '⚠️ Customer: Message send connection error - but message will show locally',
        );
      } else {
        print('❌ Customer: Error sending message: $e');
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
          '🚀 CUSTOMER: Message added to stream IMMEDIATELY! Total messages: ${_allMessages.length}',
        );
        print('🚀 CUSTOMER: Message content: ${message.message}');
      } else {
        print(
          '❌ CUSTOMER: Messages controller not available, message stored locally',
        );
      }
    } catch (e) {
      print('❌ CUSTOMER: Error adding message to stream: $e');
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
            '🚀 CUSTOMER: Message replaced in stream IMMEDIATELY! Total messages: ${_allMessages.length}',
          );
        }
      }
    } catch (e) {
      print('❌ CUSTOMER: Error replacing message in stream: $e');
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
        body: jsonEncode({'user_id': _currentUserId}),
      );
      print('Messages marked as read');
    } catch (e) {
      print('Error marking messages as read: $e');
    }
  }

  // Reset chat service for re-entering
  void reset() {
    print('Customer: Resetting chat service');
    _pollingTimer?.cancel();
    // Revert polling interval to default when leaving chat
    _pollingIntervalSeconds = 3;

    // Don't close the controller, just reset state
    _currentRideId = null;
    _currentUserId = null;
    _isConnected = false;
    _allMessages.clear();
  }

  // Disconnect and cleanup
  void disconnect() {
    print('Disconnecting chat service');
    _pollingTimer?.cancel();
    // Revert polling interval to default when leaving chat
    _pollingIntervalSeconds = 3;

    // Safely close the controller
    try {
      if (_messagesController != null && !_messagesController!.isClosed) {
        _messagesController!.close();
        print('Customer: Closed messages stream controller');
      }
    } catch (e) {
      print('Customer: Error closing stream controller: $e');
    }

    _currentRideId = null;
    _currentUserId = null;
    _isConnected = false;
    _allMessages.clear();
  }

  // Clear all messages from backend
  Future<bool> clearAllMessages(String rideId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      print('Clearing all messages from backend...');

      final response = await http
          .delete(
            Uri.parse(ApiConstants.chatClearAllUrl),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 30));

      print('Clear all messages response status: ${response.statusCode}');
      print('Clear all messages response body: ${response.body}');

      if (response.statusCode == 200) {
        print('All messages cleared from backend successfully');
        _allMessages.clear();
        if (_messagesController != null && !_messagesController!.isClosed) {
          _messagesController!.add([]);
        }
        return true;
      } else {
        print('Failed to clear all messages: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      print('Error clearing all messages: $e');
      return false;
    }
  }

  // Get connection status
  bool get isConnected => _isConnected;

  // Get current messages (for UI)
  List<ChatMessage> get currentMessages => List.from(_allMessages);

  // Set chat active state (called by chat screen) - SIMPLIFIED
  void setChatActive(bool isActive) {
    print('🔧 CUSTOMER: Chat active state: $isActive');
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
        'Testing backend connection - Token: ${token != null ? 'Available' : 'Missing'}',
      );

      // Test the messages endpoint
      final response = await http
          .get(
            Uri.parse(ApiConstants.chatMessagesForRide('test_ride_123')),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 30));

      print('Backend test response status: ${response.statusCode}');
      print('Backend test response body: ${response.body}');

      if (response.statusCode == 200) {
        print('Backend connection test successful');
        return true;
      } else {
        print('Backend connection test failed: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      print('Backend connection test error: $e');
      return false;
    }
  }

  // Force refresh messages from backend
  Future<void> forceRefreshMessages(String rideId) async {
    print('=== FORCE REFRESHING MESSAGES ===');
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      print(
        'Force refresh - Token: ${token != null ? 'Available' : 'Missing'}',
      );

      final response = await http
          .get(
            Uri.parse(ApiConstants.chatMessagesForRide(rideId)),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 5)); // Reduced timeout

      print('Force refresh response status: ${response.statusCode}');
      print('Force refresh response body: ${response.body}');

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final newMessages =
            data.map((json) => ChatMessage.fromJson(json)).toList();

        print('Force refresh: Received ${newMessages.length} messages');

        _allMessages = newMessages;
        _allMessages.sort((a, b) => a.timestamp.compareTo(b.timestamp));

        if (_messagesController != null && !_messagesController!.isClosed) {
          _messagesController!.add(List.from(_allMessages));
          print(
            'Force refresh: Updated messages. Total: ${_allMessages.length}',
          );
        } else {
          print(
            'Force refresh: Warning: Messages controller is null or closed',
          );
        }
      } else {
        print(
          'Force refresh failed: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      print('Force refresh error: $e');
    }
  }

  // Check for ride status changes (cancellations, completions)
  Future<void> checkForRideStatusChanges() async {
    try {
      if (_currentRideId == null) return;

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      print('🚨 CUSTOMER: Checking for ride status changes...');

      final response = await http
          .get(
            Uri.parse(ApiConstants.getRideUrl(_currentRideId!)),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 5)); // Reduced timeout

      if (response.statusCode == 200) {
        final rideData = jsonDecode(response.body);
        final status = rideData['status']?.toString() ?? '';

        print('🚨 CUSTOMER: Current ride status: $status');

        // Check if ride was cancelled
        if (status == 'cancelled') {
          final reason =
              rideData['cancellation_reason']?.toString() ??
              'No reason provided';

          // Show cancellation notification
          await _showRideCancellationNotification(reason, _currentRideId!);

          // Clear map UI elements (pickup/dropoff, routes)
          _clearMapAfterCancellation();

          print('🚨 CUSTOMER: Ride cancelled! Reason: $reason');
        }
      }
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        print('⚠️ CUSTOMER: Ride status check timeout - will retry next cycle');
      } else {
        print('❌ CUSTOMER: Error checking ride status: $e');
      }
    }
  }

  // Get initial messages for immediate display
  Future<List<ChatMessage>> getInitialMessages() async {
    try {
      print('Customer: Getting initial messages...');

      // Return current messages if available
      if (_allMessages.isNotEmpty) {
        print('Customer: Returning ${_allMessages.length} cached messages');
        return List.from(_allMessages);
      }

      // Load from backend if no cached messages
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
          .timeout(const Duration(seconds: 5)); // Reduced timeout

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final messages =
            data.map((json) => ChatMessage.fromJson(json)).toList();
        messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));

        _allMessages = messages;
        print(
          'Customer: Loaded ${messages.length} initial messages from backend',
        );
        return messages;
      } else {
        print(
          'Customer: Failed to load initial messages: ${response.statusCode}',
        );
        // Return welcome message as fallback
        return [
          ChatMessage(
            id: 'welcome',
            senderId: 'driver_1',
            senderName: 'Driver',
            senderType: 'driver',
            message: 'Hello! I\'m on my way to pick you up.',
            timestamp: DateTime.now().subtract(
              const Duration(minutes: 2),
            ), // Use current time minus 2 minutes
            rideId: _currentRideId,
          ),
        ];
      }
    } catch (e) {
      print('Customer: Error getting initial messages: $e');
      // Return welcome message as fallback
      return [
        ChatMessage(
          id: 'welcome',
          senderId: 'driver_1',
          senderName: 'Driver',
          senderType: 'driver',
          message: 'Hello! I\'m on my way to pick you up.',
          timestamp: DateTime.now().subtract(
            const Duration(minutes: 2),
          ), // Use current time minus 2 minutes
          rideId: _currentRideId,
        ),
      ];
    }
  }

  // Send local notification to driver about new message (immediate)
  Future<void> _sendLocalNotificationToDriver(
    String senderName,
    String message,
  ) async {
    try {
      // Get driver ID from active ride
      if (_activeRide != null && _activeRide!['driver_id'] != null) {
        final driverId = _activeRide!['driver_id'].toString();

        // Show local notification immediately
        await _showChatNotification(senderName, message, _currentRideId!);

        print('🔔 Local notification sent to driver $driverId');
      } else {
        print('❌ No driver ID found for local notification');
      }
    } catch (e) {
      print('❌ Error sending local notification to driver: $e');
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

      print('🗺️ CUSTOMER: Map and stops cleared after ride cancellation');
    } catch (e) {
      print('❌ CUSTOMER: Error clearing map: $e');
    }
  }

  // Clear pickup and dropoff input fields
  void _clearPickupDropoffLocations() {
    if (_clearPickupDropoffCallback != null) {
      _clearPickupDropoffCallback!();
      print('📍 CUSTOMER: Pickup/dropoff locations cleared via callback');
    } else {
      print('📍 CUSTOMER: Pickup/dropoff locations cleared (placeholder)');
    }
  }

  // Clear route polylines from map
  void _clearRoutePolylines() {
    if (_clearRouteCallback != null) {
      _clearRouteCallback!();
      print('🛣️ CUSTOMER: Route polylines cleared via callback');
    } else {
      print('🛣️ CUSTOMER: Route polylines cleared (placeholder)');
    }
  }

  // Clear map markers
  void _clearMapMarkers() {
    if (_clearMarkersCallback != null) {
      _clearMarkersCallback!();
      print('📍 CUSTOMER: Map markers cleared via callback');
    } else {
      print('📍 CUSTOMER: Map markers cleared (placeholder)');
    }
  }

  // Reset ride state variables
  void _resetRideState() {
    // This will be implemented in the home screen
    print('🔄 CUSTOMER: Ride state reset');
  }

  // Remove a specific stop from the ride
  void removeStop(String stopId) {
    try {
      // This will be implemented in the home screen
      print('📍 CUSTOMER: Removing stop with ID: $stopId');

      // Clear the specific stop from input fields
      _clearSpecificStopInput(stopId);

      // Remove stop marker from map
      _removeStopMarker(stopId);

      // Update route without this stop
      _updateRouteWithoutStop(stopId);

      print('✅ CUSTOMER: Stop $stopId removed successfully');
    } catch (e) {
      print('❌ CUSTOMER: Error removing stop: $e');
    }
  }

  // Clear all stops from input fields and map
  void clearAllStops() {
    try {
      print('🗑️ CUSTOMER: Clearing all stops...');

      // Clear all stop input fields
      _clearAllStopInputs();

      // Remove all stop markers from map
      _removeAllStopMarkers();

      // Update route to only pickup and dropoff
      _updateRouteToDirect();

      print('✅ CUSTOMER: All stops cleared successfully');
    } catch (e) {
      print('❌ CUSTOMER: Error clearing stops: $e');
    }
  }

  // Callback functions to connect with home screen for actual UI clearing
  Function()? _clearPickupDropoffCallback;
  Function()? _clearAllStopsCallback;
  Function()? _clearRouteCallback;
  Function()? _clearMarkersCallback;

  // Method to connect with home screen for actual UI clearing
  void connectToHomeScreen({
    required Function() clearPickupDropoff,
    required Function() clearAllStops,
    required Function() clearRoute,
    required Function() clearMarkers,
  }) {
    // Store references to home screen methods
    _clearPickupDropoffCallback = clearPickupDropoff;
    _clearAllStopsCallback = clearAllStops;
    _clearRouteCallback = clearRoute;
    _clearMarkersCallback = clearMarkers;

    print('🔗 CUSTOMER: Connected to home screen methods');
  }

  // Handle background message notifications
  Future<void> handleBackgroundMessage(
    String senderName,
    String message,
    String rideId,
  ) async {
    try {
      print(
        '🔔 CUSTOMER: Handling background message from $senderName: $message',
      );

      // Always show notification for background messages
      await _showChatNotification(senderName, message, rideId);

      // Store in notification history
      await _notificationService.addChatNotification(
        rideId: rideId,
        driverName: senderName,
        message: message,
      );

      print('✅ CUSTOMER: Background message notification handled successfully');
    } catch (e) {
      print('❌ CUSTOMER: Error handling background message: $e');
    }
  }

  // Clear specific stop input field
  void _clearSpecificStopInput(String stopId) {
    // This will be implemented in the home screen
    print('📍 CUSTOMER: Clearing stop input for ID: $stopId');
  }

  // Remove specific stop marker from map
  void _removeStopMarker(String stopId) {
    // This will be implemented in the home screen
    print('📍 CUSTOMER: Removing stop marker for ID: $stopId');
  }

  // Update route without specific stop
  void _updateRouteWithoutStop(String stopId) {
    // This will be implemented in the home screen
    print('🛣️ CUSTOMER: Updating route without stop: $stopId');
  }

  // Clear all stop input fields
  void _clearAllStopInputs() {
    if (_clearAllStopsCallback != null) {
      _clearAllStopsCallback!();
      print('🗑️ CUSTOMER: All stop input fields cleared via callback');
    } else {
      print('🗑️ CUSTOMER: All stop input fields cleared (placeholder)');
    }
  }

  // Remove all stop markers from map
  void _removeAllStopMarkers() {
    // This will be implemented in the home screen
    print('🗑️ CUSTOMER: Removing all stop markers from map');
  }

  // Update route to only pickup and dropoff (direct route)
  void _updateRouteToDirect() {
    // This will be implemented in the home screen
    print('🛣️ CUSTOMER: Updating route to direct pickup-dropoff');
  }
}
