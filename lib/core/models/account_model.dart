import 'dart:convert';
import 'package:crypto/crypto.dart';

class AccountProfile {
  final String userId;
  final String username;
  final String nickname;
  final String publicIdentityKey;
  final String privateKey;
  final String passcodeHash;
  final DateTime createdAt;
  final DateTime lastActiveAt;
  final String? avatarUrl;
  final String? email;
  final String? phoneNumber;

  const AccountProfile({
    required this.userId,
    required this.username,
    required this.nickname,
    required this.publicIdentityKey,
    required this.privateKey,
    required this.passcodeHash,
    required this.createdAt,
    required this.lastActiveAt,
    this.avatarUrl,
    this.email,
    this.phoneNumber,
  });

  static String hashPasscode(String passcode) {
    final bytes = utf8.encode(passcode.trim());
    return sha256.convert(bytes).toString();
  }

  static String hashPin(String pin) => hashPasscode(pin);

  bool get hasPasscode => passcodeHash.isNotEmpty;
  bool get hasPin => hasPasscode;

  bool verifyPasscode(String passcode) {
    return passcodeHash == hashPasscode(passcode);
  }

  bool verifyPin(String pin) => verifyPasscode(pin);

  AccountProfile copyWith({
    String? userId,
    String? username,
    String? nickname,
    String? publicIdentityKey,
    String? privateKey,
    String? passcodeHash,
    DateTime? createdAt,
    DateTime? lastActiveAt,
    String? avatarUrl,
    String? email,
    String? phoneNumber,
  }) {
    return AccountProfile(
      userId: userId ?? this.userId,
      username: username ?? this.username,
      nickname: nickname ?? this.nickname,
      publicIdentityKey: publicIdentityKey ?? this.publicIdentityKey,
      privateKey: privateKey ?? this.privateKey,
      passcodeHash: passcodeHash ?? this.passcodeHash,
      createdAt: createdAt ?? this.createdAt,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'username': username,
      'nickname': nickname,
      'publicIdentityKey': publicIdentityKey,
      'privateKey': privateKey,
      'passcodeHash': passcodeHash,
      'createdAt': createdAt.toIso8601String(),
      'lastActiveAt': lastActiveAt.toIso8601String(),
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      if (email != null) 'email': email,
      if (phoneNumber != null) 'phoneNumber': phoneNumber,
    };
  }

  factory AccountProfile.fromMap(Map<String, dynamic> map) {
    final userId = (map['userId'] ?? map['user_id'] ?? '').toString();
    final nickname = (map['nickname'] ?? 'Aegis User').toString();
    final rawUsername = (map['username'] ?? nickname).toString();
    final username = rawUsername.isNotEmpty ? rawUsername : nickname.toLowerCase().replaceAll(' ', '_');
    final publicIdentityKey = (map['publicIdentityKey'] ?? map['public_identity_key'] ?? '').toString();
    final privateKey = (map['privateKey'] ?? map['private_key'] ?? '').toString();
    final passcodeHash = (map['passcodeHash'] ?? map['pinHash'] ?? map['pin_hash'] ?? map['passcode_hash'] ?? AccountProfile.hashPasscode('')).toString();
    final avatarUrl = map['avatarUrl'] as String? ?? map['avatar_url'] as String?;
    final email = map['email'] as String?;
    final phoneNumber = map['phoneNumber'] as String? ?? map['phone_number'] as String? ?? map['mobile_number'] as String?;

    DateTime createdAt;
    try {
      final rawCreated = (map['createdAt'] ?? map['created_at'] ?? '').toString();
      createdAt = rawCreated.isNotEmpty ? DateTime.parse(rawCreated) : DateTime.now();
    } catch (_) {
      createdAt = DateTime.now();
    }

    DateTime lastActiveAt;
    try {
      final rawActive = (map['lastActiveAt'] ?? map['last_active_at'] ?? '').toString();
      lastActiveAt = rawActive.isNotEmpty ? DateTime.parse(rawActive) : DateTime.now();
    } catch (_) {
      lastActiveAt = DateTime.now();
    }

    return AccountProfile(
      userId: userId,
      username: username,
      nickname: nickname,
      publicIdentityKey: publicIdentityKey,
      privateKey: privateKey,
      passcodeHash: passcodeHash,
      createdAt: createdAt,
      lastActiveAt: lastActiveAt,
      avatarUrl: avatarUrl,
      email: email,
      phoneNumber: phoneNumber,
    );
  }
}
