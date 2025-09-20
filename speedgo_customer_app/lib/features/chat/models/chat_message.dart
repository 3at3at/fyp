class ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String senderType; // 'driver' or 'customer'
  final String message;
  final DateTime timestamp;
  final bool isRead;
  final String? rideId;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.senderType,
    required this.message,
    required this.timestamp,
    this.isRead = false,
    this.rideId,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final rawTimestamp = json['created_at'] ?? DateTime.now().toIso8601String();
    final parsedTimestamp = DateTime.parse(rawTimestamp);

    print('ChatMessage.fromJson - Raw timestamp: $rawTimestamp');
    print('ChatMessage.fromJson - Parsed timestamp: $parsedTimestamp');
    print('ChatMessage.fromJson - Local time: ${DateTime.now()}');

    return ChatMessage(
      id: json['id']?.toString() ?? '',
      senderId: json['sender_id']?.toString() ?? '',
      senderName: json['sender_name'] ?? '',
      senderType: json['sender_type'] ?? '',
      message: json['message'] ?? '',
      timestamp: parsedTimestamp,
      isRead: json['is_read'] ?? false,
      rideId: json['ride_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sender_id': senderId,
      'sender_name': senderName,
      'sender_type': senderType,
      'message': message,
      'timestamp': timestamp.toIso8601String(),
      'is_read': isRead,
      'ride_id': rideId,
    };
  }

  ChatMessage copyWith({
    String? id,
    String? senderId,
    String? senderName,
    String? senderType,
    String? message,
    DateTime? timestamp,
    bool? isRead,
    String? rideId,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      senderType: senderType ?? this.senderType,
      message: message ?? this.message,
      timestamp: timestamp ?? this.timestamp,
      isRead: isRead ?? this.isRead,
      rideId: rideId ?? this.rideId,
    );
  }
}
