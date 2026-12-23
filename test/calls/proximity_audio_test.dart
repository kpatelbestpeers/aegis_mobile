import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:aegis_mobile/features/calls/domain/proximity_audio_engine.dart';

void main() {
  group('ProximityAudioEngine Tests', () {
    test('Calculates high volume and whisper mode when nodes are adjacent', () {
      const listener = Point<double>(100.0, 100.0);
      const speaker = Point<double>(140.0, 100.0); // 40px away (within 120px threshold)

      final profile = ProximityAudioEngine.calculateSpatialProfile(
        listenerPos: listener,
        speakerPos: speaker,
      );

      expect(profile.isWhisperMode, isTrue);
      expect(profile.gain, greaterThan(0.8));
      expect(profile.pan, greaterThan(0.0)); // Speaker is to the right (+dx)
    });

    test('Attenuates gain towards zero as distance approaches max range', () {
      const listener = Point<double>(0.0, 0.0);
      const speaker = Point<double>(600.0, 0.0); // 600px away (maxDistance)

      final profile = ProximityAudioEngine.calculateSpatialProfile(
        listenerPos: listener,
        speakerPos: speaker,
      );

      expect(profile.isWhisperMode, isFalse);
      expect(profile.gain, equals(0.0));
      expect(profile.pan, equals(1.0)); // Clamped to hard right
    });

    test('Pans left when speaker is to the left of listener', () {
      const listener = Point<double>(200.0, 100.0);
      const speaker = Point<double>(50.0, 100.0); // -150px dx

      final profile = ProximityAudioEngine.calculateSpatialProfile(
        listenerPos: listener,
        speakerPos: speaker,
      );

      expect(profile.pan, lessThan(0.0));
    });
  });
}
