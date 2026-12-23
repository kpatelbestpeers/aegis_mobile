import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aegis_mobile/core/crypto/proof_of_work_solver.dart';

void main() {
  group('ProofOfWorkSolver Tests', () {
    test('Solves challenge with difficulty prefix 000', () async {
      const salt = 'aegis_test_salt_123';
      const timestamp = 1726400000;
      const identityKey = 'test_pub_identity_key';
      const difficulty = '000'; // 3 hex zeros for fast unit test

      final nonce = await ProofOfWorkSolver.solveDirect(
        salt: salt,
        timestamp: timestamp,
        identityKey: identityKey,
        difficulty: difficulty,
      );

      final input = '$salt:$timestamp:$nonce:$identityKey';
      final digest = sha256.convert(utf8.encode(input)).toString();

      expect(digest.startsWith(difficulty), isTrue);
    });
  });
}
