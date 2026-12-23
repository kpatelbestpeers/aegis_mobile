import 'dart:convert';
import 'package:http/http.dart' as http;
import '../constants/app_constants.dart';
import '../security/secure_keystore.dart';

class ApiClient {
  final String baseUrl;

  ApiClient({String? baseUrl}) : baseUrl = baseUrl ?? AppConstants.apiBaseUrl;

  Future<Map<String, String>> _headers() async {
    final userId = await SecureKeystore.getUserId();
    return {
      'Content-Type': 'application/json',
      if (userId != null) 'X-Aegis-User-Id': userId,
    };
  }

  // 1. Fetch Proof-of-Work challenge
  Future<Map<String, dynamic>> fetchChallenge() async {
    final response = await http.get(Uri.parse('$baseUrl/auth/challenge'));
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to fetch PoW challenge: ${response.body}');
  }

  // 2. Register zero-phone account with solved PoW
  Future<Map<String, dynamic>> registerWithPoW({
    required String salt,
    required int timestamp,
    required String nonce,
    required String publicIdentityKey,
    required String challengeSignature,
    String? username,
    String? nickname,
    String? password,
    String? encryptedPrivateKey,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'salt': salt,
        'timestamp': timestamp,
        'nonce': nonce,
        'public_identity_key': publicIdentityKey,
        'challenge_signature': challengeSignature,
        if (username != null) 'username': username,
        if (nickname != null) 'nickname': nickname,
        if (password != null) 'password': password,
        if (encryptedPrivateKey != null) 'encrypted_private_key': encryptedPrivateKey,
      }),
    );
    if (response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    final errBody = response.body;
    try {
      final errJson = jsonDecode(errBody);
      throw Exception(errJson['error'] ?? (errJson['errors'] as List?)?.join(', ') ?? 'Registration failed: $errBody');
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Registration failed: $errBody');
    }
  }

  // 2b. Login with Username and Passcode
  Future<Map<String, dynamic>> loginWithPassword({
    required String username,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'username': username,
        'password': password,
      }),
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    try {
      final err = jsonDecode(response.body);
      throw Exception(err['error'] ?? 'Login failed: ${response.body}');
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Login failed: ${response.body}');
    }
  }

  // 3. Upload PreKeys
  Future<void> uploadPreKeys({
    required Map<String, dynamic> signedPreKey,
    required List<Map<String, dynamic>> oneTimePreKeys,
  }) async {
    final headers = await _headers();
    final response = await http.post(
      Uri.parse('$baseUrl/pre_keys'),
      headers: headers,
      body: jsonEncode({
        'signed_prekey': signedPreKey,
        'one_time_prekeys': oneTimePreKeys,
      }),
    );
    if (response.statusCode != 201) {
      throw Exception('Failed to upload prekeys: ${response.body}');
    }
  }

  // 4. Fetch PreKey bundle for target user
  Future<Map<String, dynamic>> fetchPreKeyBundle(String targetUserId) async {
    final headers = await _headers();
    final response = await http.get(
      Uri.parse('$baseUrl/pre_keys/$targetUserId'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to fetch prekey bundle: ${response.body}');
  }

  // 5. Fetch Coturn STUN/TURN credentials
  Future<Map<String, dynamic>> fetchTurnCredentials() async {
    final headers = await _headers();
    final response = await http.get(
      Uri.parse('$baseUrl/turn_credentials'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to fetch TURN credentials: ${response.body}');
  }

  // 6. Submit abuse report
  Future<Map<String, dynamic>> submitAbuseReport({
    required String targetUserId,
    required String decryptedEvidence,
    required String cryptographicSignature,
  }) async {
    final headers = await _headers();
    final response = await http.post(
      Uri.parse('$baseUrl/abuse_reports'),
      headers: headers,
      body: jsonEncode({
        'target_user_id': targetUserId,
        'decrypted_evidence': decryptedEvidence,
        'cryptographic_signature': cryptographicSignature,
      }),
    );
    if (response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to submit abuse report: ${response.body}');
  }

  // 7. Send Ephemeral / Sealed-Sender Message (REST Fallback)
  Future<Map<String, dynamic>> sendRestMessage({
    String? recipientId,
    String? groupId,
    required String encryptedPayload,
    required String deliveryToken,
  }) async {
    final headers = await _headers();
    final response = await http.post(
      Uri.parse('$baseUrl/messages/send'),
      headers: headers,
      body: jsonEncode({
        if (recipientId != null) 'recipient_id': recipientId,
        if (groupId != null) 'group_id': groupId,
        'encrypted_payload': encryptedPayload,
        'ephemeral_delivery_token': deliveryToken,
      }),
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to send REST message: ${response.body}');
  }

  // 7b. Fetch Chat History (2-day default + scroll-up pagination)
  Future<Map<String, dynamic>> fetchMessageHistory({
    String? peerId,
    String? groupId,
    DateTime? since,
    DateTime? before,
    int limit = 50,
  }) async {
    final headers = await _headers();
    final queryParams = <String, String>{
      'limit': limit.toString(),
      if (peerId != null) 'peer_id': peerId,
      if (groupId != null) 'group_id': groupId,
      if (since != null) 'since': since.toUtc().toIso8601String(),
      if (before != null) 'before': before.toUtc().toIso8601String(),
    };
    final uri = Uri.parse('$baseUrl/messages/history').replace(queryParameters: queryParams);
    final response = await http.get(uri, headers: headers);
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to fetch message history: ${response.body}');
  }

  // 8. Synchronize Pending Undelivered Messages
  Future<List<Map<String, dynamic>>> syncPendingMessages() async {
    try {
      final headers = await _headers();
      final response = await http.get(
        Uri.parse('$baseUrl/messages/sync'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final list = (data['messages'] as List<dynamic>? ?? []);
        return list.map((e) => e as Map<String, dynamic>).toList();
      }
    } catch (_) {}
    return [];
  }

  // 9. Acknowledge Delivery & Purge
  Future<void> acknowledgeDelivery(String deliveryToken) async {
    try {
      final headers = await _headers();
      await http.post(
        Uri.parse('$baseUrl/messages/ack'),
        headers: headers,
        body: jsonEncode({'delivery_token': deliveryToken}),
      );
    } catch (_) {}
  }

  // 10. Fetch My Profile
  Future<Map<String, dynamic>> fetchProfile() async {
    final headers = await _headers();
    final response = await http.get(
      Uri.parse('$baseUrl/profile'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to fetch profile: ${response.body}');
  }

  // 11. Update Profile (nickname, avatarUrl, email, phoneNumber)
  Future<Map<String, dynamic>> updateProfile({
    String? nickname,
    String? avatarUrl,
    String? email,
    String? phoneNumber,
  }) async {
    final headers = await _headers();
    final response = await http.patch(
      Uri.parse('$baseUrl/profile'),
      headers: headers,
      body: jsonEncode({
        if (nickname != null) 'nickname': nickname,
        if (avatarUrl != null) 'avatar_url': avatarUrl,
        if (email != null) 'email': email,
        if (phoneNumber != null) 'phone_number': phoneNumber,
      }),
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    final errBody = response.body;
    try {
      final err = jsonDecode(errBody);
      throw Exception(err['error'] ?? (err['errors'] as List?)?.join(', ') ?? 'Failed to update profile: $errBody');
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Failed to update profile: $errBody');
    }
  }

  // 12. Fetch Public Profile for Contact
  Future<Map<String, dynamic>> fetchPublicProfile(String targetUserId) async {
    final headers = await _headers();
    final response = await http.get(
      Uri.parse('$baseUrl/users/$targetUserId/profile'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to fetch public profile: ${response.body}');
  }

  // 13. Notify Backend on Logout (Immediately sets presence offline)
  Future<void> logoutSession() async {
    try {
      final headers = await _headers();
      if (!headers.containsKey('X-Aegis-User-Id')) return;
      await http.post(
        Uri.parse('$baseUrl/auth/logout'),
        headers: headers,
      );
    } catch (_) {}
  }

  // 14. Fetch Online/Offline Presence Statuses for Contacts
  Future<Map<String, bool>> fetchPresenceStatuses(List<String> userIds) async {
    if (userIds.isEmpty) return {};
    try {
      final headers = await _headers();
      final query = Uri.encodeQueryComponent(userIds.join(','));
      final response = await http.get(
        Uri.parse('$baseUrl/presence?user_ids=$query'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final raw = data['statuses'] as Map<String, dynamic>? ?? {};
        return raw.map((key, value) => MapEntry(key, value == true));
      }
    } catch (_) {}
    return {};
  }

  // 15. Contacts Persistence Sync
  Future<List<Map<String, dynamic>>> fetchContacts() async {
    final headers = await _headers();
    final response = await http.get(
      Uri.parse('$baseUrl/contacts'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final list = data['contacts'] as List<dynamic>? ?? [];
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    throw Exception('Failed to fetch contacts: ${response.body}');
  }

  Future<Map<String, dynamic>> upsertContact({
    required String identifier,
    String? nickname,
    bool isAirGapped = false,
  }) async {
    final headers = await _headers();
    final response = await http.post(
      Uri.parse('$baseUrl/contacts'),
      headers: headers,
      body: jsonEncode({
        'identifier': identifier,
        if (nickname != null && nickname.trim().isNotEmpty) 'nickname': nickname.trim(),
        'is_air_gapped': isAirGapped,
      }),
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return Map<String, dynamic>.from(data['contact'] as Map);
    }
    try {
      final err = jsonDecode(response.body);
      throw Exception(err['error'] ?? 'Failed to add contact');
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Failed to add contact: ${response.body}');
    }
  }

  Future<void> updateServerContact(
    String contactUserId, {
    bool? isAirGapped,
    bool? isBlocked,
    String? nickname,
    String? lastMessagePreview,
    DateTime? lastMessageTimestamp,
  }) async {
    try {
      final headers = await _headers();
      await http.patch(
        Uri.parse('$baseUrl/contacts/$contactUserId'),
        headers: headers,
        body: jsonEncode({
          if (isAirGapped != null) 'is_air_gapped': isAirGapped,
          if (isBlocked != null) 'is_blocked': isBlocked,
          if (nickname != null) 'nickname': nickname,
          if (lastMessagePreview != null) 'last_message_preview': lastMessagePreview,
          if (lastMessageTimestamp != null)
            'last_message_timestamp': lastMessageTimestamp.toUtc().toIso8601String(),
        }),
      );
    } catch (_) {}
  }

  // 16. Upload Image or Video Media Blob
  Future<String> uploadMedia({
    required String dataUrl,
    String? contentType,
    String? filename,
  }) async {
    final headers = await _headers();
    final response = await http.post(
      Uri.parse('$baseUrl/media'),
      headers: headers,
      body: jsonEncode({
        'data_url': dataUrl,
        if (contentType != null) 'content_type': contentType,
        if (filename != null) 'filename': filename,
      }),
    );
    if (response.statusCode == 201 || response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return data['media_url'] as String;
    }
    throw Exception('Failed to upload media: ${response.body}');
  }

  // 17. Groups & Group Invitations
  Future<Map<String, dynamic>> fetchGroupsAndInvitations() async {
    final headers = await _headers();
    final response = await http.get(
      Uri.parse('$baseUrl/groups'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to fetch groups: ${response.body}');
  }

  Future<Map<String, dynamic>> createGroup({
    required String name,
    String? description,
    required List<String> memberIds,
  }) async {
    final headers = await _headers();
    final response = await http.post(
      Uri.parse('$baseUrl/groups'),
      headers: headers,
      body: jsonEncode({
        'name': name,
        if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
        'member_ids': memberIds,
      }),
    );
    if (response.statusCode == 201 || response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return Map<String, dynamic>.from(data['group'] as Map);
    }
    final err = jsonDecode(response.body);
    throw Exception(err['error'] ?? 'Failed to create group');
  }

  Future<Map<String, dynamic>> fetchGroupDetails(String groupId) async {
    final headers = await _headers();
    final response = await http.get(
      Uri.parse('$baseUrl/groups/$groupId'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to fetch group details: ${response.body}');
  }

  Future<Map<String, dynamic>> acceptGroupInvitation(String groupId) async {
    final headers = await _headers();
    final response = await http.post(
      Uri.parse('$baseUrl/groups/$groupId/accept'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return Map<String, dynamic>.from(data['group'] as Map);
    }
    throw Exception('Failed to accept invitation: ${response.body}');
  }

  Future<void> rejectGroupInvitation(String groupId) async {
    final headers = await _headers();
    final response = await http.post(
      Uri.parse('$baseUrl/groups/$groupId/reject'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to reject invitation: ${response.body}');
    }
  }

  Future<void> updateGroup(String groupId, {String? name, String? description}) async {
    final headers = await _headers();
    final response = await http.patch(
      Uri.parse('$baseUrl/groups/$groupId'),
      headers: headers,
      body: jsonEncode({
        if (name != null) 'name': name,
        if (description != null) 'description': description,
      }),
    );
    if (response.statusCode != 200) {
      final err = jsonDecode(response.body);
      throw Exception(err['error'] ?? 'Failed to update group');
    }
  }

  Future<void> inviteToGroup(String groupId, List<String> userIds) async {
    final headers = await _headers();
    final response = await http.post(
      Uri.parse('$baseUrl/groups/$groupId/invite'),
      headers: headers,
      body: jsonEncode({'user_ids': userIds}),
    );
    if (response.statusCode != 200) {
      final err = jsonDecode(response.body);
      throw Exception(err['error'] ?? 'Failed to invite users');
    }
  }

  Future<void> updateGroupMemberRole(String groupId, String userId, String role) async {
    final headers = await _headers();
    final response = await http.patch(
      Uri.parse('$baseUrl/groups/$groupId/members/$userId/role'),
      headers: headers,
      body: jsonEncode({'role': role}),
    );
    if (response.statusCode != 200) {
      final err = jsonDecode(response.body);
      throw Exception(err['error'] ?? 'Failed to update member role');
    }
  }

  Future<void> removeGroupMember(String groupId, String userId) async {
    final headers = await _headers();
    final response = await http.delete(
      Uri.parse('$baseUrl/groups/$groupId/members/$userId'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      final err = jsonDecode(response.body);
      throw Exception(err['error'] ?? 'Failed to remove member');
    }
  }
}
