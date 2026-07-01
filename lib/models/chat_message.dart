class ChatMessage {
  int? id;
  String userId;
  String message;
  String response;
  bool isFromUser;
  DateTime timestamp;

  ChatMessage({
    this.id,
    required this.userId,
    required this.message,
    required this.response,
    required this.isFromUser,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'message': message,
      'response': response,
      'isFromUser': isFromUser ? 1 : 0,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    return ChatMessage(
      id: map['id'],
      userId: map['userId']?.toString() ?? '',
      message: map['message'],
      response: map['response'],
      isFromUser: map['isFromUser'] == 1,
      timestamp: DateTime.parse(map['timestamp']),
    );
  }
}
