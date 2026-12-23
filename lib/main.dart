import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/presentation/auth_screen.dart';
import 'features/calls/presentation/spatial_call_canvas.dart';
import 'features/chat/presentation/chat_list_screen.dart';
import 'features/chat/providers/chat_provider.dart';
import 'features/profile/presentation/widgets/user_avatar_widget.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // On plain-HTTP LAN origins (e.g., http://192.168.x.x:8080), browsers disable
  // window.crypto.subtle; force pure-Dart cryptography so keygen & E2EE work seamlessly.
  if (kIsWeb &&
      Uri.base.scheme == 'http' &&
      Uri.base.host != 'localhost' &&
      Uri.base.host != '127.0.0.1') {
    Cryptography.instance = DartCryptography.defaultInstance;
  }

  runApp(const ProviderScope(child: AegisApp()));
}

class AegisApp extends ConsumerWidget {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  const AegisApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final incomingCall = authState.isAuthenticated
        ? ref.watch(chatProvider.select((s) => s.incomingCall))
        : null;

    Widget homeScreen;
    if (!authState.isInitialized) {
      homeScreen = const Scaffold(
        backgroundColor: AppTheme.background,
        body: Center(
          child: CircularProgressIndicator(color: AppTheme.accentCyan),
        ),
      );
    } else if (authState.isAuthenticated) {
      homeScreen = const ChatListScreen();
    } else {
      homeScreen = AuthScreen(initialIsSignUp: authState.savedAccounts.isEmpty);
    }

    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Aegis',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: homeScreen,
      builder: (context, child) {
        return Stack(
          children: [
            if (child != null) child,
            if (incomingCall != null)
              Positioned.fill(
                child: Overlay(
                  initialEntries: [
                    OverlayEntry(
                      builder: (overlayCtx) => Align(
                        alignment: Alignment.topCenter,
                        child: SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                            child: IncomingCallBanner(
                              invite: incomingCall,
                              onDecline: () {
                                ref.read(chatProvider.notifier).sendCallSignal(
                                  signalType: 'call_declined',
                                  roomId: incomingCall.roomId,
                                  isVideo: incomingCall.isVideo,
                                  targetUserId: incomingCall.callerId,
                                  groupId: incomingCall.groupId,
                                );
                                ref.read(chatProvider.notifier).clearIncomingCall();
                              },
                              onAccept: () {
                                final myUserId = ref.read(authProvider).userId ?? '';
                                ref.read(chatProvider.notifier).sendCallSignal(
                                  signalType: 'call_accepted',
                                  roomId: incomingCall.roomId,
                                  isVideo: incomingCall.isVideo,
                                  targetUserId: incomingCall.callerId,
                                  groupId: incomingCall.groupId,
                                );
                                ref.read(chatProvider.notifier).clearIncomingCall();
                                navigatorKey.currentState?.push(
                                  MaterialPageRoute(
                                    builder: (_) => SpatialCallCanvas(
                                      roomId: incomingCall.roomId,
                                      currentUserId: myUserId,
                                      targetPeerNickname: incomingCall.callerName,
                                      targetPeerId: incomingCall.callerId,
                                      groupId: incomingCall.groupId,
                                      initialVideoEnabled: incomingCall.isVideo,
                                      isCaller: false,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class IncomingCallBanner extends StatelessWidget {
  final IncomingCallInvite invite;
  final VoidCallback onDecline;
  final VoidCallback onAccept;

  const IncomingCallBanner({
    super.key,
    required this.invite,
    required this.onDecline,
    required this.onAccept,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.accentCyan, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.65),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            UserAvatarWidget(
              avatarUrl: invite.callerAvatar,
              fallbackText: invite.callerName,
              radius: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    invite.callerName,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        invite.isVideo ? Icons.videocam : Icons.call,
                        size: 13,
                        color: AppTheme.accentNeonGreen,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        invite.isVideo ? 'Incoming Video Call...' : 'Incoming Voice Call...',
                        style: const TextStyle(
                          color: AppTheme.accentNeonGreen,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              style: IconButton.styleFrom(
                backgroundColor: AppTheme.accentRed,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.call_end, size: 20),
              onPressed: onDecline,
            ),
            const SizedBox(width: 8),
            IconButton(
              style: IconButton.styleFrom(
                backgroundColor: AppTheme.accentNeonGreen,
                foregroundColor: Colors.black,
              ),
              icon: Icon(
                invite.isVideo ? Icons.videocam : Icons.call,
                size: 20,
              ),
              onPressed: onAccept,
            ),
          ],
        ),
      ),
    );
  }
}
