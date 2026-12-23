import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';

class EmojiPickerPanel extends StatefulWidget {
  final ValueChanged<String> onEmojiSelected;
  final ValueChanged<Map<String, dynamic>>? onStickerSelected;
  final VoidCallback? onBackspace;

  const EmojiPickerPanel({
    super.key,
    required this.onEmojiSelected,
    this.onStickerSelected,
    this.onBackspace,
  });

  @override
  State<EmojiPickerPanel> createState() => _EmojiPickerPanelState();
}

class _EmojiPickerPanelState extends State<EmojiPickerPanel> {
  bool _showStickers = false;
  int _selectedCategory = 0;

  static const List<Map<String, dynamic>> _stickers = [
    {'id': 'aegis_shield', 'emoji': '🛡️', 'label': 'AEGIS SECURE', 'color': 0xFF00E5FF},
    {'id': 'locked_e2ee', 'emoji': '🔐', 'label': 'E2EE LOCKED', 'color': 0xFF00FF66},
    {'id': 'fire_vibes', 'emoji': '🔥', 'label': 'ON FIRE', 'color': 0xFFFF6D00},
    {'id': 'rocket_launch', 'emoji': '🚀', 'label': 'LAUNCH IT', 'color': 0xFFAA00FF},
    {'id': 'cool_deal', 'emoji': '😎', 'label': 'NO PROBLEM', 'color': 0xFF00E5FF},
    {'id': 'lol_laugh', 'emoji': '😂', 'label': 'HAHAHA', 'color': 0xFFFFD600},
    {'id': 'big_love', 'emoji': '❤️', 'label': 'LOVE IT', 'color': 0xFFFF1744},
    {'id': 'thumbs_up', 'emoji': '👍', 'label': 'APPROVED', 'color': 0xFF00FF66},
    {'id': 'party_pop', 'emoji': '🥳', 'label': 'CELEBRATE', 'color': 0xFFFF4081},
    {'id': 'stealth_ninja', 'emoji': '🥷', 'label': 'STEALTH MODE', 'color': 0xFFAA00FF},
    {'id': 'hundred_pct', 'emoji': '💯', 'label': '100% REAL', 'color': 0xFFFF5252},
    {'id': 'eyes_watch', 'emoji': '👀', 'label': 'WATCHING', 'color': 0xFF00E5FF},
    {'id': 'cyber_bot', 'emoji': '🤖', 'label': 'BOT READY', 'color': 0xFF00FF66},
    {'id': 'secret_shh', 'emoji': '🤫', 'label': 'TOP SECRET', 'color': 0xFFAA00FF},
    {'id': 'zap_fast', 'emoji': '⚡', 'label': 'INSTANT', 'color': 0xFFFFD600},
    {'id': 'handshake', 'emoji': '🤝', 'label': 'DEAL!', 'color': 0xFF00E5FF},
  ];

  static const List<Map<String, dynamic>> _categories = [
    {
      'icon': Icons.sentiment_satisfied_alt_rounded,
      'label': 'Smileys',
      'emojis': [
        '😀', '😃', '😄', '😁', '😆', '😅', '🤣', '😂',
        '🙂', '😉', '😊', '😇', '🥰', '😍', '🤩', '😘',
        '😋', '😛', '😜', '🤪', '😝', '🤑', '🤗', '🤭',
        '🤫', '🤔', '🤐', '🤨', '😐', '😑', '😶', '😏',
        '😒', '🙄', '😬', '😮‍💨', '😌', '😔', '😪', '😴',
        '😷', '🤒', '😎', '🤓', '🧐', '😕', '😟', '🙁',
        '😮', '😲', '😳', '🥺', '😦', '😨', '😰', '😢',
        '😭', '😱', '😖', '😣', '😞', '😓', '😤', '😡',
      ],
    },
    {
      'icon': Icons.front_hand_outlined,
      'label': 'Gestures',
      'emojis': [
        '👍', '👎', '👌', '🤌', '🤏', '✌️', '🤞', '🤟',
        '🤘', '🤙', '👈', '👉', '👆', '👇', '☝️', '✋',
        '🤚', '🖐️', '🖖', '👋', '🤝', '🙏', '✍️', '👏',
        '🙌', '🫶', '💪', '🦾', '👀', '👁️', '🧠', '🫂',
      ],
    },
    {
      'icon': Icons.favorite_border_rounded,
      'label': 'Hearts',
      'emojis': [
        '❤️', '🧡', '💛', '💚', '💙', '💜', '🖤', '🤍',
        '🩷', '🩵', '💔', '❤️‍🔥', '💕', '💞', '💓', '💗',
        '💖', '💘', '💝', '✨', '💫', '⭐', '🌟', '🔥',
        '💥', '💯', '🎉', '🎊', '🥳', '🎁', '🏆', '🥇',
      ],
    },
    {
      'icon': Icons.security_rounded,
      'label': 'Cyber',
      'emojis': [
        '🔐', '🔒', '🔓', '🔑', '🛡️', '⚡', '💻', '📱',
        '🖥️', '📡', '🛰️', '🚀', '🛸', '🤖', '👾', '🕵️',
        '🕶️', '📸', '🎥', '🎙️', '🎧', '🎮', '🧩', '⚙️',
        '🔗', '📌', '📍', '✅', '❌', '⚠️', '🚨', '💣',
      ],
    },
    {
      'icon': Icons.coffee_outlined,
      'label': 'Life',
      'emojis': [
        '☕', '🍵', '🍕', '🍔', '🍟', '🌮', '🍣', '🍩',
        '🍪', '🎂', '🍺', '🥂', '🌞', '🌙', '🌈', '⛈️',
        '❄️', '🌊', '🌸', '🌹', '🍀', '🐶', '🐱', '🦊',
        '🦁', '🐼', '🦋', '🐝', '⚽', '🏀', '🎵', '🎶',
      ],
    },
  ];

  @override
  Widget build(BuildContext context) {
    final currentEmojis = _categories[_selectedCategory]['emojis'] as List<String>;

    return Container(
      height: 265,
      decoration: const BoxDecoration(
        color: AppTheme.surfaceElevated,
        border: Border(top: BorderSide(color: AppTheme.border)),
      ),
      child: Column(
        children: [
          // Top Mode Switcher (Emojis vs Stickers)
          Container(
            height: 40,
            decoration: const BoxDecoration(
              color: AppTheme.surface,
              border: Border(bottom: BorderSide(color: AppTheme.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _showStickers = false),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: !_showStickers ? AppTheme.accentCyan : Colors.transparent,
                            width: 2,
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.emoji_emotions_outlined,
                            size: 16,
                            color: !_showStickers ? AppTheme.accentCyan : AppTheme.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Emojis',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: !_showStickers ? AppTheme.accentCyan : AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (widget.onStickerSelected != null)
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _showStickers = true),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: _showStickers ? AppTheme.accentPurple : Colors.transparent,
                              width: 2,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.sticky_note_2_outlined,
                              size: 16,
                              color: _showStickers ? AppTheme.accentPurple : AppTheme.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Stickers',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _showStickers ? AppTheme.accentPurple : AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (!_showStickers && widget.onBackspace != null)
                  IconButton(
                    icon: const Icon(Icons.backspace_outlined, size: 18, color: AppTheme.textSecondary),
                    tooltip: 'Backspace',
                    onPressed: widget.onBackspace,
                  ),
              ],
            ),
          ),
          if (!_showStickers) ...[
            // Emoji Category Selector
            Container(
              height: 36,
              decoration: const BoxDecoration(
                color: AppTheme.surface,
                border: Border(bottom: BorderSide(color: AppTheme.border)),
              ),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                itemBuilder: (context, idx) {
                  final isSelected = _selectedCategory == idx;
                  final icon = _categories[idx]['icon'] as IconData;
                  final label = _categories[idx]['label'] as String;
                  return InkWell(
                    onTap: () => setState(() => _selectedCategory = idx),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: isSelected ? AppTheme.accentCyan : Colors.transparent,
                            width: 2,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            icon,
                            size: 16,
                            color: isSelected ? AppTheme.accentCyan : AppTheme.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                              color: isSelected ? AppTheme.accentCyan : AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            // Emoji Grid
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(8),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 8,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                ),
                itemCount: currentEmojis.length,
                itemBuilder: (context, idx) {
                  final emoji = currentEmojis[idx];
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => widget.onEmojiSelected(emoji),
                    child: Center(
                      child: Text(emoji, style: const TextStyle(fontSize: 24)),
                    ),
                  );
                },
              ),
            ),
          ] else
            // Sticker Grid
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(10),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.95,
                ),
                itemCount: _stickers.length,
                itemBuilder: (context, idx) {
                  final sticker = _stickers[idx];
                  final accent = Color(sticker['color'] as int);
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => widget.onStickerSelected?.call(sticker),
                    child: Container(
                      decoration: BoxDecoration(
                        color: accent.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: accent.withOpacity(0.45)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(sticker['emoji'] as String, style: const TextStyle(fontSize: 32)),
                          const SizedBox(height: 4),
                          Text(
                            sticker['label'] as String,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: accent,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
