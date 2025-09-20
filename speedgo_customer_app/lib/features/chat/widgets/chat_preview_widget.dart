import 'package:flutter/material.dart';
import '../models/chat_message.dart';
import '../services/chat_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class ChatPreviewWidget extends StatefulWidget {
  final String rideId;
  final String driverName;
  final VoidCallback onTap;

  const ChatPreviewWidget({
    Key? key,
    required this.rideId,
    required this.driverName,
    required this.onTap,
  }) : super(key: key);

  @override
  State<ChatPreviewWidget> createState() => _ChatPreviewWidgetState();
}

class _ChatPreviewWidgetState extends State<ChatPreviewWidget> {
  final ChatService _chatService = ChatService();
  List<ChatMessage> _recentMessages = [];
  int _unreadCount = 0;
  bool _isLoading = true;
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _loadChatPreview();
  }

  Future<void> _loadChatPreview() async {
    try {
      print('Loading chat preview for ride: ${widget.rideId}');

      // Get current user ID
      final prefs = await SharedPreferences.getInstance();
      _currentUserId =
          prefs.getString('user_id') ??
          prefs.getString('customer_id') ??
          prefs.getString('id') ??
          'customer_${DateTime.now().millisecondsSinceEpoch}';

      // Initialize chat service
      await _chatService.initializeChat(widget.rideId, _currentUserId!);

      // Listen to messages stream
      _chatService.messagesStream.listen(
        (messages) {
          print('Received ${messages.length} messages for preview');
          setState(() {
            _recentMessages = messages.take(3).toList();
            _unreadCount = 0; // For now, we'll show 0 unread
            _isLoading = false;
          });
        },
        onError: (error) {
          print('Error in chat preview stream: $error');
          setState(() {
            _isLoading = false;
          });
        },
      );

      // Load from local storage as fallback
      await _loadFromLocalStorage();
    } catch (e) {
      print('Error loading chat preview: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadFromLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'chat_messages_${widget.rideId}';
      final savedJson = prefs.getString(key);

      if (savedJson != null && savedJson.isNotEmpty) {
        final savedMessages = List<Map<String, dynamic>>.from(
          jsonDecode(savedJson).map((m) => m as Map<String, dynamic>),
        );

        final messages =
            savedMessages.map((json) => ChatMessage.fromJson(json)).toList();

        messages.sort(
          (a, b) => b.timestamp.compareTo(a.timestamp),
        ); // Most recent first

        setState(() {
          _recentMessages = messages.take(3).toList();
          _unreadCount = 0;
          _isLoading = false;
        });

        print('Loaded ${_recentMessages.length} messages from local storage');
      } else {
        // Add a welcome message if no messages exist
        setState(() {
          _recentMessages = [
            ChatMessage(
              id: 'welcome',
              senderId: 'driver_1',
              senderName: 'Driver',
              senderType: 'driver',
              message: 'Hello! I\'m on my way to pick you up.',
              timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
              rideId: widget.rideId,
            ),
          ];
          _unreadCount = 0;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading from local storage: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  String _formatTime(DateTime timestamp) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final messageDate = DateTime(
      timestamp.year,
      timestamp.month,
      timestamp.day,
    );

    if (messageDate == today) {
      return '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
    } else {
      return '${timestamp.day}/${timestamp.month}';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.2),
              spreadRadius: 1,
              blurRadius: 3,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text('Loading chat...'),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            spreadRadius: 1,
            blurRadius: 3,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    const Icon(Icons.chat, color: Colors.blue, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Chat with ${widget.driverName}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    if (_unreadCount > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$_unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),

                // Recent messages
                if (_recentMessages.isNotEmpty) ...[
                  ..._recentMessages.map(
                    (message) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundColor:
                                message.senderType == 'driver'
                                    ? Colors.blue
                                    : Colors.grey[300],
                            child: Text(
                              message.senderType == 'driver'
                                  ? 'D'
                                  : message.senderName.isNotEmpty
                                  ? message.senderName[0].toUpperCase()
                                  : 'C',
                              style: TextStyle(
                                color:
                                    message.senderType == 'driver'
                                        ? Colors.white
                                        : Colors.black,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  message.senderName,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        message.senderType == 'driver'
                                            ? Colors.blue
                                            : Colors.grey[600],
                                  ),
                                ),
                                Text(
                                  message.message,
                                  style: const TextStyle(fontSize: 12),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _formatTime(message.timestamp),
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey[500],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.chat_bubble_outline,
                          size: 16,
                          color: Colors.grey[500],
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'No messages yet. Tap to start chatting!',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 8),

                // Tap to chat hint
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.touch_app, size: 16, color: Colors.blue[300]),
                    const SizedBox(width: 4),
                    Text(
                      'Tap to open chat',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.blue[300],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _chatService.disconnect();
    super.dispose();
  }
}
