import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/models/message_model.dart';
import '../../../../core/theme/app_theme.dart';
import 'hold_to_reveal_overlay.dart';
import 'video_player_stub.dart'
    if (dart.library.html) 'video_player_web.dart';

class MessageBubble extends StatelessWidget {
  final MessageModel message;
  final Function(Offset) onLongPressWithPosition;
  final VoidCallback? onBurnViewOnce;
  final bool showSenderName;

  const MessageBubble({
    super.key,
    required this.message,
    required this.onLongPressWithPosition,
    this.onBurnViewOnce,
    this.showSenderName = false,
  });

  Widget _buildDeliveryTick(DeliveryStatus status) {
    switch (status) {
      case DeliveryStatus.pending:
        return const Icon(
          Icons.access_time_rounded,
          size: 13,
          color: AppTheme.textSecondary,
        );
      case DeliveryStatus.sent:
        return const Icon(
          Icons.done,
          size: 14,
          color: AppTheme.textSecondary,
        );
      case DeliveryStatus.delivered:
        return const Icon(
          Icons.done_all,
          size: 14,
          color: AppTheme.textSecondary,
        );
      case DeliveryStatus.read:
        return const Icon(
          Icons.done_all,
          size: 14,
          color: AppTheme.accentCyan,
        );
    }
  }

  bool _isLargeEmojiOnly(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    final hasAscii = RegExp(r'[a-zA-Z0-9]').hasMatch(trimmed);
    if (hasAscii) return false;
    final hasAlphanumericOrPunct = RegExp(r'[a-zA-Z0-9\s.,!?;:\-_/@#$%^&*()+=]+$').hasMatch(trimmed);
    if (hasAlphanumericOrPunct) return false;
    return trimmed.characters.length <= 3;
  }

  Uint8List? _decodeBase64Image(String dataUrl) {
    try {
      final commaIdx = dataUrl.indexOf(',');
      final rawBase64 = commaIdx != -1 ? dataUrl.substring(commaIdx + 1) : dataUrl;
      return base64Decode(rawBase64);
    } catch (_) {
      return null;
    }
  }

  void _openFullScreenImage(BuildContext context, String mediaUrl, {Uint8List? memoryBytes}) {
    final resolved = AppConstants.resolveMediaUrl(mediaUrl);
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: memoryBytes != null
                    ? Image.memory(memoryBytes, fit: BoxFit.contain)
                    : Image.network(resolved, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageContent(BuildContext context, String mediaData, String caption) {
    final Uint8List? memoryBytes =
        mediaData.startsWith('data:image') ? _decodeBase64Image(mediaData) : null;
    final resolvedUrl = AppConstants.resolveMediaUrl(mediaData);

    final imageWidget = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxHeight: 260,
          minWidth: 160,
        ),
        child: memoryBytes != null
            ? Image.memory(
                memoryBytes,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _imageErrorPlaceholder(),
              )
            : Image.network(
                resolvedUrl,
                fit: BoxFit.cover,
                loadingBuilder: (ctx, child, progress) {
                  if (progress == null) return child;
                  return const SizedBox(
                    height: 150,
                    width: 200,
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  );
                },
                errorBuilder: (_, __, ___) => _imageErrorPlaceholder(),
              ),
      ),
    );

    final fullBody = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: message.isViewOnce
              ? null
              : () => _openFullScreenImage(context, resolvedUrl, memoryBytes: memoryBytes),
          child: imageWidget,
        ),
        if (caption.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            caption,
            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
          ),
        ],
      ],
    );

    if (message.isViewOnce) {
      return HoldToRevealOverlay(
        label: 'Encrypted View-Once Photo',
        revealedContent: Container(
          padding: const EdgeInsets.all(6),
          color: AppTheme.surface,
          child: fullBody,
        ),
        onBurnAfterReveal: onBurnViewOnce ?? () {},
      );
    }

    return fullBody;
  }

  Widget _buildVideoContent(String mediaData, String caption) {
    final resolvedUrl = AppConstants.resolveMediaUrl(mediaData);
    final videoBody = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InlineVideoPlayer(videoUrl: resolvedUrl),
        if (caption.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            caption,
            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
          ),
        ],
      ],
    );

    if (message.isViewOnce) {
      return HoldToRevealOverlay(
        label: 'Encrypted View-Once Video',
        revealedContent: Container(
          padding: const EdgeInsets.all(6),
          color: AppTheme.surface,
          child: videoBody,
        ),
        onBurnAfterReveal: onBurnViewOnce ?? () {},
      );
    }
    return videoBody;
  }

  Widget _buildStickerContent(Map<String, dynamic> sticker) {
    final emoji = sticker['emoji'] as String? ?? '✨';
    final label = sticker['label'] as String? ?? '';
    final colorInt = sticker['color'] as int? ?? 0xFF00E5FF;
    final accent = Color(colorInt);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accent.withOpacity(0.22), AppTheme.surfaceElevated],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withOpacity(0.55), width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 52)),
          if (label.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: accent,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _imageErrorPlaceholder() {
    return Container(
      height: 120,
      width: 180,
      color: AppTheme.surface,
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.broken_image_outlined, color: AppTheme.textSecondary, size: 32),
          SizedBox(height: 6),
          Text('Image unavailable', style: TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // System message (e.g. group join/leave notice)
    if (message.isSystemMessage) {
      return Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 20),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.border),
          ),
          child: Text(
            message.content,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final isMe = message.isFromMe;
    final timeStr = DateFormat('HH:mm').format(message.timestamp);
    final media = message.mediaData;
    final caption = message.displayCaption;
    final sticker = message.stickerData;

    // Stickers render cleanly without boxy bubble chrome
    if (message.isStickerMessage && sticker != null) {
      return Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: GestureDetector(
          onLongPressStart: (details) => onLongPressWithPosition(details.globalPosition),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
            child: Column(
              crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (showSenderName && !isMe && (message.senderNickname?.isNotEmpty ?? false))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4, left: 4),
                    child: Text(
                      message.senderNickname!,
                      style: const TextStyle(
                        color: AppTheme.accentPurple,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                _buildStickerContent(sticker),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(timeStr, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 10)),
                    if (isMe && message.groupId == null) ...[
                      const SizedBox(width: 4),
                      _buildDeliveryTick(message.status),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget bodyWidget;
    if (message.isVideoMessage && media != null) {
      bodyWidget = _buildVideoContent(media, caption);
    } else if (message.isImageMessage && media != null) {
      bodyWidget = _buildImageContent(context, media, caption);
    } else if (message.isViewOnce) {
      bodyWidget = HoldToRevealOverlay(
        label: 'Encrypted View-Once Attachment',
        revealedContent: Container(
          padding: const EdgeInsets.all(16),
          color: AppTheme.surface,
          child: Text(
            message.content,
            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 15),
          ),
        ),
        onBurnAfterReveal: onBurnViewOnce ?? () {},
      );
    } else {
      final largeEmoji = _isLargeEmojiOnly(message.content);
      bodyWidget = Text(
        message.content,
        style: TextStyle(
          color: AppTheme.textPrimary,
          fontSize: largeEmoji ? 30 : 15,
        ),
      );
    }

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPressStart: (details) {
          onLongPressWithPosition(details.globalPosition);
        },
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
          margin: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 9.0),
          decoration: BoxDecoration(
            color: isMe ? AppTheme.accentCyan.withOpacity(0.18) : AppTheme.surfaceElevated,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isMe ? 16 : 4),
              bottomRight: Radius.circular(isMe ? 4 : 16),
            ),
            border: Border.all(
              color: isMe ? AppTheme.accentCyan.withOpacity(0.4) : AppTheme.border,
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              if (showSenderName && !isMe && (message.senderNickname?.isNotEmpty ?? false)) ...[
                Text(
                  message.senderNickname!,
                  style: const TextStyle(
                    color: AppTheme.accentCyan,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
              ],
              bodyWidget,
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (message.cryptographicSignature != null)
                    const Padding(
                      padding: EdgeInsets.only(right: 4.0),
                      child: Icon(Icons.verified_user_outlined, size: 12, color: AppTheme.accentNeonGreen),
                    ),
                  Text(
                    timeStr,
                    style: const TextStyle(color: AppTheme.textSecondary, fontSize: 10),
                  ),
                  if (isMe && message.groupId == null) ...[
                    const SizedBox(width: 4),
                    _buildDeliveryTick(message.status),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
