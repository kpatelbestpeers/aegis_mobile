import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart' as crypto;
import 'package:pointycastle/export.dart';

class CryptoUtils {
  static final Random _secureRandom = Random.secure();

  static Uint8List randomBytes(int length) {
    final values = List<int>.generate(length, (i) => _secureRandom.nextInt(256));
    return Uint8List.fromList(values);
  }

  static String toHex(List<int> bytes) {
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static Uint8List fromHex(String hex) {
    final result = Uint8List(hex.length ~/ 2);
    for (int i = 0; i < hex.length; i += 2) {
      result[i ~/ 2] = int.parse(hex.substring(i, i + 2), radix: 16);
    }
    return result;
  }

  static Uint8List hmacSha256(List<int> key, List<int> data) {
    final hmac = crypto.Hmac(crypto.sha256, key);
    return Uint8List.fromList(hmac.convert(data).bytes);
  }

  static Uint8List sha256(List<int> data) {
    return Uint8List.fromList(crypto.sha256.convert(data).bytes);
  }

  /// HKDF-SHA256: Extract and Expand
  static Uint8List hkdf({
    required List<int> ikm, // Input Keying Material
    required List<int> salt,
    required List<int> info,
    required int length,
  }) {
    // 1. Extract: PRK = HMAC-Hash(salt, IKM)
    final effectiveSalt = salt.isEmpty ? Uint8List(32) : salt;
    final prk = hmacSha256(effectiveSalt, ikm);

    // 2. Expand: OKM = T(1) || T(2) || ...
    final result = BytesBuilder();
    var t = Uint8List(0);
    int iteration = 1;

    while (result.length < length) {
      final input = BytesBuilder();
      input.add(t);
      input.add(info);
      input.addByte(iteration);
      t = hmacSha256(prk, input.toBytes());
      result.add(t);
      iteration++;
    }

    return Uint8List.sublistView(result.toBytes(), 0, length);
  }

  /// AES-256-GCM Authenticated Encryption
  static Map<String, dynamic> encryptAesGcm({
    required Uint8List key,
    required Uint8List plaintext,
    Uint8List? aad,
  }) {
    final iv = randomBytes(12); // 96-bit standard IV
    final cipher = GCMBlockCipher(AESEngine());
    final params = AEADParameters(KeyParameter(key), 128, iv, aad ?? Uint8List(0));
    cipher.init(true, params);

    final ciphertextWithTag = cipher.process(plaintext);
    final ciphertext = ciphertextWithTag.sublist(0, ciphertextWithTag.length - 16);
    final tag = ciphertextWithTag.sublist(ciphertextWithTag.length - 16);

    return {
      'iv': base64Encode(iv),
      'ciphertext': base64Encode(ciphertext),
      'tag': base64Encode(tag),
      'combined': base64Encode(iv + ciphertextWithTag),
    };
  }

  /// AES-256-GCM Authenticated Decryption
  static Uint8List decryptAesGcm({
    required Uint8List key,
    required Uint8List combinedCiphertext,
    Uint8List? aad,
  }) {
    final iv = combinedCiphertext.sublist(0, 12);
    final ciphertextAndTag = combinedCiphertext.sublist(12);

    final cipher = GCMBlockCipher(AESEngine());
    final params = AEADParameters(KeyParameter(key), 128, iv, aad ?? Uint8List(0));
    cipher.init(false, params);

    return cipher.process(ciphertextAndTag);
  }
}
