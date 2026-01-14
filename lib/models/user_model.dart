class User {
  final String nickname;
  final String? currentRoomId;
  final DateTime joinedAt;
  final bool isTyping;

  User({
    required this.nickname,
    this.currentRoomId,
    required this.joinedAt,
    this.isTyping = false,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      nickname: json['nickname'] as String,
      currentRoomId: json['currentRoomId'] as String?,
      joinedAt: DateTime.parse(json['joinedAt'] as String),
      isTyping: json['isTyping'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'nickname': nickname,
      'currentRoomId': currentRoomId,
      'joinedAt': joinedAt.toIso8601String(),
      'isTyping': isTyping,
    };
  }

  User copyWith({
    String? nickname,
    String? currentRoomId,
    DateTime? joinedAt,
    bool? isTyping,
  }) {
    return User(
      nickname: nickname ?? this.nickname,
      currentRoomId: currentRoomId ?? this.currentRoomId,
      joinedAt: joinedAt ?? this.joinedAt,
      isTyping: isTyping ?? this.isTyping,
    );
  }

  @override
  String toString() {
    return 'User(nickname: $nickname, currentRoomId: $currentRoomId, isTyping: $isTyping)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is User && other.nickname == nickname;
  }

  @override
  int get hashCode => nickname.hashCode;
}
