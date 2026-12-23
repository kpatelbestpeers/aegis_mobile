class ContactModel {
  final String id;
  final String publicIdentityKey;
  final String nickname;
  final String? username;
  final String? avatarUrl;
  final bool isAirGapped; // True if in Hold Folder (unaccepted unknown contact)
  final bool isBlocked;
  final DateTime createdAt;
  final String? lastMessagePreview;
  final DateTime? lastMessageTimestamp;
  final int unreadCount;

  ContactModel({
    required this.id,
    required this.publicIdentityKey,
    required this.nickname,
    this.username,
    this.avatarUrl,
    this.isAirGapped = false,
    this.isBlocked = false,
    required this.createdAt,
    this.lastMessagePreview,
    this.lastMessageTimestamp,
    this.unreadCount = 0,
  });

  ContactModel copyWith({
    String? id,
    String? publicIdentityKey,
    String? nickname,
    String? username,
    String? avatarUrl,
    bool? isAirGapped,
    bool? isBlocked,
    DateTime? createdAt,
    String? lastMessagePreview,
    DateTime? lastMessageTimestamp,
    int? unreadCount,
  }) {
    return ContactModel(
      id: id ?? this.id,
      publicIdentityKey: publicIdentityKey ?? this.publicIdentityKey,
      nickname: nickname ?? this.nickname,
      username: username ?? this.username,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isAirGapped: isAirGapped ?? this.isAirGapped,
      isBlocked: isBlocked ?? this.isBlocked,
      createdAt: createdAt ?? this.createdAt,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      lastMessageTimestamp: lastMessageTimestamp ?? this.lastMessageTimestamp,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'publicIdentityKey': publicIdentityKey,
      'nickname': nickname,
      'username': username,
      'avatarUrl': avatarUrl,
      'isAirGapped': isAirGapped ? 1 : 0,
      'isBlocked': isBlocked ? 1 : 0,
      'createdAt': createdAt.toIso8601String(),
      'lastMessagePreview': lastMessagePreview,
      'lastMessageTimestamp': lastMessageTimestamp?.toIso8601String(),
      'unreadCount': unreadCount,
    };
  }

  factory ContactModel.fromMap(Map<String, dynamic> map) {
    return ContactModel(
      id: map['id'] as String,
      publicIdentityKey: (map['publicIdentityKey'] as String?) ?? (map['id'] as String),
      nickname: (map['nickname'] as String?) ?? 'User',
      username: map['username'] as String?,
      avatarUrl: map['avatarUrl'] as String?,
      isAirGapped: (map['isAirGapped'] as int? ?? 0) == 1,
      isBlocked: (map['isBlocked'] as int? ?? 0) == 1,
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ?? DateTime.now(),
      lastMessagePreview: map['lastMessagePreview'] as String?,
      lastMessageTimestamp: map['lastMessageTimestamp'] != null
          ? DateTime.tryParse(map['lastMessageTimestamp'] as String)
          : null,
      unreadCount: map['unreadCount'] as int? ?? 0,
    );
  }

  factory ContactModel.fromApiJson(Map<String, dynamic> json, {int unreadCount = 0}) {
    return ContactModel(
      id: json['id'] as String,
      publicIdentityKey: (json['public_identity_key'] as String?) ?? (json['id'] as String),
      nickname: (json['nickname'] as String?) ?? (json['username'] as String?) ?? 'User',
      username: json['username'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      isAirGapped: json['is_air_gapped'] as bool? ?? false,
      isBlocked: json['is_blocked'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
      lastMessagePreview: json['last_message_preview'] as String?,
      lastMessageTimestamp: json['last_message_timestamp'] != null
          ? DateTime.tryParse(json['last_message_timestamp'] as String)
          : null,
      unreadCount: unreadCount,
    );
  }
}
