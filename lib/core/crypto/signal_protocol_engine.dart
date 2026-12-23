import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'crypto_utils.dart';

class SignalKeyPair {
  final SimpleKeyPair keyPair;
  final SimplePublicKey publicKey;
  final List<int> privateKeyBytes;

  SignalKeyPair({
    required this.keyPair,
    required this.publicKey,
    required this.privateKeyBytes,
  });

  String get publicKeyB64 => base64Encode(publicKey.bytes);
  String get privateKeyB64 => base64Encode(privateKeyBytes);
}

class RatchetState {
  Uint8List rootKey;
  Uint8List sendChainKey;
  Uint8List? recvChainKey;
  SignalKeyPair sendRatchetKeyPair;
  List<int>? recvRatchetPublicKey;
  int sendCount;
  int recvCount;
  int prevSendCount;

  RatchetState({
    required this.rootKey,
    required this.sendChainKey,
    this.recvChainKey,
    required this.sendRatchetKeyPair,
    this.recvRatchetPublicKey,
    this.sendCount = 0,
    this.recvCount = 0,
    this.prevSendCount = 0,
  });
}

class SignalProtocolEngine {
  static final _x25519 = X25519();
  static final _ed25519 = Ed25519();

  /// Generates a new X25519 KeyPair for DH Ratchets
  static Future<SignalKeyPair> generateDhKeyPair() async {
    final keyPair = await _x25519.newKeyPair();
    final pubKey = await keyPair.extractPublicKey();
    final privBytes = await keyPair.extractPrivateKeyBytes();
    return SignalKeyPair(keyPair: keyPair, publicKey: pubKey, privateKeyBytes: privBytes);
  }

  /// Generates an Ed25519 Identity KeyPair for signing
  static Future<SignalKeyPair> generateIdentityKeyPair() async {
    final keyPair = await _ed25519.newKeyPair();
    final pubKey = await keyPair.extractPublicKey();
    final privBytes = await keyPair.extractPrivateKeyBytes();
    return SignalKeyPair(keyPair: keyPair, publicKey: pubKey, privateKeyBytes: privBytes);
  }

  /// Signs data using user's Ed25519 identity key
  static Future<String> signData(SignalKeyPair identityKeyPair, String data) async {
    final signature = await _ed25519.sign(
      utf8.encode(data),
      keyPair: identityKeyPair.keyPair,
    );
    return base64Encode(signature.bytes);
  }

  /// Verifies Ed25519 signature
  static Future<bool> verifySignature({
    required String publicKeyB64,
    required String data,
    required String signatureB64,
  }) async {
    try {
      final pubKey = SimplePublicKey(base64Decode(publicKeyB64), type: KeyPairType.ed25519);
      final signature = Signature(base64Decode(signatureB64), publicKey: pubKey);
      return await _ed25519.verify(utf8.encode(data), signature: signature);
    } catch (_) {
      return false;
    }
  }

  /// X3DH Initialization (Sender Side: Alice -> Bob)
  static Future<Map<String, dynamic>> initializeSenderSession({
    required SignalKeyPair aliceIdentityKeyPair,
    required String bobIdentityKeyB64,
    required String bobSignedPreKeyB64,
    required String bobSignedPreKeySigB64,
    String? bobOneTimePreKeyB64,
  }) async {
    // 1. Verify Bob's Signed PreKey
    final isSigValid = await verifySignature(
      publicKeyB64: bobIdentityKeyB64,
      data: bobSignedPreKeyB64,
      signatureB64: bobSignedPreKeySigB64,
    );
    if (!isSigValid) {
      throw Exception('X3DH verification failed: Bob signed prekey has invalid signature');
    }

    // 2. Generate Alice Ephemeral Key
    final aliceEphemeralKeyPair = await generateDhKeyPair();

    // 3. Perform Diffie-Hellman exchanges
    final aliceIdentityDhKeyPair = await _x25519.newKeyPairFromSeed(aliceIdentityKeyPair.privateKeyBytes);
    final bobSignedPrePubKey = SimplePublicKey(base64Decode(bobSignedPreKeyB64), type: KeyPairType.x25519);

    final dh1 = await _x25519.sharedSecretKey(keyPair: aliceIdentityDhKeyPair, remotePublicKey: bobSignedPrePubKey);
    final dh2 = await _x25519.sharedSecretKey(keyPair: aliceEphemeralKeyPair.keyPair, remotePublicKey: bobSignedPrePubKey);

    final dh1Bytes = await dh1.extractBytes();
    final dh2Bytes = await dh2.extractBytes();

    final ikmBuilder = BytesBuilder()
      ..add(dh1Bytes)
      ..add(dh2Bytes);

    if (bobOneTimePreKeyB64 != null) {
      final bobOtpPubKey = SimplePublicKey(base64Decode(bobOneTimePreKeyB64), type: KeyPairType.x25519);
      final dh3 = await _x25519.sharedSecretKey(keyPair: aliceEphemeralKeyPair.keyPair, remotePublicKey: bobOtpPubKey);
      final dh3Bytes = await dh3.extractBytes();
      ikmBuilder.add(dh3Bytes);
    }

    // 4. Derive Shared Master Key via HKDF
    final masterSharedKey = CryptoUtils.hkdf(
      ikm: ikmBuilder.toBytes(),
      salt: Uint8List(32),
      info: utf8.encode('AegisX3DHMiniProtocolV1'),
      length: 64,
    );

    final rootKey = masterSharedKey.sublist(0, 32);
    final sendChainKey = masterSharedKey.sublist(32, 64);

    final ratchetState = RatchetState(
      rootKey: rootKey,
      sendChainKey: sendChainKey,
      sendRatchetKeyPair: aliceEphemeralKeyPair,
      recvRatchetPublicKey: base64Decode(bobSignedPreKeyB64),
    );

    return {
      'ratchetState': ratchetState,
      'ephemeralPublicKeyB64': aliceEphemeralKeyPair.publicKeyB64,
    };
  }

  /// Double Ratchet - Symmetric Step (advance chain key & derive message key)
  static Map<String, Uint8List> advanceKdfChain(Uint8List currentChainKey) {
    // Message Key = HMAC-SHA256(currentChainKey, 0x01)
    final messageKey = CryptoUtils.hmacSha256(currentChainKey, [0x01]);
    // Next Chain Key = HMAC-SHA256(currentChainKey, 0x02)
    final nextChainKey = CryptoUtils.hmacSha256(currentChainKey, [0x02]);

    return {
      'messageKey': messageKey,
      'nextChainKey': nextChainKey,
    };
  }

  /// Encrypt outgoing message with Double Ratchet & Sealed Sender packaging
  static Future<Map<String, dynamic>> encryptMessage({
    required RatchetState state,
    required SignalKeyPair senderIdentityKeyPair,
    required String senderUserId,
    required String recipientUserId,
    required String plaintext,
    bool isViewOnce = false,
  }) async {
    // 1. Advance send chain
    final kdfResult = advanceKdfChain(state.sendChainKey);
    final messageKey = kdfResult['messageKey']!;
    state.sendChainKey = kdfResult['nextChainKey']!;
    final sequenceNumber = state.sendCount++;

    // 2. Sign message for client-initiated abuse reporting
    final signature = await signData(senderIdentityKeyPair, plaintext);

    // 3. Inner Payload (Sealed Sender)
    final innerPayload = jsonEncode({
      'senderId': senderUserId,
      'senderIdentityKey': senderIdentityKeyPair.publicKeyB64,
      'senderRatchetKey': state.sendRatchetKeyPair.publicKeyB64,
      'seq': sequenceNumber,
      'content': plaintext,
      'isViewOnce': isViewOnce,
      'sig': signature,
      'timestamp': DateTime.now().toIso8601String(),
    });

    // 4. Authenticated Encryption with AES-256-GCM
    final encrypted = CryptoUtils.encryptAesGcm(
      key: messageKey,
      plaintext: Uint8List.fromList(utf8.encode(innerPayload)),
      aad: Uint8List.fromList(utf8.encode('AegisSealedEnvelopeV1')),
    );

    final outerEnvelope = jsonEncode({
      'ratchetPub': state.sendRatchetKeyPair.publicKeyB64,
      'seq': sequenceNumber,
      'ciphertext': encrypted['combined'],
    });

    return {
      'encryptedPayload': base64Encode(utf8.encode(outerEnvelope)),
      'signature': signature,
      'sequenceNumber': sequenceNumber,
    };
  }

  /// Decrypt incoming message
  static Future<Map<String, dynamic>> decryptMessage({
    required RatchetState state,
    required String encryptedPayloadB64,
    required Map<String, Uint8List> skippedKeysMap,
  }) async {
    final outerJsonStr = utf8.decode(base64Decode(encryptedPayloadB64));
    final outerMap = jsonDecode(outerJsonStr) as Map<String, dynamic>;

    final ratchetPubB64 = outerMap['ratchetPub'] as String;
    final seq = outerMap['seq'] as int;
    final combinedCiphertextB64 = outerMap['ciphertext'] as String;
    final combinedCiphertext = base64Decode(combinedCiphertextB64);

    // If new ratchet key received, perform DH Ratchet step
    if (state.recvRatchetPublicKey == null || base64Encode(state.recvRatchetPublicKey!) != ratchetPubB64) {
      state.recvRatchetPublicKey = base64Decode(ratchetPubB64);
      state.prevSendCount = state.sendCount;
      state.sendCount = 0;
      state.recvCount = 0;

      // DH Ratchet step with Root Key
      final remotePubKey = SimplePublicKey(state.recvRatchetPublicKey!, type: KeyPairType.x25519);
      final dhSecret = await _x25519.sharedSecretKey(keyPair: state.sendRatchetKeyPair.keyPair, remotePublicKey: remotePubKey);
      final dhSecretBytes = await dhSecret.extractBytes();

      final derived = CryptoUtils.hkdf(
        ikm: dhSecretBytes,
        salt: state.rootKey,
        info: utf8.encode('AegisDHRatchetStep'),
        length: 64,
      );

      state.rootKey = derived.sublist(0, 32);
      state.recvChainKey = derived.sublist(32, 64);

      // Generate new local sending ratchet keypair
      state.sendRatchetKeyPair = await generateDhKeyPair();
    }

    // Advance receive chain to match sequence number
    while (state.recvCount < seq) {
      final kdf = advanceKdfChain(state.recvChainKey!);
      skippedKeysMap['$ratchetPubB64:${state.recvCount}'] = kdf['messageKey']!;
      state.recvChainKey = kdf['nextChainKey']!;
      state.recvCount++;
    }

    Uint8List messageKey;
    final skippedKeyId = '$ratchetPubB64:$seq';
    if (skippedKeysMap.containsKey(skippedKeyId)) {
      messageKey = skippedKeysMap.remove(skippedKeyId)!;
    } else {
      final kdf = advanceKdfChain(state.recvChainKey!);
      messageKey = kdf['messageKey']!;
      state.recvChainKey = kdf['nextChainKey']!;
      state.recvCount++;
    }

    // Decrypt AES-256-GCM
    final decryptedBytes = CryptoUtils.decryptAesGcm(
      key: messageKey,
      combinedCiphertext: combinedCiphertext,
      aad: Uint8List.fromList(utf8.encode('AegisSealedEnvelopeV1')),
    );

    final innerJsonStr = utf8.decode(decryptedBytes);
    return jsonDecode(innerJsonStr) as Map<String, dynamic>;
  }

  /// Encrypts identity private key using a key derived from user passcode
  static String encryptPrivateKeyVault({
    required String privateKeyB64,
    required String passcode,
  }) {
    final salt = CryptoUtils.randomBytes(16);
    final key = CryptoUtils.hkdf(
      ikm: utf8.encode(passcode.trim()),
      salt: salt,
      info: utf8.encode('AegisPrivateKeyVaultV1'),
      length: 32,
    );

    final enc = CryptoUtils.encryptAesGcm(
      key: key,
      plaintext: Uint8List.fromList(utf8.encode(privateKeyB64)),
      aad: Uint8List.fromList(utf8.encode('AegisVaultAADV1')),
    );

    return jsonEncode({
      'salt': base64Encode(salt),
      'combined': enc['combined'],
    });
  }

  /// Decrypts identity private key from vault payload using user passcode
  static String decryptPrivateKeyVault({
    required String vaultPayload,
    required String passcode,
  }) {
    final map = jsonDecode(vaultPayload) as Map<String, dynamic>;
    final salt = base64Decode(map['salt'] as String);
    final combined = base64Decode(map['combined'] as String);

    final key = CryptoUtils.hkdf(
      ikm: utf8.encode(passcode.trim()),
      salt: salt,
      info: utf8.encode('AegisPrivateKeyVaultV1'),
      length: 32,
    );

    final decryptedBytes = CryptoUtils.decryptAesGcm(
      key: key,
      combinedCiphertext: combined,
      aad: Uint8List.fromList(utf8.encode('AegisVaultAADV1')),
    );

    return utf8.decode(decryptedBytes);
  }
}
