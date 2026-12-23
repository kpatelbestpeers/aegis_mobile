import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aegis_mobile/core/models/group_model.dart';
import 'package:aegis_mobile/core/models/message_model.dart';
import 'package:aegis_mobile/features/chat/presentation/widgets/message_bubble.dart';
import 'package:aegis_mobile/features/chat/presentation/widgets/emoji_picker_panel.dart';

void main() {
  group('MessageModel Media, Sticker & Group Serialization Tests', () {
    test('Encodes and decodes image content with and without caption', () {
      const dataUrl =
          'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

      final withoutCaption = MessageModel.encodeImageContent(dataUrl);
      expect(withoutCaption, dataUrl);

      final msg1 = MessageModel(
        id: 'm1',
        conversationId: 'c1',
        senderId: 'u1',
        recipientId: 'u2',
        content: withoutCaption,
        type: MessageType.image,
        timestamp: DateTime.now(),
        status: DeliveryStatus.sent,
        isFromMe: true,
      );
      expect(msg1.isImageMessage, isTrue);
      expect(msg1.mediaData, dataUrl);
      expect(msg1.displayCaption, '');

      final withCaption = MessageModel.encodeImageContent(dataUrl, caption: 'Look at this! 🔐');
      final msg2 = msg1.copyWith(content: withCaption);
      expect(msg2.isImageMessage, isTrue);
      expect(msg2.mediaData, dataUrl);
      expect(msg2.displayCaption, 'Look at this! 🔐');
    });

    test('Encodes and decodes video, sticker, and group metadata', () {
      final videoPayload = MessageModel.encodeMediaContent('/api/v1/media/vid-123', caption: 'Demo clip');
      final videoMsg = MessageModel(
        id: 'v1',
        conversationId: 'grp-1',
        senderId: 'u1',
        senderNickname: 'Alice',
        recipientId: '',
        groupId: 'grp-1',
        content: videoPayload,
        type: MessageType.video,
        timestamp: DateTime(2026, 12, 3, 15, 0),
        status: DeliveryStatus.sent,
        isFromMe: false,
      );
      final restored = MessageModel.fromMap(videoMsg.toMap());
      expect(restored.isVideoMessage, isTrue);
      expect(restored.mediaData, '/api/v1/media/vid-123');
      expect(restored.displayCaption, 'Demo clip');
      expect(restored.groupId, 'grp-1');
      expect(restored.senderNickname, 'Alice');

      final stickerJson = MessageModel.encodeStickerContent(
        id: 'aegis_shield',
        emoji: '🛡️',
        label: 'AEGIS SECURE',
      );
      final stickerMsg = videoMsg.copyWith(type: MessageType.sticker, content: stickerJson);
      expect(stickerMsg.isStickerMessage, isTrue);
      expect(stickerMsg.stickerData?['emoji'], '🛡️');
      expect(stickerMsg.stickerData?['label'], 'AEGIS SECURE');
    });
  });

  group('GroupModel & GroupInvitationModel Tests', () {
    test('Parses group admin role and invitation payload', () {
      final group = GroupModel.fromJson({
        'id': 'g1',
        'name': 'Core Team',
        'description': 'Encrypted HQ',
        'creator_id': 'u1',
        'my_role': 'admin',
        'my_status': 'active',
        'member_count': 3,
        'created_at': '2026-12-03T10:00:00Z',
      });
      expect(group.isAdmin, isTrue);
      expect(group.memberCount, 3);

      final invite = GroupInvitationModel.fromJson({
        'group_id': 'g1',
        'group_name': 'Core Team',
        'invited_by_name': 'Alice',
        'member_count': 2,
        'created_at': '2026-12-03T10:00:00Z',
      });
      expect(invite.groupName, 'Core Team');
      expect(invite.invitedByName, 'Alice');
    });
  });

  group('MessageBubble & Emoji/Sticker Picker Widget Tests', () {
    MessageModel makeMsg(DeliveryStatus status, {String content = 'Hello'}) {
      return MessageModel(
        id: 'id_${status.name}',
        conversationId: 'peer1',
        senderId: 'me',
        recipientId: 'peer1',
        content: content,
        type: MessageType.text,
        timestamp: DateTime(2026, 11, 23, 15, 0),
        status: status,
        isFromMe: true,
      );
    }

    testWidgets('Displays clock for pending, single tick for sent, double tick for delivered and read',
        (tester) async {
      for (final entry in {
        DeliveryStatus.pending: Icons.access_time_rounded,
        DeliveryStatus.sent: Icons.done,
        DeliveryStatus.delivered: Icons.done_all,
        DeliveryStatus.read: Icons.done_all,
      }.entries) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MessageBubble(
                message: makeMsg(entry.key),
                onLongPressWithPosition: (_) {},
              ),
            ),
          ),
        );
        expect(find.byIcon(entry.value), findsOneWidget);
      }
    });

    testWidgets('MessageBubble displays sender name in group chats and renders stickers', (tester) async {
      final stickerMsg = MessageModel(
        id: 's1',
        conversationId: 'grp-1',
        senderId: 'u2',
        senderNickname: 'Bob',
        recipientId: '',
        groupId: 'grp-1',
        content: MessageModel.encodeStickerContent(id: 'fire', emoji: '🔥', label: 'ON FIRE'),
        type: MessageType.sticker,
        timestamp: DateTime(2026, 12, 3, 15, 0),
        status: DeliveryStatus.delivered,
        isFromMe: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MessageBubble(
              message: stickerMsg,
              showSenderName: true,
              onLongPressWithPosition: (_) {},
            ),
          ),
        ),
      );
      expect(find.text('Bob'), findsOneWidget);
      expect(find.text('🔥'), findsOneWidget);
      expect(find.text('ON FIRE'), findsOneWidget);
    });

    testWidgets('EmojiPickerPanel emits selected emoji and switches to Stickers tab', (tester) async {
      String? pickedEmoji;
      Map<String, dynamic>? pickedSticker;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmojiPickerPanel(
              onEmojiSelected: (emoji) => pickedEmoji = emoji,
              onStickerSelected: (sticker) => pickedSticker = sticker,
            ),
          ),
        ),
      );

      await tester.tap(find.text('😀'));
      await tester.pump();
      expect(pickedEmoji, '😀');

      await tester.tap(find.text('Stickers'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('AEGIS SECURE'));
      await tester.pump();
      expect(pickedSticker?['id'], 'aegis_shield');
    });
  });
}
