import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/chat_message.dart';
import '../services/chat_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ChatScreen extends StatefulWidget {
  final String rideId;
  final String driverName;
  final String driverId;

  const ChatScreen({
    Key? key,
    required this.rideId,
    required this.driverName,
    required this.driverId,
  }) : super(key: key);

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ChatService _chatService = ChatService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  List<ChatMessage> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  bool _isConnected = false;
  String? _currentUserId;
  String? _currentUserName;

  @override
  void initState() {
    super.initState();
    _initializeChat();
    // Set chat as active
    _chatService.setChatActive(true);
    print(
      'DEBUG: Customer Chat Screen - initState: Chat initialized with simple polling',
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    // Set chat as inactive
    _chatService.setChatActive(false);
    print('DEBUG: Customer Chat Screen - dispose: Chat disposed');
    super.dispose();
  }

  Future<void> _initializeChat() async {
    try {
      // OPTIMIZATION 1: Get user info in parallel with other operations
      final prefs = await SharedPreferences.getInstance();
      _currentUserId =
          prefs.getString('user_id') ??
          prefs.getString('customer_id') ??
          prefs.getString('id') ??
          'customer_${DateTime.now().millisecondsSinceEpoch}';
      _currentUserName = prefs.getString('user_name') ?? 'Customer';

      print('Initializing chat for ride: ${widget.rideId}');
      print('Current user ID: $_currentUserId');
      print('Current user name: $_currentUserName');

      // OPTIMIZATION 2: Initialize chat service immediately (non-blocking)
      _chatService.initializeChat(widget.rideId, _currentUserId ?? '');

      // OPTIMIZATION 3: Set up stream listener immediately
      _chatService.messagesStream.listen(
        (messages) {
          print('Received ${messages.length} messages');
          setState(() {
            _messages = messages;
            _isConnected = _chatService.isConnected;
            _isLoading = false; // Stop loading when first messages arrive
          });

          // Scroll to bottom when new message arrives
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients) {
              _scrollController.animateTo(
                _scrollController.position.maxScrollExtent,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            }
          });
        },
        onError: (error) {
          print('Error in messages stream: $error');
          setState(() {
            _isLoading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error loading messages: $error')),
          );
        },
      );

      // OPTIMIZATION 4: Load initial messages in background
      _loadInitialMessages();

      // OPTIMIZATION 5: Mark messages as read in background (non-blocking)
      _chatService.markMessagesAsRead(widget.rideId);
    } catch (e) {
      print('Error initializing chat: $e');
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error initializing chat: $e')));
    }
  }

  Future<void> _loadInitialMessages() async {
    try {
      print('Loading initial messages for customer...');

      // OPTIMIZATION: Get messages from chat service (non-blocking)
      final messages = await _chatService.getInitialMessages();

      // Only update if we haven't received messages from stream yet
      if (_messages.isEmpty) {
        setState(() {
          _messages = messages;
          _isLoading = false;
          _isConnected = _chatService.isConnected;
        });
      }

      print('Customer loaded ${messages.length} initial messages');
    } catch (e) {
      print('Error loading initial messages: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _sendMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;

    setState(() {
      _isSending = true;
    });

    try {
      print('=== SENDING MESSAGE ===');
      print('Message: $message');
      print('User ID: $_currentUserId');
      print('User Name: $_currentUserName');
      print('Ride ID: ${widget.rideId}');

      final success = await _chatService.sendMessage(message);

      if (success) {
        _messageController.clear();

        // OPTIMIZATION: Don't refresh messages since we use optimistic updates
        // The message is already shown immediately

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Message sent successfully!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Failed to send message. Please try again.'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      print('Error sending message: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Error: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    } finally {
      setState(() {
        _isSending = false;
      });
    }
  }

  Widget _buildMessageBubble(ChatMessage message) {
    final isMe = message.senderType == 'customer';
    final isDriver = message.senderType == 'driver';

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: Colors.blue,
              child: Text(
                isDriver
                    ? 'D'
                    : message.senderName.isNotEmpty
                    ? message.senderName[0].toUpperCase()
                    : '?',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isMe ? Colors.blue : Colors.grey[200],
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isMe) ...[
                    Text(
                      message.senderName,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isDriver ? Colors.blue : Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    message.message,
                    style: TextStyle(
                      color: isMe ? Colors.white : Colors.black87,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _formatTime(message.timestamp),
            style: TextStyle(fontSize: 11, color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime timestamp) {
    // Always show time in HH:MM format for real-time chat
    final formattedTime =
        '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
    print('_formatTime - Input timestamp: $timestamp');
    print('_formatTime - Formatted time: $formattedTime');
    print('_formatTime - Current time: ${DateTime.now()}');
    return formattedTime;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Chat with ${widget.driverName}'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          // Debug button for testing
          IconButton(
            icon: const Icon(Icons.bug_report),
            onPressed: () {
              _showDebugInfo();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Connection status indicator
          if (_isLoading)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              color: Colors.orange,
              child: const Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Connecting to chat...',
                    style: TextStyle(color: Colors.white),
                  ),
                ],
              ),
            )
          else if (_isConnected)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              color: Colors.green,
              child: const Row(
                children: [
                  Icon(Icons.wifi, color: Colors.white, size: 16),
                  SizedBox(width: 8),
                  Text(
                    'Real-time chat active',
                    style: TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),

          // Messages list
          Expanded(
            child:
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _messages.isEmpty
                    ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 64,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No messages yet',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.grey[600],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Start a conversation with your driver',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[500],
                            ),
                          ),
                        ],
                      ),
                    )
                    : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        return _buildMessageBubble(_messages[index]);
                      },
                    ),
          ),

          // Message input
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.2),
                  spreadRadius: 1,
                  blurRadius: 3,
                  offset: const Offset(0, -1),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: TextField(
                      controller: _messageController,
                      focusNode: _focusNode,
                      decoration: const InputDecoration(
                        hintText: 'Type a message...',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      maxLines: null,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: IconButton(
                    icon:
                        _isSending
                            ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                            : const Icon(Icons.send, color: Colors.white),
                    onPressed: _isSending ? null : _sendMessage,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showDebugInfo() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Chat Debug Info'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ride ID: ${widget.rideId}'),
                Text('Driver ID: ${widget.driverId}'),
                Text('Driver Name: ${widget.driverName}'),
                Text('User ID: $_currentUserId'),
                Text('User Name: $_currentUserName'),
                Text('Messages Count: ${_messages.length}'),
                Text('Is Loading: $_isLoading'),
                Text('Is Sending: $_isSending'),
                Text('Connected: $_isConnected'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _testSendMessage();
                },
                child: const Text('Test Send'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _testSimpleMessage();
                },
                child: const Text('Simple Test'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _testBackendConnection();
                },
                child: const Text('Test Backend'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _testLiveChat();
                },
                child: const Text('Test Live Chat'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _clearLocalMessages();
                },
                child: const Text('Clear Messages'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _testCompleteChatFlow();
                },
                child: const Text('Test Complete Flow'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _testSameRideId();
                },
                child: const Text('Test Same Ride ID'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _forceRefreshMessages();
                },
                child: const Text('Force Refresh Messages'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _testMessageSending();
                },
                child: const Text('Test Message Sending'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _clearAllMessages();
                },
                child: const Text('Clear All Messages'),
              ),
            ],
          ),
    );
  }

  void _testSendMessage() async {
    final testMessage = 'Test message at ${DateTime.now().toString()}';
    _messageController.text = testMessage;
    await _sendMessage();
  }

  void _testSimpleMessage() async {
    print('=== SIMPLE TEST ===');
    try {
      final success = await _chatService.sendMessage(
        'Hello driver! This is a test message from customer.',
      );
      print('Simple test result: $success');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Simple test result: $success'),
          backgroundColor: success ? Colors.green : Colors.red,
        ),
      );
    } catch (e) {
      print('Simple test error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Simple test error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _testBackendConnection() async {
    print('=== TESTING BACKEND CONNECTION ===');
    try {
      final success = await _chatService.testBackendConnection();
      print('Backend connection test result: $success');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Backend connection test result: $success'),
          backgroundColor: success ? Colors.green : Colors.red,
        ),
      );
    } catch (e) {
      print('Backend connection test error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Backend connection test error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _testLiveChat() async {
    print('=== TESTING LIVE CHAT ===');
    try {
      // Get real phone time
      final realTime = DateTime.now();
      final timeString =
          '${realTime.hour.toString().padLeft(2, '0')}:${realTime.minute.toString().padLeft(2, '0')}';

      // Send a test message
      final success = await _chatService.sendMessage(
        '🚗 Live chat test message from customer at $timeString',
      );

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '✅ Test message sent! Check driver app for real-time updates.',
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 5),
          ),
        );

        // Force a check for new messages after 1 second
        Future.delayed(const Duration(seconds: 1), () {
          _chatService.checkForNewMessages();
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Failed to send test message'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Live chat test error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Live chat test error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _clearLocalMessages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'chat_messages_${widget.rideId}';
      await prefs.remove(key);

      setState(() {
        _messages = [];
        _isConnected = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Local messages cleared'),
          backgroundColor: Colors.blue,
        ),
      );
    } catch (e) {
      print('Error clearing messages: $e');
    }
  }

  void _testCompleteChatFlow() async {
    print('=== TESTING COMPLETE CHAT FLOW ===');
    try {
      // Get real phone time
      final realTime = DateTime.now();
      final timeString =
          '${realTime.hour.toString().padLeft(2, '0')}:${realTime.minute.toString().padLeft(2, '0')}';

      // Step 1: Send a test message
      print('Step 1: Sending test message...');
      final success = await _chatService.sendMessage(
        '🧪 Complete flow test message at $timeString',
      );

      if (success) {
        print('✅ Message sent successfully');

        // Step 2: Wait and check for new messages
        print('Step 2: Waiting 3 seconds and checking for new messages...');
        await Future.delayed(const Duration(seconds: 3));

        // Step 3: Force check for new messages
        print('Step 3: Forcing check for new messages...');
        await _chatService.checkForNewMessages();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '✅ Complete flow test completed! Check console for details.',
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 5),
          ),
        );
      } else {
        print('❌ Failed to send message');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Failed to send test message'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Complete flow test error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Complete flow test error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _testSameRideId() async {
    print('=== TESTING SAME RIDE ID ===');
    try {
      // Get real phone time
      final realTime = DateTime.now();
      final timeString =
          '${realTime.hour.toString().padLeft(2, '0')}:${realTime.minute.toString().padLeft(2, '0')}';

      // Get current ride ID
      final currentRideId =
          widget.rideId.isEmpty ? 'test_ride_123' : widget.rideId;
      print('Customer using ride ID: $currentRideId');

      // Send a test message with the ride ID in the message
      final testMessage = '🧪 Testing ride ID: $currentRideId at $timeString';

      final success = await _chatService.sendMessage(testMessage);

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Test message sent with ride ID: $currentRideId'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 5),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Failed to send test message'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Same ride ID test error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Same ride ID test error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _forceRefreshMessages() async {
    print('=== FORCE REFRESH MESSAGES ===');
    try {
      await _chatService.forceRefreshMessages(widget.rideId);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Messages force refreshed!'),
          backgroundColor: Colors.blue,
        ),
      );
    } catch (e) {
      print('Error force refreshing messages: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error force refreshing messages: $e')),
      );
    }
  }

  void _testMessageSending() async {
    print('=== TESTING MESSAGE SENDING ===');
    try {
      final realTime = DateTime.now();
      final timeString =
          '${realTime.hour.toString().padLeft(2, '0')}:${realTime.minute.toString().padLeft(2, '0')}';

      final success = await _chatService.sendMessage(
        '🧪 Testing message sending at $timeString',
      );

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '✅ Test message sending successful! Check console for details.',
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 5),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Failed to send test message'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Message sending test error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Message sending test error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _clearAllMessages() async {
    print('=== CLEARING ALL MESSAGES ===');
    try {
      final success = await _chatService.clearAllMessages(widget.rideId);
      print('Clear all messages result: $success');

      if (success) {
        setState(() {
          _messages = [];
          _isConnected = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All messages cleared from backend!'),
            backgroundColor: Colors.red,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to clear all messages from backend.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Error clearing all messages: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error clearing all messages: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
