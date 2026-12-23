class GroupModel {
  final String id;
  final String name;
  final String? description;
  final String? avatarUrl;
  final String creatorId;
  final String myRole; // 'admin' | 'member'
  final String myStatus; // 'active' | 'invited'
  final int memberCount;
  final String? lastMessagePreview;
  final DateTime? lastMessageTimestamp;
  final DateTime createdAt;

  GroupModel({
    required this.id,
    required this.name,
    this.description,
    this.avatarUrl,
    required this.creatorId,
    this.myRole = 'member',
    this.myStatus = 'active',
    this.memberCount = 1,
    this.lastMessagePreview,
    this.lastMessageTimestamp,
    required this.createdAt,
  });

  bool get isAdmin => myRole == 'admin';

  factory GroupModel.fromJson(Map<String, dynamic> json) {
    return GroupModel(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Group',
      description: json['description'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      creatorId: json['creator_id'] as String? ?? '',
      myRole: json['my_role'] as String? ?? 'member',
      myStatus: json['my_status'] as String? ?? 'active',
      memberCount: json['member_count'] as int? ?? 1,
      lastMessagePreview: json['last_message_preview'] as String?,
      lastMessageTimestamp: json['last_message_timestamp'] != null
          ? DateTime.tryParse(json['last_message_timestamp'] as String)
          : null,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class GroupMemberModel {
  final String userId;
  final String? username;
  final String nickname;
  final String? avatarUrl;
  final String role; // 'admin' | 'member'
  final String status; // 'active' | 'invited'
  final bool online;

  GroupMemberModel({
    required this.userId,
    this.username,
    required this.nickname,
    this.avatarUrl,
    required this.role,
    required this.status,
    this.online = false,
  });

  bool get isAdmin => role == 'admin';
  bool get isInvited => status == 'invited';

  factory GroupMemberModel.fromJson(Map<String, dynamic> json) {
    return GroupMemberModel(
      userId: json['user_id'] as String,
      username: json['username'] as String?,
      nickname: (json['nickname'] as String?) ?? (json['username'] as String?) ?? 'User',
      avatarUrl: json['avatar_url'] as String?,
      role: json['role'] as String? ?? 'member',
      status: json['status'] as String? ?? 'active',
      online: json['online'] as bool? ?? false,
    );
  }
}

class GroupInvitationModel {
  final String groupId;
  final String groupName;
  final String? description;
  final String? avatarUrl;
  final String? invitedById;
  final String invitedByName;
  final int memberCount;
  final DateTime createdAt;

  GroupInvitationModel({
    required this.groupId,
    required this.groupName,
    this.description,
    this.avatarUrl,
    this.invitedById,
    required this.invitedByName,
    required this.memberCount,
    required this.createdAt,
  });

  factory GroupInvitationModel.fromJson(Map<String, dynamic> json) {
    return GroupInvitationModel(
      groupId: json['group_id'] as String,
      groupName: json['group_name'] as String? ?? 'Group',
      description: json['description'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      invitedById: json['invited_by_id'] as String?,
      invitedByName: json['invited_by_name'] as String? ?? 'Someone',
      memberCount: json['member_count'] as int? ?? 1,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
