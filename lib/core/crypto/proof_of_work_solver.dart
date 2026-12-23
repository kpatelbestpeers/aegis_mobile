import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';

class PoWProgress {
  final int attempts;
  final double estimatedProgress; // 0.0 to 1.0
  final int hashesPerSecond;
  final String? solvedNonce;

  PoWProgress({
    required this.attempts,
    required this.estimatedProgress,
    required this.hashesPerSecond,
    this.solvedNonce,
  });
}

class ProofOfWorkSolver {
  /// Solves the cryptographic challenge by finding a nonce such that
  /// SHA256(salt:timestamp:nonce:identityKey) starts with [difficulty]
  static Stream<PoWProgress> solveChallengeStream({
    required String salt,
    required int timestamp,
    required String identityKey,
    String difficulty = '0000',
  }) async* {
    int nonce = 0;
    final stopwatch = Stopwatch()..start();
    int lastCheckTime = stopwatch.elapsedMilliseconds;
    int lastAttempts = 0;

    // Expected attempts for 4 hex zeroes (16 bits) is 2^16 = 65,536 iterations (~2-3 sec)
    const expectedIterations = 65536;

    while (true) {
      final input = '$salt:$timestamp:$nonce:$identityKey';
      final digest = sha256.convert(utf8.encode(input)).toString();

      if (digest.startsWith(difficulty)) {
        yield PoWProgress(
          attempts: nonce,
          estimatedProgress: 1.0,
          hashesPerSecond: (nonce / (stopwatch.elapsedMilliseconds / 1000.0)).round(),
          solvedNonce: nonce.toString(),
        );
        break;
      }

      nonce++;

      // Yield progress every 2,000 iterations to update UI smoothly without choking the event loop
      if (nonce % 2000 == 0) {
        final now = stopwatch.elapsedMilliseconds;
        final elapsedDiff = (now - lastCheckTime) / 1000.0;
        final currentHps = elapsedDiff > 0 ? ((nonce - lastAttempts) / elapsedDiff).round() : 0;
        lastCheckTime = now;
        lastAttempts = nonce;

        final progress = (nonce / expectedIterations).clamp(0.0, 0.98);
        yield PoWProgress(
          attempts: nonce,
          estimatedProgress: progress,
          hashesPerSecond: currentHps,
        );

        // Micro-yield to allow UI thread animation frames
        await Future.delayed(Duration.zero);
      }
    }
  }

  /// Direct synchronous solver for headless testing or background isolates
  static Future<String> solveDirect({
    required String salt,
    required int timestamp,
    required String identityKey,
    String difficulty = '0000',
  }) async {
    int nonce = 0;
    while (true) {
      final input = '$salt:$timestamp:$nonce:$identityKey';
      final digest = sha256.convert(utf8.encode(input)).toString();

      if (digest.startsWith(difficulty)) {
        return nonce.toString();
      }
      nonce++;
      if (nonce % 10000 == 0) {
        await Future.delayed(Duration.zero);
      }
    }
  }
}
