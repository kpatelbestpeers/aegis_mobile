import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/network/action_cable_client.dart';
import '../../../core/network/webrtc_adapter.dart';
import '../domain/proximity_audio_engine.dart';
import 'widgets/avatar_node.dart';
import 'widgets/co_browsing_canvas.dart';
import '../../auth/providers/auth_provider.dart';
import '../../chat/providers/chat_provider.dart';

class ParticipantState {
  final String peerId;
  String nickname;
  Point<double> position;
  final AegisVideoRenderer renderer;
  String iceState;

  ParticipantState({
    required this.peerId,
    required this.nickname,
    required this.position,
    required this.renderer,
    this.iceState = 'connecting',
  });
}

class SpatialCallCanvas extends ConsumerStatefulWidget {
  final String roomId;
  final String currentUserId;
  final String? targetPeerNickname;
  final String? targetPeerId;
  final String? groupId;
  final bool initialVideoEnabled;
  final bool isCaller;

  const SpatialCallCanvas({
    super.key,
    required this.roomId,
    required this.currentUserId,
    this.targetPeerNickname,
    this.targetPeerId,
    this.groupId,
    this.initialVideoEnabled = true,
    this.isCaller = true,
  });

  @override
  ConsumerState<SpatialCallCanvas> createState() => _SpatialCallCanvasState();
}

class _SpatialCallCanvasState extends ConsumerState<SpatialCallCanvas> {
  Point<double> _myPosition = const Point(180.0, 360.0);
  final AegisWebRtcManager _webrtcManager = AegisWebRtcManager();
  final AegisVideoRenderer _localRenderer = AegisVideoRenderer(isMuted: true);
  final Map<String, ParticipantState> _participants = {};
  List<Map<String, dynamic>> _iceServers = const [];
  StreamSubscription? _signalingSub;
  Timer? _callTimer;
  Timer? _readyDelayTimer;
  int _elapsedSeconds = 0;

  bool _isCoBrowsingOpen = false;
  bool _isMicMuted = false;
  late bool _isVideoDisabled;
  bool _isInitializingMedia = true;
  String? _mediaWarning;
  late final ChatNotifier _chatNotifier;
  late final ActionCableClient _cable;

  @override
  void initState() {
    super.initState();
    _isVideoDisabled = !widget.initialVideoEnabled;
    _chatNotifier = ref.read(chatProvider.notifier);
    _cable = ref.read(actionCableProvider);

    Future.microtask(() {
      _chatNotifier.setActiveCallRoom(widget.roomId);
      if (widget.isCaller && (widget.targetPeerId != null || widget.groupId != null)) {
        _chatNotifier.sendCallSignal(
          signalType: 'incoming_call',
          roomId: widget.roomId,
          isVideo: widget.initialVideoEnabled,
          targetUserId: widget.targetPeerId,
          groupId: widget.groupId,
        );
      }
    });

    _setupMediaAndSignaling();
  }

  Future<void> _setupMediaAndSignaling() async {
    await _localRenderer.initialize();

    // Fetch TURN/STUN credentials in parallel with local media capture
    final turnFuture = _loadIceServers();
    final stream = await _webrtcManager.initializeLocalMedia(
      video: !_isVideoDisabled,
      audio: !_isMicMuted,
    );
    _iceServers = await turnFuture;

    _localRenderer.attachMediaStream(stream);
    if (mounted) {
      setState(() {
        _isInitializingMedia = false;
        _isVideoDisabled = _webrtcManager.isVideoDisabled;
        _mediaWarning = _webrtcManager.lastMediaError;
      });
    }

    _connectToSignaling();
  }

  Future<List<Map<String, dynamic>>> _loadIceServers() async {
    try {
      final creds = await ref.read(apiClientProvider).fetchTurnCredentials();
      final rawList = creds['ice_servers'] as List<dynamic>? ?? [];
      return rawList.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return const [
        {'urls': 'stun:stun.l.google.com:19302'},
        {'urls': 'stun:stun1.l.google.com:19302'},
      ];
    }
  }

  void _startCallTimerIfNeeded() {
    if (_callTimer != null) return;
    _callTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _elapsedSeconds++);
      }
    });
  }

  String _formatDuration(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _connectToSignaling() {
    _cable.subscribeToSignaling(widget.roomId);

    _signalingSub = _cable.signalingStream.listen((event) async {
      final type = event['type'] as String?;
      final senderId = event['sender_id'] as String? ?? event['peer_id'] as String?;
      final targetPeerId = event['target_peer_id'] as String?;
      final peerName = event['peer_name'] as String? ?? event['sender_name'] as String?;

      if (senderId == null || senderId == widget.currentUserId) return;
      if (targetPeerId != null && targetPeerId != widget.currentUserId) return;

      switch (type) {
        case 'peer_joined':
          await _handlePeerJoined(senderId, peerName: peerName);
          break;

        case 'peer_ready':
          await _handlePeerReady(senderId, peerName: peerName);
          break;

        case 'offer':
          final sdp = Map<String, dynamic>.from(event['sdp'] as Map);
          await _handleRemoteOffer(senderId, sdp, peerName: peerName);
          break;

        case 'answer':
          final sdp = Map<String, dynamic>.from(event['sdp'] as Map);
          await _webrtcManager.handleAnswer(senderId, sdp);
          break;

        case 'ice_candidate':
          final candidate = Map<String, dynamic>.from(event['candidate'] as Map);
          await _webrtcManager.addIceCandidate(senderId, candidate);
          break;

        case 'peer_media_state':
          final videoEnabled = event['video_enabled'] as bool? ?? true;
          _participants[senderId]?.renderer.setRemoteVideoEnabled(videoEnabled);
          break;

        case 'spatial_position':
          final x = (event['x'] as num).toDouble();
          final y = (event['y'] as num).toDouble();
          if (_participants.containsKey(senderId)) {
            setState(() {
              _participants[senderId]!.position = Point(x, y);
            });
            _updateSpatialAudioGain(senderId, Point(x, y));
          }
          break;

        case 'peer_left':
          _removeParticipant(senderId);
          break;
      }
    });

    // Notify room of our presence, initial media state, and position
    _readyDelayTimer?.cancel();
    _readyDelayTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      _cable.sendSignalingEvent(
        roomId: widget.roomId,
        action: 'peer_ready',
        data: {},
      );
      _broadcastMediaState();
      _broadcastPosition(_myPosition);
    });
  }

  Future<ParticipantState> _ensureParticipantAndConnection(String peerId, {String? peerName}) async {
    ParticipantState? existing = _participants[peerId];
    if (existing == null) {
      final peerRenderer = AegisVideoRenderer(isMuted: false);
      await peerRenderer.initialize();

      final offsetIndex = _participants.length;
      final defaultPos = Point<double>(180.0 + (offsetIndex * 60), 180.0);

      existing = ParticipantState(
        peerId: peerId,
        nickname: peerName ?? widget.targetPeerNickname ?? 'Peer ${peerId.length > 6 ? peerId.substring(0, 6) : peerId}',
        position: defaultPos,
        renderer: peerRenderer,
      );
      if (mounted) {
        setState(() {
          _participants[peerId] = existing!;
        });
      } else {
        _participants[peerId] = existing;
      }
      _startCallTimerIfNeeded();
    } else if (peerName != null && peerName.isNotEmpty) {
      existing.nickname = peerName;
    }

    if (!_webrtcManager.hasPeerConnection(peerId)) {
      await _webrtcManager.createPeerConnection(
        peerId,
        iceServers: _iceServers,
        onRemoteStream: (remoteStream) {
          existing!.renderer.attachMediaStream(remoteStream);
          _updateSpatialAudioGain(peerId, existing.position);
        },
        onIceCandidate: (candidate) {
          _cable.sendSignalingEvent(
            roomId: widget.roomId,
            action: 'ice_candidate',
            data: {
              'target_peer_id': peerId,
              'candidate': candidate,
            },
          );
        },
        onConnectionStateChange: (iceState) {
          if (mounted && _participants.containsKey(peerId)) {
            setState(() {
              _participants[peerId]!.iceState = iceState;
            });
          }
        },
      );
    }
    return existing;
  }

  bool _shouldInitiateOffer(String peerId) {
    // Deterministic glare prevention: lexicographically larger UUID creates the initial offer
    return widget.currentUserId.compareTo(peerId) > 0;
  }

  Future<void> _handlePeerJoined(String peerId, {String? peerName}) async {
    await _ensureParticipantAndConnection(peerId, peerName: peerName);

    // Announce back so the newly joined peer knows we are already in the room
    _cable.sendSignalingEvent(
      roomId: widget.roomId,
      action: 'peer_ready',
      data: {},
    );
    _broadcastMediaState();
    _broadcastPosition(_myPosition);

    if (_shouldInitiateOffer(peerId)) {
      await _sendOfferToPeer(peerId);
    }
  }

  Future<void> _handlePeerReady(String peerId, {String? peerName}) async {
    final alreadyHadPc = _webrtcManager.hasPeerConnection(peerId);
    await _ensureParticipantAndConnection(peerId, peerName: peerName);

    if (_shouldInitiateOffer(peerId) && !alreadyHadPc) {
      await _sendOfferToPeer(peerId);
    }
  }

  Future<void> _sendOfferToPeer(String peerId) async {
    final offer = await _webrtcManager.createOffer(peerId);
    if (offer != null) {
      _cable.sendSignalingEvent(
        roomId: widget.roomId,
        action: 'offer',
        data: {
          'target_peer_id': peerId,
          'sdp': offer,
        },
      );
    }
  }

  Future<void> _handleRemoteOffer(String peerId, Map<String, dynamic> offerSdp, {String? peerName}) async {
    await _ensureParticipantAndConnection(peerId, peerName: peerName);

    final answer = await _webrtcManager.handleOfferAndCreateAnswer(peerId, offerSdp);
    if (answer != null) {
      _cable.sendSignalingEvent(
        roomId: widget.roomId,
        action: 'answer',
        data: {
          'target_peer_id': peerId,
          'sdp': answer,
        },
      );
    }
  }

  void _removeParticipant(String peerId) {
    final p = _participants.remove(peerId);
    p?.renderer.dispose();
    _webrtcManager.removePeer(peerId);
    if (mounted) {
      setState(() {});
      // In a 1-on-1 call, notify and exit cleanly if peer left after connecting
      if (widget.groupId == null && _participants.isEmpty && _elapsedSeconds > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${p?.nickname ?? 'Peer'} ended the call')),
        );
        Navigator.of(context).maybePop();
      }
    }
  }

  void _updateSpatialAudioGain(String peerId, Point<double> speakerPos) {
    final profile = ProximityAudioEngine.calculateSpatialProfile(
      listenerPos: _myPosition,
      speakerPos: speakerPos,
    );
    _participants[peerId]?.renderer.setAudioGain(profile.gain);
  }

  void _broadcastMediaState() {
    _cable.sendSignalingEvent(
      roomId: widget.roomId,
      action: 'peer_media_state',
      data: {
        'video_enabled': !_isVideoDisabled,
        'audio_enabled': !_isMicMuted,
      },
    );
  }

  @override
  void dispose() {
    _readyDelayTimer?.cancel();
    _callTimer?.cancel();
    _signalingSub?.cancel();
    _cable.sendSignalingEvent(
      roomId: widget.roomId,
      action: 'call_hangup',
      data: {},
    );
    _cable.unsubscribeFromSignaling(widget.roomId);
    if (widget.isCaller && _participants.isEmpty && (widget.targetPeerId != null || widget.groupId != null)) {
      _chatNotifier.sendCallSignal(
        signalType: 'call_ended',
        roomId: widget.roomId,
        isVideo: widget.initialVideoEnabled,
        targetUserId: widget.targetPeerId,
        groupId: widget.groupId,
      );
    }
    Future.microtask(() {
      if (_chatNotifier.mounted) {
        _chatNotifier.setActiveCallRoom(null);
      }
    });
    _webrtcManager.dispose();
    _localRenderer.dispose();
    for (final p in _participants.values) {
      p.renderer.dispose();
    }
    super.dispose();
  }

  void _updateMyPosition(Point<double> newPos) {
    setState(() => _myPosition = newPos);
    _broadcastPosition(newPos);

    for (final p in _participants.values) {
      _updateSpatialAudioGain(p.peerId, p.position);
    }
  }

  void _broadcastPosition(Point<double> pos) {
    _cable.sendSignalingEvent(
      roomId: widget.roomId,
      action: 'spatial_update',
      data: {'x': pos.x, 'y': pos.y},
    );
  }

  void _toggleMic() {
    setState(() {
      _isMicMuted = !_isMicMuted;
      _webrtcManager.setAudioMuted(_isMicMuted);
    });
    _broadcastMediaState();
  }

  Future<void> _toggleVideo() async {
    final nextDisabled = !_isVideoDisabled;
    setState(() => _isVideoDisabled = nextDisabled);

    final needsRenegotiation = await _webrtcManager.toggleVideoTrack(nextDisabled);
    _localRenderer.attachMediaStream(_webrtcManager.localStream);

    if (mounted) {
      setState(() {
        _isVideoDisabled = _webrtcManager.isVideoDisabled;
        _mediaWarning = _webrtcManager.lastMediaError;
      });
    }

    _broadcastMediaState();

    if (needsRenegotiation) {
      for (final peerId in _participants.keys) {
        await _sendOfferToPeer(peerId);
      }
    }
  }

  void _endCall() {
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(
      chatProvider.select((s) => s.callRejectedRoomId),
      (prev, rejectedRoom) {
        if (rejectedRoom == widget.roomId && mounted) {
          _chatNotifier.clearCallRejected();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${widget.targetPeerNickname ?? 'Peer'} declined the call')),
          );
          Navigator.of(context).maybePop();
        }
      },
    );

    final connectedCount = _participants.length;
    final statusLabel = connectedCount == 0
        ? (widget.isCaller ? 'Calling ${widget.targetPeerNickname ?? 'Peer'}...' : 'Connecting...')
        : 'Connected • ${_formatDuration(_elapsedSeconds)}';

    return Scaffold(
      backgroundColor: const Color(0xFF070A0E),
      body: SafeArea(
        child: Stack(
          children: [
            CustomPaint(
              painter: _GridBackgroundPainter(),
              size: Size.infinite,
            ),
            // Header Info
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceElevated.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: connectedCount > 0 ? AppTheme.accentNeonGreen.withOpacity(0.5) : AppTheme.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: connectedCount > 0 ? AppTheme.accentNeonGreen : AppTheme.accentCyan,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${widget.initialVideoEnabled ? 'Video' : 'Voice'} • $statusLabel',
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      _isCoBrowsingOpen ? Icons.close_fullscreen : Icons.picture_in_picture_alt,
                      color: AppTheme.accentCyan,
                    ),
                    tooltip: 'Shared Whiteboard',
                    onPressed: () {
                      setState(() => _isCoBrowsingOpen = !_isCoBrowsingOpen);
                    },
                  ),
                ],
              ),
            ),
            // Media permission / HTTPS warning banner if needed
            if (_mediaWarning != null)
              Positioned(
                top: 64,
                left: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.accentRed.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.accentRed.withOpacity(0.5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: AppTheme.accentRed, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _mediaWarning!,
                          style: const TextStyle(color: AppTheme.textPrimary, fontSize: 11),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 16, color: AppTheme.textSecondary),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => setState(() => _mediaWarning = null),
                      ),
                    ],
                  ),
                ),
              ),
            if (_isInitializingMedia)
              const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: AppTheme.accentCyan),
                    SizedBox(height: 12),
                    Text(
                      'Initializing audio & video...',
                      style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                    ),
                  ],
                ),
              )
            else if (connectedCount == 0)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.accentCyan.withOpacity(0.1),
                        border: Border.all(color: AppTheme.accentCyan.withOpacity(0.4)),
                      ),
                      child: Icon(
                        widget.initialVideoEnabled ? Icons.videocam_rounded : Icons.call_rounded,
                        size: 38,
                        color: AppTheme.accentCyan,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      widget.isCaller
                          ? 'Ringing ${widget.targetPeerNickname ?? 'Peer'}...'
                          : 'Joining call...',
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Drag avatars to adjust 3D proximity audio once connected',
                      style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            // Remote Peer Nodes
            ..._participants.values.map((peer) {
              final spatialProfile = ProximityAudioEngine.calculateSpatialProfile(
                listenerPos: _myPosition,
                speakerPos: peer.position,
              );

              return AvatarNode(
                peerId: peer.peerId,
                label: peer.nickname,
                position: peer.position,
                renderer: peer.renderer,
                spatialProfile: spatialProfile,
                onDragUpdate: (pos) {
                  setState(() => peer.position = pos);
                  _updateSpatialAudioGain(peer.peerId, pos);
                },
              );
            }),
            // Local User Draggable Avatar Node
            AvatarNode(
              peerId: 'me',
              label: 'You (Local)',
              position: _myPosition,
              isLocalUser: true,
              renderer: _localRenderer,
              onDragUpdate: _updateMyPosition,
            ),
            // Picture-in-Picture Co-Browsing Overlay
            if (_isCoBrowsingOpen)
              Positioned(
                left: 20,
                right: 20,
                bottom: 100,
                height: 240,
                child: CoBrowsingCanvas(
                  onSyncEvent: (event) {
                    _cable.sendSignalingEvent(
                      roomId: widget.roomId,
                      action: 'cobrowse_sync',
                      data: event,
                    );
                  },
                ),
              ),
            // Bottom Controls Dock
            Positioned(
              bottom: 20,
              left: 24,
              right: 24,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceElevated.withOpacity(0.92),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: AppTheme.border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.6),
                      blurRadius: 20,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      tooltip: _isMicMuted ? 'Unmute Microphone' : 'Mute Microphone',
                      icon: Icon(
                        _isMicMuted ? Icons.mic_off : Icons.mic,
                        color: _isMicMuted ? AppTheme.accentRed : AppTheme.accentCyan,
                      ),
                      onPressed: _toggleMic,
                    ),
                    IconButton(
                      tooltip: _isVideoDisabled ? 'Enable Video' : 'Disable Video',
                      icon: Icon(
                        _isVideoDisabled ? Icons.videocam_off : Icons.videocam,
                        color: _isVideoDisabled ? AppTheme.accentRed : AppTheme.accentCyan,
                      ),
                      onPressed: _toggleVideo,
                    ),
                    IconButton(
                      tooltip: 'End Call',
                      icon: const Icon(Icons.call_end, color: AppTheme.accentRed),
                      onPressed: _endCall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1B222D).withOpacity(0.4)
      ..strokeWidth = 1.0;

    const gridSize = 40.0;
    for (double x = 0; x < size.width; x += gridSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += gridSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
