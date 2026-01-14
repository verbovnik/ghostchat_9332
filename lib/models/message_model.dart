class Message {
  final String id;
  final String roomId;
  final String nickname;
  final String content;
  final DateTime timestamp;
  final bool isSystem;

  Message({
    required this.id,
    required this.roomId,
    required this.nickname,
    required this.content,
    required this.timestamp,
    this.isSystem = false,
  });

  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      id: json['id'] as String,
      roomId: json['roomId'] as String,
      nickname: json['nickname'] as String,
      content: json['content'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      isSystem: json['isSystem'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'roomId': roomId,
      'nickname': nickname,
      'content': content,
      'timestamp': timestamp.toIso8601String(),
      'isSystem': isSystem,
    };
  }

  Message copyWith({
    String? id,
    String? roomId,
    String? nickname,
    String? content,
    DateTime? timestamp,
    bool? isSystem,
  }) {
    return Message(
      id: id ?? this.id,
      roomId: roomId ?? this.roomId,
      nickname: nickname ?? this.nickname,
      content: content ?? this.content,
      timestamp: timestamp ?? this.timestamp,
      isSystem: isSystem ?? this.isSystem,
    );
  }

  @override
  String toString() {
    return 'Message(id: $id, roomId: $roomId, nickname: $nickname, content: $content, timestamp: $timestamp, isSystem: $isSystem)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Message && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
