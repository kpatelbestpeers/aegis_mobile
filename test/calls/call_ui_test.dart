import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aegis_mobile/features/calls/presentation/spatial_call_canvas.dart';
import 'package:aegis_mobile/features/chat/providers/chat_provider.dart';
import 'package:aegis_mobile/main.dart';

void main() {
  group('Audio & Video Call UI Tests', () {
    testWidgets('Voice call initializes with video disabled icon and status', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: SpatialCallCanvas(
              roomId: 'room_voice_1',
              currentUserId: 'user_a',
              targetPeerNickname: 'Bob',
              targetPeerId: 'user_b',
              initialVideoEnabled: false,
              isCaller: true,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.textContaining('Voice •'), findsOneWidget);
      expect(find.byIcon(Icons.videocam_off), findsOneWidget);
      expect(find.byIcon(Icons.mic), findsOneWidget);
      expect(find.byIcon(Icons.call_end), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('Video call initializes with video enabled icon and status', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: SpatialCallCanvas(
              roomId: 'room_video_1',
              currentUserId: 'user_a',
              targetPeerNickname: 'Alice',
              targetPeerId: 'user_b',
              initialVideoEnabled: true,
              isCaller: true,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.textContaining('Video •'), findsOneWidget);
      expect(find.byIcon(Icons.videocam), findsWidgets);
      expect(find.byIcon(Icons.mic), findsOneWidget);
      expect(find.byIcon(Icons.call_end), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    test('IncomingCallInvite stores caller metadata and call type', () {
      final invite = IncomingCallInvite(
        callerId: 'u1',
        callerName: 'Alice',
        roomId: 'call_u1_u2',
        isVideo: true,
        timestamp: DateTime(2026, 12, 10, 18, 30),
      );
      expect(invite.callerName, 'Alice');
      expect(invite.isVideo, isTrue);
      expect(invite.roomId, 'call_u1_u2');
    });

    testWidgets('IncomingCallBanner renders inside MaterialApp.builder Overlay without No Overlay error',
        (tester) async {
      bool declined = false;
      bool accepted = false;
      final invite = IncomingCallInvite(
        callerId: 'u1',
        callerName: 'Alice',
        roomId: 'call_u1_u2',
        isVideo: true,
        timestamp: DateTime(2026, 12, 10, 18, 30),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: const Scaffold(body: SizedBox.shrink()),
          builder: (context, child) {
            return Stack(
              children: [
                if (child != null) child,
                Positioned.fill(
                  child: Overlay(
                    initialEntries: [
                      OverlayEntry(
                        builder: (_) => Align(
                          alignment: Alignment.topCenter,
                          child: IncomingCallBanner(
                            invite: invite,
                            onDecline: () => declined = true,
                            onAccept: () => accepted = true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      );
      await tester.pump();

      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Incoming Video Call...'), findsOneWidget);
      await tester.tap(find.widgetWithIcon(IconButton, Icons.videocam));
      expect(accepted, isTrue);
      await tester.tap(find.widgetWithIcon(IconButton, Icons.call_end));
      expect(declined, isTrue);
    });
  });
}
