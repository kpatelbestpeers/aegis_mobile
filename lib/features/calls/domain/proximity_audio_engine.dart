import 'dart:math';
import '../../../core/constants/app_constants.dart';

class AudioSpatialProfile {
  final double gain; // 0.0 (silent) to 1.0 (full volume)
  final double pan;  // -1.0 (hard left) to +1.0 (hard right)
  final bool isWhisperMode;
  final double distance;

  const AudioSpatialProfile({
    required this.gain,
    required this.pan,
    required this.isWhisperMode,
    required this.distance,
  });
}

class ProximityAudioEngine {
  /// Calculates real-time audio gain and stereo panning based on 2D coordinates
  static AudioSpatialProfile calculateSpatialProfile({
    required Point<double> listenerPos,
    required Point<double> speakerPos,
    double maxDistance = AppConstants.maxAudioDistance,
    double whisperThreshold = AppConstants.whisperDistanceThreshold,
  }) {
    final dx = speakerPos.x - listenerPos.x;
    final dy = speakerPos.y - listenerPos.y;
    final distance = sqrt(dx * dx + dy * dy);

    // Whisper sub-room detection
    final isWhisperMode = distance <= whisperThreshold;

    // Gain attenuation: linear drop-off clamped to [0.0, 1.0]
    double gain = 1.0 - (distance / maxDistance);
    if (gain < 0.0) gain = 0.0;
    if (gain > 1.0) gain = 1.0;

    // Quadratic curve for natural acoustic roll-off
    gain = pow(gain, 1.8).toDouble();

    // Stereo panning: based on horizontal displacement (dx) relative to half canvas width (~300px)
    double pan = (dx / 300.0).clamp(-1.0, 1.0);

    return AudioSpatialProfile(
      gain: gain,
      pan: pan,
      isWhisperMode: isWhisperMode,
      distance: distance,
    );
  }
}
