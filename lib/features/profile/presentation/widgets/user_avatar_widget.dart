import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';

class UserAvatarWidget extends StatelessWidget {
  final String? avatarUrl;
  final String fallbackText;
  final double radius;

  const UserAvatarWidget({
    super.key,
    this.avatarUrl,
    required this.fallbackText,
    this.radius = 28,
  });

  @override
  Widget build(BuildContext context) {
    if (avatarUrl != null && avatarUrl!.trim().isNotEmpty) {
      final cleanUrl = avatarUrl!.trim();
      if (cleanUrl.startsWith('data:image')) {
        try {
          final base64String = cleanUrl.split(',').last;
          final bytes = base64Decode(base64String);
          return CircleAvatar(
            radius: radius,
            backgroundColor: AppTheme.surfaceElevated,
            backgroundImage: MemoryImage(bytes),
          );
        } catch (_) {}
      } else if (cleanUrl.startsWith('http://') || cleanUrl.startsWith('https://')) {
        return CircleAvatar(
          radius: radius,
          backgroundColor: AppTheme.surfaceElevated,
          backgroundImage: NetworkImage(cleanUrl),
          onBackgroundImageError: (_, __) {},
        );
      }
    }

    final letter = fallbackText.trim().isNotEmpty
        ? fallbackText.trim().substring(0, 1).toUpperCase()
        : '?';

    return CircleAvatar(
      radius: radius,
      backgroundColor: AppTheme.surface,
      child: Text(
        letter,
        style: TextStyle(
          color: AppTheme.accentCyan,
          fontWeight: FontWeight.bold,
          fontSize: radius * 0.8,
        ),
      ),
    );
  }
}
