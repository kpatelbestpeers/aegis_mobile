import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';

class InlineVideoPlayer extends StatelessWidget {
  final String videoUrl;
  final double height;
  final double width;

  const InlineVideoPlayer({
    super.key,
    required this.videoUrl,
    this.height = 160,
    this.width = 240,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.play_circle_outline, size: 42, color: AppTheme.accentCyan),
          SizedBox(height: 6),
          Text('Encrypted Video Clip', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
        ],
      ),
    );
  }
}
