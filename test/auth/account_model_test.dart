import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:aegis_mobile/core/models/account_model.dart';
import 'package:aegis_mobile/core/security/secure_keystore.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});

  group('AccountProfile Tests', () {
    test('creates account with passcode and verifies hashing', () {
      final passcode = 'secret123';
      final account = AccountProfile(
        userId: 'user_alice_uuid',
        username: 'alice',
        nickname: 'Alice',
        publicIdentityKey: 'pub_alice_key',
        privateKey: 'priv_alice_key',
        passcodeHash: AccountProfile.hashPasscode(passcode),
        createdAt: DateTime.now(),
        lastActiveAt: DateTime.now(),
      );

      expect(account.username, equals('alice'));
      expect(account.verifyPasscode('secret123'), isTrue);
      expect(account.verifyPasscode('wrong_passcode'), isFalse);
      expect(account.verifyPasscode(''), isFalse);
    });

    test('serializes toMap and deserializes fromMap correctly', () {
      final now = DateTime.now();
      final original = AccountProfile(
        userId: 'user_charlie_uuid',
        username: 'charlie',
        nickname: 'Charlie',
        publicIdentityKey: 'pub_charlie',
        privateKey: 'priv_charlie',
        passcodeHash: AccountProfile.hashPasscode('9876'),
        createdAt: now,
        lastActiveAt: now,
      );

      final map = original.toMap();
      final restored = AccountProfile.fromMap(map);

      expect(restored.userId, equals(original.userId));
      expect(restored.username, equals(original.username));
      expect(restored.nickname, equals(original.nickname));
      expect(restored.publicIdentityKey, equals(original.publicIdentityKey));
      expect(restored.privateKey, equals(original.privateKey));
      expect(restored.passcodeHash, equals(original.passcodeHash));
      expect(restored.verifyPasscode('9876'), isTrue);
    });

    test('serializes and deserializes profile fields (avatar, email, phone)', () {
      final acc = AccountProfile(
        userId: 'user_profile_1',
        username: 'elena',
        nickname: 'Elena',
        publicIdentityKey: 'pub_elena',
        privateKey: 'priv_elena',
        passcodeHash: AccountProfile.hashPasscode('elena_secret'),
        createdAt: DateTime.now(),
        lastActiveAt: DateTime.now(),
        avatarUrl: 'https://example.com/avatar.jpg',
        email: 'elena@example.com',
        phoneNumber: '+15550199',
      );

      final map = acc.toMap();
      expect(map['avatarUrl'], equals('https://example.com/avatar.jpg'));
      expect(map['email'], equals('elena@example.com'));
      expect(map['phoneNumber'], equals('+15550199'));

      final restored = AccountProfile.fromMap(map);
      expect(restored.avatarUrl, equals('https://example.com/avatar.jpg'));
      expect(restored.email, equals('elena@example.com'));
      expect(restored.phoneNumber, equals('+15550199'));

      final updated = restored.copyWith(nickname: 'Elena Rostova', email: 'new@example.com');
      expect(updated.nickname, equals('Elena Rostova'));
      expect(updated.email, equals('new@example.com'));
      expect(updated.avatarUrl, equals('https://example.com/avatar.jpg'));
    });

    test('handles snake_case and missing fields gracefully in fromMap', () {
      final snakeMap = {
        'user_id': 'uuid_123',
        'username': 'bob',
        'nickname': 'Bob',
        'public_identity_key': 'pub_key',
        'private_key': 'priv_key',
        'passcode_hash': AccountProfile.hashPasscode('pass123'),
        'created_at': '2026-01-01T00:00:00.000',
        'last_active_at': '2026-01-01T01:00:00.000',
      };

      final profile = AccountProfile.fromMap(snakeMap);
      expect(profile.userId, equals('uuid_123'));
      expect(profile.username, equals('bob'));
      expect(profile.verifyPasscode('pass123'), isTrue);
    });
  });

  group('SecureKeystore Account Lookup Tests', () {
    test('saves and retrieves account by case-insensitive username and leading @', () async {
      final acc = AccountProfile(
        userId: 'user_david_999',
        username: 'david',
        nickname: 'David',
        publicIdentityKey: 'pk_david',
        privateKey: 'sk_david',
        passcodeHash: AccountProfile.hashPasscode('pass_david'),
        createdAt: DateTime.now(),
        lastActiveAt: DateTime.now(),
      );

      await SecureKeystore.saveAccount(acc);

      // Match exact
      final foundExact = await SecureKeystore.getAccountByUsername('david');
      expect(foundExact, isNotNull);
      expect(foundExact!.userId, equals('user_david_999'));

      // Match uppercase
      final foundUpper = await SecureKeystore.getAccountByUsername('DAVID');
      expect(foundUpper, isNotNull);
      expect(foundUpper!.username, equals('david'));

      // Match with leading @
      final foundAt = await SecureKeystore.getAccountByUsername('@david');
      expect(foundAt, isNotNull);
      expect(foundAt!.username, equals('david'));

      // Match by nickname
      final foundNick = await SecureKeystore.getAccountByUsername('David');
      expect(foundNick, isNotNull);

      // Nonexistent account returns null
      final notFound = await SecureKeystore.getAccountByUsername('non_existent');
      expect(notFound, isNull);
    });
  });
}
