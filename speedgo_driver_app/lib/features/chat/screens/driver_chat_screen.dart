import 'package:flutter/material.dart';
import '../../../services/chat_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DriverChatScreen extends StatefulWidget {
  final String rideId;
  final String customerName;
  final String customerId;

  const DriverChatScreen({
    Key? key,
    required this.rideId,
    required this.customerName,
    required this.customerId,
  }) : super(key: key);

  @override
  State<DriverChatScreen> createState() => _DriverChatScreenState();
}

class _DriverChatScreenState extends State<DriverChatScreen> {
  final ChatService _chatService = ChatService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  List<ChatMessage> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  bool _isConnected = false;
  String? _currentDriverId;
  String? _currentDriverName;

  @override
  void initState() {
    super.initState();
    _initializeChat();
    // Set chat as active
    _chatService.setChatActive(true);
    print(
      'DEBUG: Driver Chat Screen - initState: Chat initialized with simple polling',
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    // Set chat as inactive
    _chatService.setChatActive(false);
    print('DEBUG: Driver Chat Screen - dispose: Chat disposed');
    super.dispose();
  }

  Future<void> _initializeChat() async {
    try {
      // Get current driver info from shared preferences
      final prefs = await SharedPreferences.getInstance();
      _currentDriverId = prefs.getString('driver_id');
      _currentDriverName = prefs.getString('driver_name') ?? 'Driver';

      print('Initializing driver chat for ride: ${widget.rideId}');
      print('Current driver ID: $_currentDriverId');
      print('Current driver name: $_currentDriverName');

      if (_currentDriverId != null) {
        // Initialize chat service (now loads data in background)
        await _chatService.initializeChat(widget.rideId, _currentDriverId!);

        // Show chat UI immediately
        setState(() {
          _isLoading = false;
          _isConnected = _chatService.isConnected;
        });

        // Get initial messages from chat service
        setState(() {
          _messages = _chatService.currentMessages;
        });

        // Listen to messages stream for updates
        _chatService.messagesStream.listen(
          (messages) {
            print('Driver received ${messages.length} messages');
            setState(() {
              _messages = messages;
              _isConnected = _chatService.isConnected;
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
            print('Driver: Error in messages stream: $error');
            setState(() {
              _isLoading = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error loading messages: $error')),
            );
          },
        );

        // Mark messages as read
        await _chatService.markMessagesAsRead(widget.rideId);
      } else {
        print('No driver ID found in shared preferences');
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Driver not authenticated. Please login again.'),
          ),
        );
      }
    } catch (e) {
      print('Error initializing driver chat: $e');
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error initializing chat: $e')));
    }
  }

  // REMOVED: _loadInitialMessages and _forceReloadMessages - Chat service now handles message loading automatically

  Future<void> _sendMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;

    setState(() {
      _isSending = true;
    });

    try {
      print('=== DRIVER SENDING MESSAGE ===');
      print('Message: $message');
      print('Driver ID: $_currentDriverId');
      print('Driver Name: $_currentDriverName');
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
    final isMe = message.senderType == 'driver';
    final isCustomer = message.senderType == 'customer';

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
              backgroundColor: Colors.green,
              child: Text(
                isCustomer
                    ? 'C'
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
                        color: isCustomer ? Colors.green : Colors.grey[600],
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
    return '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.customerName,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              'Active Ride',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[300],
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.phone),
            onPressed: () {
              // TODO: Implement call customer functionality
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Calling customer...')),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _chatService.initializeChat(
                widget.rideId,
                _currentDriverId ?? '',
              );
            },
          ),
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
                              fontSize: 16,
                              color: Colors.grey[600],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Start a conversation with your customer',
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
                      padding: const EdgeInsets.only(top: 8, bottom: 8),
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
            title: const Text('Driver Chat Debug Info'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ride ID: ${widget.rideId}'),
                Text('Customer Name: ${widget.customerName}'),
                Text('Customer ID: ${widget.customerId}'),
                Text('Driver ID: $_currentDriverId'),
                Text('Driver Name: $_currentDriverName'),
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
            ],
          ),
    );
  }

  void _testSendMessage() async {
    final testMessage =
        'Test message from driver at ${DateTime.now().toString()}';
    _messageController.text = testMessage;
    await _sendMessage();
  }

  void _testBackendConnection() async {
    print('=== DRIVER TESTING BACKEND CONNECTION ===');
    try {
      final success = await _chatService.testBackendConnection();
      print('Driver backend connection test result: $success');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Backend connection test result: $success'),
          backgroundColor: success ? Colors.green : Colors.red,
        ),
      );
    } catch (e) {
      print('Driver backend connection test error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Backend connection test error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _testLiveChat() async {
    print('=== DRIVER TESTING LIVE CHAT ===');
    try {
      // Send a test message
      final success = await _chatService.sendMessage(
        '🚗 Live chat test message from driver at ${DateTime.now().toString()}',
      );

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '✅ Test message sent! Check customer app for real-time updates.',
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
      print('Driver live chat test error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Live chat test error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _testCompleteChatFlow() async {
    print('=== DRIVER TESTING COMPLETE CHAT FLOW ===');
    try {
      // Get real phone time
      final realTime = DateTime.now();
      final timeString =
          '${realTime.hour.toString().padLeft(2, '0')}:${realTime.minute.toString().padLeft(2, '0')}';

      // 1. Initialize chat
      await _chatService.initializeChat(widget.rideId, _currentDriverId!);
      print('Chat initialized successfully.');

      // 2. Listen for messages
      _chatService.messagesStream.listen(
        (messages) {
          print(
            'Driver received ${messages.length} messages during flow test.',
          );
          setState(() {
            _messages = messages;
            _isLoading = false;
            _isConnected = _chatService.isConnected;
          });
        },
        onError: (error) {
          print('Driver: Error in messages stream during flow test: $error');
          setState(() {
            _isLoading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error loading messages during flow test: $error'),
            ),
          );
        },
      );

      // 3. Mark messages as read
      await _chatService.markMessagesAsRead(widget.rideId);
      print('Messages marked as read.');

      // 4. Send a test message
      final testMessage =
          '🚗 Complete chat flow test message from driver at $timeString';
      _messageController.text = testMessage;
      await _sendMessage();
      print('Test message sent successfully.');

      // 5. Wait for a few seconds to allow messages to arrive
      await Future.delayed(const Duration(seconds: 3));
      print('Flow test complete. Check messages.');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '✅ Complete chat flow test successful! Check messages.',
          ),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 5),
        ),
      );
    } catch (e) {
      print('Driver complete chat flow test error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Complete chat flow test error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _testSameRideId() async {
    print('=== DRIVER TESTING SAME RIDE ID ===');
    try {
      // Get real phone time
      final realTime = DateTime.now();
      final timeString =
          '${realTime.hour.toString().padLeft(2, '0')}:${realTime.minute.toString().padLeft(2, '0')}';

      final rideId = widget.rideId;
      final driverId = _currentDriverId;

      if (rideId.isEmpty || driverId == null || driverId.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ride ID or Driver ID is empty. Cannot test.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      await _chatService.initializeChat(rideId, driverId);
      print('Chat initialized successfully with the same ride ID.');

      _chatService.messagesStream.listen(
        (messages) {
          print(
            'Driver received ${messages.length} messages during same ride ID test.',
          );
          setState(() {
            _messages = messages;
            _isLoading = false;
            _isConnected = _chatService.isConnected;
          });
        },
        onError: (error) {
          print(
            'Driver: Error in messages stream during same ride ID test: $error',
          );
          setState(() {
            _isLoading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error loading messages during same ride ID test: $error',
              ),
            ),
          );
        },
      );

      await _chatService.markMessagesAsRead(rideId);
      print('Messages marked as read for the same ride ID.');

      final testMessage =
          '🚗 Same ride ID test message from driver at $timeString';
      _messageController.text = testMessage;
      await _sendMessage();
      print('Test message sent successfully for the same ride ID.');

      await Future.delayed(const Duration(seconds: 3));
      print('Same ride ID test complete. Check messages.');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Same ride ID test successful! Check messages.'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 5),
        ),
      );
    } catch (e) {
      print('Driver same ride ID test error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Same ride ID test error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
