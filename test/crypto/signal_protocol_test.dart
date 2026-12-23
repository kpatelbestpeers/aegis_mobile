import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:aegis_mobile/core/crypto/crypto_utils.dart';
import 'package:aegis_mobile/core/crypto/signal_protocol_engine.dart';

void main() {
  group('SignalProtocolEngine & Crypto Tests', () {
    test('HKDF-SHA256 Extract and Expand produces expected length', () {
      final ikm = Uint8List.fromList(utf8.encode('input_keying_material_test_123'));
      final salt = Uint8List.fromList(utf8.encode('salt_sample'));
      final info = Uint8List.fromList(utf8.encode('info_string'));

      final okm = CryptoUtils.hkdf(ikm: ikm, salt: salt, info: info, length: 64);
      expect(okm.length, equals(64));
    });

    test('AES-256-GCM encrypts and decrypts payload correctly', () {
      final key = CryptoUtils.randomBytes(32);
      final plaintext = Uint8List.fromList(utf8.encode('Top Secret E2EE Message'));
      final aad = Uint8List.fromList(utf8.encode('AegisAAD'));

      final enc = CryptoUtils.encryptAesGcm(key: key, plaintext: plaintext, aad: aad);
      final combined = base64Decode(enc['combined'] as String);

      final decrypted = CryptoUtils.decryptAesGcm(key: key, combinedCiphertext: combined, aad: aad);
      expect(utf8.decode(decrypted), equals('Top Secret E2EE Message'));
    });

    test('End-to-End X3DH and Double Ratchet key exchange and messaging', () async {
      // 1. Generate Bob Identity and PreKeys
      final bobIdentityKeyPair = await SignalProtocolEngine.generateIdentityKeyPair();
      final bobSignedPreKeyPair = await SignalProtocolEngine.generateDhKeyPair();
      final bobSignedPreKeySig = await SignalProtocolEngine.signData(bobIdentityKeyPair, bobSignedPreKeyPair.publicKeyB64);
      final bobOtpKeyPair = await SignalProtocolEngine.generateDhKeyPair();

      // 2. Alice generates Identity Key
      final aliceIdentityKeyPair = await SignalProtocolEngine.generateIdentityKeyPair();

      // 3. Alice initializes X3DH session to Bob
      final sessionInit = await SignalProtocolEngine.initializeSenderSession(
        aliceIdentityKeyPair: aliceIdentityKeyPair,
        bobIdentityKeyB64: bobIdentityKeyPair.publicKeyB64,
        bobSignedPreKeyB64: bobSignedPreKeyPair.publicKeyB64,
        bobSignedPreKeySigB64: bobSignedPreKeySig,
        bobOneTimePreKeyB64: bobOtpKeyPair.publicKeyB64,
      );

      final aliceRatchetState = sessionInit['ratchetState'] as RatchetState;
      expect(aliceRatchetState.rootKey.length, equals(32));
      expect(aliceRatchetState.sendChainKey.length, equals(32));

      // 4. Alice encrypts first message to Bob
      final encMsg = await SignalProtocolEngine.encryptMessage(
        state: aliceRatchetState,
        senderIdentityKeyPair: aliceIdentityKeyPair,
        senderUserId: 'alice_uuid',
        recipientUserId: 'bob_uuid',
        plaintext: 'Hello Bob! This is an air-gapped zero-metadata message.',
      );

      expect(encMsg['encryptedPayload'], isNotNull);
      expect(encMsg['signature'], isNotNull);
      expect(encMsg['sequenceNumber'], equals(0));
    });

    test('Zero-knowledge Private Key Vault encrypts and decrypts with passcode', () {
      final mockPrivateKey = 'mock_b64_private_key_value_1234567890';
      final passcode = 'superSecretPass42!';

      final vaultPayload = SignalProtocolEngine.encryptPrivateKeyVault(
        privateKeyB64: mockPrivateKey,
        passcode: passcode,
      );

      expect(vaultPayload, contains('salt'));
      expect(vaultPayload, contains('combined'));

      // Correct passcode decrypts
      final decrypted = SignalProtocolEngine.decryptPrivateKeyVault(
        vaultPayload: vaultPayload,
        passcode: passcode,
      );
      expect(decrypted, equals(mockPrivateKey));

      // Wrong passcode throws authentication error
      expect(
        () => SignalProtocolEngine.decryptPrivateKeyVault(
          vaultPayload: vaultPayload,
          passcode: 'wrong_passcode',
        ),
        throwsA(anything),
      );
    });
  });
}
