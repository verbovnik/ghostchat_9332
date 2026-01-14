class ChatRoom {
  final String id;
  final String name;
  final int activeUsers;
  final int maxCapacity;
  final DateTime createdAt;
  final int timeoutSeconds;
  final DateTime? expiresAt;
  final bool isActive;

  ChatRoom({
    required this.id,
    required this.name,
    required this.activeUsers,
    required this.maxCapacity,
    required this.createdAt,
    required this.timeoutSeconds,
    this.expiresAt,
    this.isActive = true,
  });

  factory ChatRoom.fromJson(Map<String, dynamic> json) {
    return ChatRoom(
      id: json['id'] as String,
      name: json['name'] as String,
      activeUsers: json['activeUsers'] as int? ?? 0,
      maxCapacity: json['maxCapacity'] as int,
      createdAt: DateTime.parse(json['createdAt'] as String),
      timeoutSeconds: json['timeoutSeconds'] as int,
      expiresAt: json['expiresAt'] != null
          ? DateTime.parse(json['expiresAt'] as String)
          : null,
      isActive: json['isActive'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'activeUsers': activeUsers,
      'maxCapacity': maxCapacity,
      'createdAt': createdAt.toIso8601String(),
      'timeoutSeconds': timeoutSeconds,
      'expiresAt': expiresAt?.toIso8601String(),
      'isActive': isActive,
    };
  }

  ChatRoom copyWith({
    String? id,
    String? name,
    int? activeUsers,
    int? maxCapacity,
    DateTime? createdAt,
    int? timeoutSeconds,
    DateTime? expiresAt,
    bool? isActive,
  }) {
    return ChatRoom(
      id: id ?? this.id,
      name: name ?? this.name,
      activeUsers: activeUsers ?? this.activeUsers,
      maxCapacity: maxCapacity ?? this.maxCapacity,
      createdAt: createdAt ?? this.createdAt,
      timeoutSeconds: timeoutSeconds ?? this.timeoutSeconds,
      expiresAt: expiresAt ?? this.expiresAt,
      isActive: isActive ?? this.isActive,
    );
  }

  bool get isFull => activeUsers >= maxCapacity;

  Duration get remainingTime {
    if (expiresAt == null) return Duration.zero;
    final remaining = expiresAt!.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  @override
  String toString() {
    return 'ChatRoom(id: $id, name: $name, activeUsers: $activeUsers/$maxCapacity, expiresAt: $expiresAt)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChatRoom && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
