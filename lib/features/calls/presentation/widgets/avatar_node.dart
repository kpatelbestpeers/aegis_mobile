import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/network/webrtc_adapter.dart';
import '../../domain/proximity_audio_engine.dart';

class AvatarNode extends StatelessWidget {
  final String peerId;
  final String label;
  final Point<double> position;
  final bool isLocalUser;
  final AegisVideoRenderer? renderer;
  final AudioSpatialProfile? spatialProfile;
  final Function(Point<double>) onDragUpdate;

  const AvatarNode({
    super.key,
    required this.peerId,
    required this.label,
    required this.position,
    this.isLocalUser = false,
    this.renderer,
    this.spatialProfile,
    required this.onDragUpdate,
  });

  @override
  Widget build(BuildContext context) {
    final isWhispering = spatialProfile?.isWhisperMode ?? false;
    final gain = spatialProfile?.gain ?? 1.0;

    return Positioned(
      left: position.x - 45,
      top: position.y - 45,
      child: GestureDetector(
        onPanUpdate: (details) {
          final newPos = Point<double>(
            position.x + details.delta.dx,
            position.y + details.delta.dy,
          );
          onDragUpdate(newPos);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                // Whisper aura ring
                if (isWhispering)
                  Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.accentPurple, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.accentPurple.withOpacity(0.4),
                          blurRadius: 18,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                  ),
                // Main Avatar Circle
                Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceElevated,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isLocalUser
                          ? AppTheme.accentCyan
                          : (isWhispering ? AppTheme.accentPurple : AppTheme.accentNeonGreen.withOpacity(gain.clamp(0.3, 1.0))),
                      width: 2.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.5),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: renderer != null
                      ? AegisVideoView(
                          renderer!,
                          mirror: isLocalUser,
                          placeholder: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  isLocalUser ? Icons.person : Icons.videocam_outlined,
                                  color: isLocalUser ? AppTheme.accentCyan : AppTheme.textSecondary,
                                  size: 32,
                                ),
                                Text(
                                  label.length > 6 ? label.substring(0, 6) : label,
                                  style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Center(
                          child: Icon(
                            isLocalUser ? Icons.person : Icons.videocam_outlined,
                            color: isLocalUser ? AppTheme.accentCyan : AppTheme.textSecondary,
                            size: 36,
                          ),
                        ),
                ),
                // Whisper status badge
                if (isWhispering)
                  Positioned(
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.accentPurple,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.lock, size: 10, color: Colors.white),
                          SizedBox(width: 2),
                          Text(
                            'WHISPER',
                            style: TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.65),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (!isLocalUser && spatialProfile != null)
              Text(
                'Gain: ${(gain * 100).toInt()}%',
                style: TextStyle(
                  color: isWhispering ? AppTheme.accentPurple : AppTheme.accentNeonGreen,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
