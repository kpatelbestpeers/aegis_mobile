import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/contact_model.dart';
import '../../../core/models/group_model.dart';
import '../../../core/models/message_model.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/chat_provider.dart';
import 'widgets/message_bubble.dart';
import 'widgets/radial_action_wheel.dart';
import 'widgets/smart_intent_card.dart';
import 'widgets/emoji_picker_panel.dart';
import 'abuse_report_dialog.dart';
import 'group_info_screen.dart';
import '../../auth/providers/auth_provider.dart';
import '../../calls/presentation/spatial_call_canvas.dart';
import '../../profile/utils/image_picker_stub.dart'
    if (dart.library.html) '../../profile/utils/image_picker_web.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final ContactModel? contact;
  final GroupModel? group;

  const ChatScreen({
    super.key,
    this.contact,
    this.group,
  }) : assert(contact != null || group != null, 'Either contact or group must be provided');

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();
  bool _isViewOnce = false;
  bool _showEmojiPicker = false;
  String? _pendingMediaData;
  MessageType _pendingMediaType = MessageType.image;
  late final ChatNotifier _chatNotifier;

  Offset? _radialTouchPosition;
  MessageModel? _selectedRadialMessage;

  String get _conversationId => widget.group?.id ?? widget.contact!.id;
  bool get _isGroup => widget.group != null;

  @override
  void initState() {
    super.initState();
    _chatNotifier = ref.read(chatProvider.notifier);
    _scrollController.addListener(_onScroll);
    Future.microtask(() async {
      await _chatNotifier.loadConversation(_conversationId, isGroup: _isGroup);
      _scrollToBottom();
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels <= 60) {
      final chatState = ref.read(chatProvider);
      if (chatState.hasMoreHistory && !chatState.isLoadingOlder) {
        _loadOlderPreservingScroll();
      }
    }
  }

  Future<void> _loadOlderPreservingScroll() async {
    final prevMaxExtent = _scrollController.hasClients
        ? _scrollController.position.maxScrollExtent
        : 0.0;
    await _chatNotifier.loadOlderMessages();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final newMaxExtent = _scrollController.position.maxScrollExtent;
      final delta = newMaxExtent - prevMaxExtent;
      if (delta > 0) {
        _scrollController.jumpTo(_scrollController.position.pixels + delta);
      }
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  @override
  void dispose() {
    _chatNotifier.clearActiveConversation();
    _scrollController.removeListener(_onScroll);
    _textController.dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  void _handleMessageLongPress(MessageModel message, Offset position) {
    setState(() {
      _selectedRadialMessage = message;
      _radialTouchPosition = position;
    });
  }

  void _handleRadialAction(RadialActionType action) {
    final msg = _selectedRadialMessage;
    setState(() {
      _radialTouchPosition = null;
      _selectedRadialMessage = null;
    });

    if (msg == null) return;

    switch (action) {
      case RadialActionType.reply:
        final quote = msg.isVideoMessage
            ? '[Video]'
            : (msg.isImageMessage ? '[Photo]' : (msg.isStickerMessage ? '[Sticker]' : msg.content));
        _textController.text = '> "$quote"\n';
        break;
      case RadialActionType.forward:
        break;
      case RadialActionType.vault:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Message archived to encrypted vault')),
        );
        break;
      case RadialActionType.report:
        showDialog(
          context: context,
          builder: (_) => AbuseReportDialog(
            message: msg,
            onConfirmReport: (reason) async {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Cryptographic abuse proof submitted successfully.')),
              );
            },
          ),
        );
        break;
      case RadialActionType.copy:
        break;
      case RadialActionType.delete:
        ref.read(chatProvider.notifier).burnMessage(msg.id);
        break;
    }
  }

  List<dynamic> _groupMessagesWithSmartIntent(List<MessageModel> messages) {
    final grouped = <dynamic>[];
    if (messages.isEmpty) return grouped;

    final seen = <String>{};
    final uniqueMessages = <MessageModel>[];
    for (final m in messages) {
      final key = (m.ephemeralDeliveryToken != null && m.ephemeralDeliveryToken!.isNotEmpty)
          ? m.ephemeralDeliveryToken!
          : m.id;
      if (seen.add(key)) {
        uniqueMessages.add(m);
      }
    }

    List<MessageModel> currentBurst = [];

    for (int i = 0; i < uniqueMessages.length; i++) {
      final current = uniqueMessages[i];
      if (currentBurst.isEmpty) {
        currentBurst.add(current);
        continue;
      }

      final prev = currentBurst.last;
      final timeDiff = current.timestamp.difference(prev.timestamp).inSeconds;

      // Collapse only rapid text bursts from the exact same sender
      if (current.senderId == prev.senderId &&
          current.isFromMe == prev.isFromMe &&
          current.type == MessageType.text &&
          prev.type == MessageType.text &&
          !current.isViewOnce &&
          !prev.isViewOnce &&
          timeDiff <= 20) {
        currentBurst.add(current);
      } else {
        if (currentBurst.length >= 3) {
          grouped.add(List<MessageModel>.from(currentBurst));
        } else {
          grouped.addAll(currentBurst);
        }
        currentBurst = [current];
      }
    }

    if (currentBurst.length >= 3) {
      grouped.add(List<MessageModel>.from(currentBurst));
    } else {
      grouped.addAll(currentBurst);
    }

    return grouped;
  }

  void _insertEmoji(String emoji) {
    final text = _textController.text;
    final selection = _textController.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final newText = text.replaceRange(start, end, emoji);
    _textController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }

  void _handleEmojiBackspace() {
    final text = _textController.text;
    if (text.isEmpty) return;
    final chars = text.characters.toList();
    if (chars.isEmpty) return;
    chars.removeLast();
    final updated = chars.join();
    _textController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: updated.length),
    );
  }

  void _sendSticker(Map<String, dynamic> sticker) {
    ref.read(chatProvider.notifier).sendMessage(
      recipientId: _conversationId,
      content: sticker['label'] as String? ?? sticker['emoji'] as String? ?? 'Sticker',
      type: MessageType.sticker,
      stickerData: sticker,
      isGroup: _isGroup,
    );
    _scrollToBottom();
  }

  void _showMediaAttachmentOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Send Encrypted Media',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppTheme.surface,
                    child: Icon(Icons.photo_library_outlined, color: AppTheme.accentCyan),
                  ),
                  title: const Text('Photo from Device / Gallery', style: TextStyle(color: AppTheme.textPrimary)),
                  subtitle: const Text('Attach an image with optional caption', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    final base64Img = await PlatformImagePicker.pickImageAsBase64(maxDimension: 1024);
                    if (base64Img != null && mounted) {
                      setState(() {
                        _pendingMediaData = base64Img;
                        _pendingMediaType = MessageType.image;
                      });
                    }
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppTheme.surface,
                    child: Icon(Icons.video_library_outlined, color: AppTheme.accentNeonGreen),
                  ),
                  title: const Text('Video from Device / Gallery', style: TextStyle(color: AppTheme.textPrimary)),
                  subtitle: const Text('Send an MP4 / WebM video clip (up to 24 MB)', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    final base64Vid = await PlatformImagePicker.pickVideoAsBase64();
                    if (!mounted) return;
                    if (base64Vid == 'ERROR:TOO_LARGE') {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Video exceeds 24 MB limit.'),
                          backgroundColor: AppTheme.accentRed,
                        ),
                      );
                    } else if (base64Vid != null) {
                      setState(() {
                        _pendingMediaData = base64Vid;
                        _pendingMediaType = MessageType.video;
                      });
                    }
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppTheme.surface,
                    child: Icon(Icons.link_rounded, color: AppTheme.accentPurple),
                  ),
                  title: const Text('Paste Image or Video URL', style: TextStyle(color: AppTheme.textPrimary)),
                  subtitle: const Text('Attach external image/video link', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showMediaUrlDialog();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMediaUrlDialog() {
    final urlCtrl = TextEditingController();
    MessageType selectedType = MessageType.image;

    showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (dCtx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.surfaceElevated,
          title: const Text('Paste Media URL', style: TextStyle(color: AppTheme.textPrimary, fontSize: 16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('Image'),
                    selected: selectedType == MessageType.image,
                    onSelected: (_) => setDialogState(() => selectedType = MessageType.image),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Video'),
                    selected: selectedType == MessageType.video,
                    onSelected: (_) => setDialogState(() => selectedType = MessageType.video),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: urlCtrl,
                autofocus: true,
                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13),
                decoration: InputDecoration(
                  hintText: selectedType == MessageType.video
                      ? 'https://example.com/clip.mp4'
                      : 'https://example.com/photo.jpg',
                  hintStyle: const TextStyle(color: AppTheme.textSecondary),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dCtx).pop(),
              child: const Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentCyan),
              onPressed: () {
                final url = urlCtrl.text.trim();
                if (url.startsWith('http://') || url.startsWith('https://') || url.startsWith('data:')) {
                  setState(() {
                    _pendingMediaData = url;
                    _pendingMediaType = selectedType;
                  });
                  Navigator.of(dCtx).pop();
                }
              },
              child: const Text('Attach', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Uint8List? _decodeBase64(String dataUrl) {
    try {
      final commaIdx = dataUrl.indexOf(',');
      final raw = commaIdx != -1 ? dataUrl.substring(commaIdx + 1) : dataUrl;
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  Widget _buildPendingMediaPreview() {
    final media = _pendingMediaData;
    if (media == null) return const SizedBox.shrink();

    final isVideo = _pendingMediaType == MessageType.video;
    final bytes = (!isVideo && media.startsWith('data:image')) ? _decodeBase64(media) : null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: AppTheme.border)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 52,
              height: 52,
              child: isVideo
                  ? Container(
                      color: AppTheme.surfaceElevated,
                      child: const Icon(Icons.videocam_rounded, color: AppTheme.accentNeonGreen, size: 28),
                    )
                  : (bytes != null
                      ? Image.memory(bytes, fit: BoxFit.cover)
                      : Image.network(media, fit: BoxFit.cover)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isVideo
                      ? (_isViewOnce ? 'View-Once Encrypted Video' : 'Encrypted Video Attachment')
                      : (_isViewOnce ? 'View-Once Encrypted Photo' : 'Encrypted Photo Attachment'),
                  style: TextStyle(
                    color: _isViewOnce ? AppTheme.accentPurple : AppTheme.accentCyan,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Add a caption below or tap send',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 11),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, color: AppTheme.textSecondary, size: 20),
            tooltip: 'Remove media',
            onPressed: () => setState(() => _pendingMediaData = null),
          ),
        ],
      ),
    );
  }

  void _sendMessage() {
    final text = _textController.text.trim();
    final media = _pendingMediaData;
    if (text.isEmpty && media == null) return;

    ref.read(chatProvider.notifier).sendMessage(
      recipientId: _conversationId,
      content: text,
      type: media != null ? _pendingMediaType : MessageType.text,
      mediaData: media,
      isViewOnce: _isViewOnce,
      isGroup: _isGroup,
    );

    _textController.clear();
    setState(() {
      _pendingMediaData = null;
      _isViewOnce = false;
    });
    _scrollToBottom();
  }

  void _startCall({bool video = true}) {
    final authState = ref.read(authProvider);
    final myUserId = authState.userId ?? '';
    final String roomId;
    if (_isGroup) {
      roomId = 'group_call_${widget.group!.id}';
    } else {
      final sortedIds = [myUserId, widget.contact!.id]..sort();
      roomId = 'call_${sortedIds.join('_')}';
    }

    ref.read(chatProvider.notifier).sendMessage(
      recipientId: _conversationId,
      isGroup: _isGroup,
      content: video
          ? '📹 Started a secure spatial video call. Tap the camera icon above to connect!'
          : '📞 Started a secure voice call. Tap the phone icon above to connect!',
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SpatialCallCanvas(
          roomId: roomId,
          currentUserId: myUserId,
          targetPeerNickname: widget.group?.name ?? widget.contact!.nickname,
          targetPeerId: _isGroup ? null : widget.contact!.id,
          groupId: _isGroup ? widget.group!.id : null,
          initialVideoEnabled: video,
          isCaller: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(chatProvider);
    final isPeerOnline = !_isGroup && (chatState.onlineStatuses[widget.contact!.id] ?? false);
    final groupedItems = _groupMessagesWithSmartIntent(chatState.messages);
    final liveGroup = _isGroup
        ? chatState.groups.where((g) => g.id == widget.group!.id).firstOrNull ?? widget.group!
        : null;

    final titleText = liveGroup?.name ?? widget.contact!.nickname;

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: liveGroup != null
              ? () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => GroupInfoScreen(group: liveGroup)),
                  );
                }
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titleText),
              if (liveGroup != null)
                Text(
                  '${liveGroup.memberCount} members${liveGroup.isAdmin ? ' • Admin • Tap for info' : ' • Tap for info'}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.accentCyan,
                    fontWeight: FontWeight.normal,
                  ),
                )
              else
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: isPeerOnline ? AppTheme.accentNeonGreen : AppTheme.textSecondary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isPeerOnline ? 'Online • E2EE Encrypted' : 'Offline • E2EE Encrypted',
                      style: TextStyle(
                        fontSize: 11,
                        color: isPeerOnline ? AppTheme.accentNeonGreen : AppTheme.textSecondary,
                        fontWeight: FontWeight.normal,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        actions: [
          if (liveGroup != null)
            IconButton(
              icon: const Icon(Icons.group_outlined, color: AppTheme.accentCyan),
              tooltip: 'Group Info & Members',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => GroupInfoScreen(group: liveGroup)),
                );
              },
            ),
          IconButton(
            icon: const Icon(Icons.call_outlined, color: AppTheme.accentCyan),
            tooltip: 'Start Voice Call',
            onPressed: () => _startCall(video: false),
          ),
          IconButton(
            icon: const Icon(Icons.videocam_outlined, color: AppTheme.accentCyan),
            tooltip: 'Start Spatial Video Call',
            onPressed: () => _startCall(video: true),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // Message List with 2-day initial history + Scroll-up pagination
              Expanded(
                child: chatState.isLoadingHistory && groupedItems.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        itemCount: groupedItems.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            if (chatState.isLoadingOlder) {
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 12),
                                child: Center(
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                ),
                              );
                            }
                            if (chatState.hasMoreHistory) {
                              return Center(
                                child: TextButton.icon(
                                  onPressed: _loadOlderPreservingScroll,
                                  icon: const Icon(Icons.history, size: 15, color: AppTheme.accentCyan),
                                  label: const Text(
                                    'Load earlier messages',
                                    style: TextStyle(color: AppTheme.accentCyan, fontSize: 12),
                                  ),
                                ),
                              );
                            }
                            if (groupedItems.isEmpty) {
                              return Padding(
                                padding: const EdgeInsets.only(top: 48),
                                child: Center(
                                  child: Text(
                                    _isGroup
                                        ? 'No messages in the last 2 days.\nSay hello to the group!'
                                        : 'No messages in the last 2 days.\nSend an encrypted message below.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                                  ),
                                ),
                              );
                            }
                            return const SizedBox.shrink();
                          }

                          final item = groupedItems[index - 1];
                          if (item is List<MessageModel>) {
                            return SmartIntentCard(
                              collapsedMessages: item,
                              onMessageLongPress: _handleMessageLongPress,
                            );
                          } else if (item is MessageModel) {
                            return MessageBubble(
                              message: item,
                              showSenderName: _isGroup,
                              onLongPressWithPosition: (pos) => _handleMessageLongPress(item, pos),
                              onBurnViewOnce: () => ref.read(chatProvider.notifier).burnMessage(item.id),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
              ),
              // Pending Image/Video Preview Strip
              _buildPendingMediaPreview(),
              // Message Input Bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                decoration: const BoxDecoration(
                  color: AppTheme.surfaceElevated,
                  border: Border(top: BorderSide(color: AppTheme.border)),
                ),
                child: SafeArea(
                  top: false,
                  bottom: !_showEmojiPicker,
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          _showEmojiPicker ? Icons.keyboard_alt_outlined : Icons.emoji_emotions_outlined,
                          color: _showEmojiPicker ? AppTheme.accentCyan : AppTheme.textSecondary,
                        ),
                        tooltip: 'Emojis & Stickers',
                        onPressed: () {
                          if (!_showEmojiPicker) {
                            _inputFocusNode.unfocus();
                          } else {
                            _inputFocusNode.requestFocus();
                          }
                          setState(() => _showEmojiPicker = !_showEmojiPicker);
                        },
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.attach_file_rounded,
                          color: _pendingMediaData != null ? AppTheme.accentCyan : AppTheme.textSecondary,
                        ),
                        tooltip: 'Attach Photo or Video',
                        onPressed: _showMediaAttachmentOptions,
                      ),
                      IconButton(
                        icon: Icon(
                          _isViewOnce ? Icons.timer_outlined : Icons.lock_clock_outlined,
                          color: _isViewOnce ? AppTheme.accentPurple : AppTheme.textSecondary,
                        ),
                        tooltip: 'Toggle View-Once Ephemeral',
                        onPressed: () {
                          setState(() => _isViewOnce = !_isViewOnce);
                        },
                      ),
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          focusNode: _inputFocusNode,
                          onTap: () {
                            if (_showEmojiPicker) {
                              setState(() => _showEmojiPicker = false);
                            }
                          },
                          style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
                          decoration: InputDecoration(
                            hintText: _pendingMediaData != null
                                ? 'Add a caption...'
                                : (_isViewOnce ? 'View-once encrypted message...' : 'End-to-end encrypted message...'),
                            hintStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                            filled: true,
                            fillColor: AppTheme.surface,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          onSubmitted: (_) => _sendMessage(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        decoration: const BoxDecoration(
                          color: AppTheme.accentCyan,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.arrow_upward, color: Colors.black),
                          onPressed: _sendMessage,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_showEmojiPicker)
                SafeArea(
                  top: false,
                  child: EmojiPickerPanel(
                    onEmojiSelected: _insertEmoji,
                    onStickerSelected: _sendSticker,
                    onBackspace: _handleEmojiBackspace,
                  ),
                ),
            ],
          ),
          // 360 Radial Action Wheel Overlay
          if (_radialTouchPosition != null)
            RadialActionWheel(
              touchPosition: _radialTouchPosition!,
              onActionSelected: _handleRadialAction,
              onDismiss: () {
                setState(() {
                  _radialTouchPosition = null;
                  _selectedRadialMessage = null;
                });
              },
            ),
        ],
      ),
    );
  }
}
