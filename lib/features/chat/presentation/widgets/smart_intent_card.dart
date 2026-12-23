import 'package:flutter/material.dart';
import '../../../../core/models/message_model.dart';
import '../../../../core/theme/app_theme.dart';
import 'message_bubble.dart';

class SmartIntentCard extends StatefulWidget {
  final List<MessageModel> collapsedMessages;
  final Function(MessageModel, Offset) onMessageLongPress;

  const SmartIntentCard({
    super.key,
    required this.collapsedMessages,
    required this.onMessageLongPress,
  });

  @override
  State<SmartIntentCard> createState() => _SmartIntentCardState();
}

class _SmartIntentCardState extends State<SmartIntentCard> with SingleTickerProviderStateMixin {
  bool _isExpanded = false;

  String _generateClientSummary(List<MessageModel> messages) {
    if (messages.isEmpty) return '';
    final count = messages.length;
    final first = messages.first;
    final String firstText;
    if (first.isImageMessage) {
      firstText = first.displayCaption.isNotEmpty ? '📷 ${first.displayCaption}' : '📷 Photo';
    } else if (first.isVideoMessage) {
      firstText = first.displayCaption.isNotEmpty ? '🎥 ${first.displayCaption}' : '🎥 Video';
    } else if (first.isStickerMessage) {
      firstText = '✨ Sticker';
    } else {
      firstText = first.content;
    }
    final snippet = firstText.length > 35 ? '${firstText.substring(0, 35)}...' : firstText;
    return '$count rapid messages • "$snippet"';
  }

  @override
  Widget build(BuildContext context) {
    final isFromMe = widget.collapsedMessages.first.isFromMe;
    final summary = _generateClientSummary(widget.collapsedMessages);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
      child: Column(
        crossAxisAlignment: isFromMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () {
              setState(() => _isExpanded = !_isExpanded);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _isExpanded ? AppTheme.accentCyan.withOpacity(0.6) : AppTheme.border,
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_awesome,
                    size: 16,
                    color: _isExpanded ? AppTheme.accentCyan : AppTheme.accentNeonGreen,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    summary,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    _isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    size: 18,
                    color: AppTheme.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (_isExpanded)
            Padding(
              padding: const EdgeInsets.only(top: 6.0),
              child: Column(
                crossAxisAlignment: isFromMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: widget.collapsedMessages.map((msg) {
                  return MessageBubble(
                    message: msg,
                    onLongPressWithPosition: (pos) => widget.onMessageLongPress(msg, pos),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}
