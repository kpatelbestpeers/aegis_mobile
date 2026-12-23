// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
// ignore: avoid_web_libraries_in_flutter
import 'dart:ui_web' as ui_web;
import 'dart:math';
import 'package:flutter/material.dart';

int _rendererIdCounter = 0;

class AegisVideoRenderer extends ChangeNotifier {
  bool isInitialized = false;
  bool hasVideo = false;
  bool isMuted;
  html.MediaStream? mediaStream;
  html.VideoElement? _videoElement;
  html.AudioElement? _audioElement;
  double _currentGain = 1.0;
  bool _remoteVideoEnabledOverride = true;
  late final String viewId;

  AegisVideoRenderer({this.isMuted = false}) {
    _rendererIdCounter++;
    viewId = 'aegis_webrtc_video_view_${_rendererIdCounter}';
  }

  Future<void> initialize() async {
    if (isInitialized) return;

    ui_web.platformViewRegistry.registerViewFactory(viewId, (int id) {
      final videoElement = html.VideoElement()
        ..autoplay = true
        ..setAttribute('playsinline', 'true')
        ..setAttribute('webkit-playsinline', 'true')
        // Audio is played exclusively through _audioElement for remote peers so
        // audio continues working even when video is disabled or in voice-only calls.
        ..muted = true
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.objectFit = 'cover'
        ..style.border = 'none'
        ..style.borderRadius = '50%'
        ..style.backgroundColor = '#0b0f17';

      if (mediaStream != null) {
        videoElement.srcObject = mediaStream;
        videoElement.play().catchError((_) {});
      }

      _videoElement = videoElement;
      return videoElement;
    });

    if (!isMuted) {
      _audioElement = html.AudioElement()
        ..autoplay = true
        ..controls = false
        ..volume = _currentGain;
      html.document.body?.append(_audioElement!);
    }

    isInitialized = true;
    notifyListeners();
  }

  void _refreshHasVideo() {
    final videoTracks = mediaStream?.getVideoTracks() ?? [];
    final trackActive = videoTracks.isNotEmpty &&
        videoTracks.any((t) => t.enabled == true && t.readyState != 'ended');
    hasVideo = trackActive && _remoteVideoEnabledOverride;
  }

  void setRemoteVideoEnabled(bool enabled) {
    _remoteVideoEnabledOverride = enabled;
    _refreshHasVideo();
    notifyListeners();
  }

  void attachMediaStream(html.MediaStream? stream) {
    mediaStream = stream;
    _refreshHasVideo();

    if (stream != null) {
      for (final vt in stream.getVideoTracks()) {
        vt.onMute.listen((_) {
          _refreshHasVideo();
          notifyListeners();
        });
        vt.onUnmute.listen((_) {
          _refreshHasVideo();
          notifyListeners();
        });
        vt.onEnded.listen((_) {
          _refreshHasVideo();
          notifyListeners();
        });
      }
      stream.onAddTrack.listen((_) {
        _refreshHasVideo();
        if (_videoElement != null) {
          _videoElement!.srcObject = stream;
          _videoElement!.play().catchError((_) {});
        }
        if (_audioElement != null && !isMuted) {
          _audioElement!.srcObject = stream;
          _audioElement!.play().catchError((_) {});
        }
        notifyListeners();
      });
    }

    if (_videoElement != null) {
      _videoElement!.srcObject = stream;
      if (stream != null) {
        _videoElement!.play().catchError((_) {});
      }
    }

    if (_audioElement != null && !isMuted) {
      _audioElement!.srcObject = stream;
      _audioElement!.volume = _currentGain;
      if (stream != null) {
        _audioElement!.play().catchError((_) {});
      }
    }

    notifyListeners();
  }

  void setAudioGain(double gain) {
    _currentGain = gain.clamp(0.0, 1.0);
    if (_audioElement != null && !isMuted) {
      _audioElement!.volume = _currentGain;
    }
  }

  @override
  void dispose() {
    isInitialized = false;
    hasVideo = false;
    if (_videoElement != null) {
      _videoElement!.pause();
      _videoElement!.srcObject = null;
      _videoElement = null;
    }
    if (_audioElement != null) {
      _audioElement!.pause();
      _audioElement!.srcObject = null;
      _audioElement!.remove();
      _audioElement = null;
    }
    mediaStream = null;
    super.dispose();
  }
}

class AegisVideoView extends StatelessWidget {
  final AegisVideoRenderer renderer;
  final bool mirror;
  final Widget? placeholder;

  const AegisVideoView(
    this.renderer, {
    super.key,
    this.mirror = false,
    this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: renderer,
      builder: (context, _) {
        if (!renderer.isInitialized || !renderer.hasVideo) {
          if (placeholder != null) return placeholder!;
          return Container(
            color: Colors.black38,
            child: const Center(
              child: Icon(Icons.videocam_off, color: Colors.white54, size: 28),
            ),
          );
        }

        Widget view = HtmlElementView(viewType: renderer.viewId);
        if (mirror) {
          view = Transform(
            alignment: Alignment.center,
            transform: Matrix4.rotationY(pi),
            child: view,
          );
        }

        return ClipOval(child: view);
      },
    );
  }
}

class AegisWebRtcManager {
  html.MediaStream? localStream;
  bool isAudioMuted = false;
  bool isVideoDisabled = false;
  String? lastMediaError;

  final Map<String, html.RtcPeerConnection> _peerConnections = {};
  final Map<String, html.MediaStream> _remoteStreams = {};
  final Map<String, bool> _remoteDescSet = {};
  final Map<String, List<Map<String, dynamic>>> _pendingIceCandidates = {};

  Future<html.MediaStream?> initializeLocalMedia({bool video = true, bool audio = true}) async {
    lastMediaError = null;
    isVideoDisabled = !video;
    isAudioMuted = !audio;

    final mediaDevices = html.window.navigator.mediaDevices;
    if (mediaDevices == null) {
      final origin = html.window.location.origin;
      lastMediaError =
          'Mic/camera blocked on $origin (secureContext=${html.window.isSecureContext}). '
          'In your main Chrome (not Flutter temp Chrome), add "$origin" to chrome://flags/#unsafely-treat-insecure-origin-as-secure, set Enabled & Relaunch, or open via http://localhost:8080 on host.';
      return null;
    }

    try {
      final stream = await mediaDevices.getUserMedia({
        'audio': audio
            ? {'echoCancellation': true, 'noiseSuppression': true, 'autoGainControl': true}
            : false,
        'video': video ? {'facingMode': 'user', 'width': {'ideal': 640}, 'height': {'ideal': 480}} : false,
      });
      localStream = stream;
      return stream;
    } catch (e) {
      debugPrint('[AegisWebRtcManager] Camera/mic access error: $e');
      if (video) {
        // Fallback to audio-only if camera is unavailable or busy
        try {
          final audioStream = await mediaDevices.getUserMedia({
            'audio': {'echoCancellation': true, 'noiseSuppression': true},
            'video': false,
          });
          localStream = audioStream;
          isVideoDisabled = true;
          lastMediaError = 'Camera unavailable — joined with audio only.';
          return audioStream;
        } catch (err) {
          lastMediaError = 'Microphone/Camera permission denied or unavailable ($err).';
          return null;
        }
      } else {
        lastMediaError = 'Microphone permission denied or unavailable ($e).';
        return null;
      }
    }
  }

  void setAudioMuted(bool muted) {
    isAudioMuted = muted;
    final tracks = localStream?.getAudioTracks() ?? [];
    for (final track in tracks) {
      track.enabled = !muted;
    }
  }

  /// Enables or disables local video; acquires camera dynamically if started as audio-only
  Future<bool> toggleVideoTrack(bool disabled) async {
    isVideoDisabled = disabled;
    final tracks = localStream?.getVideoTracks() ?? [];
    if (tracks.isNotEmpty) {
      for (final track in tracks) {
        track.enabled = !disabled;
      }
      return false; // No renegotiation needed
    }

    if (!disabled) {
      final mediaDevices = html.window.navigator.mediaDevices;
      if (mediaDevices == null) return false;
      try {
        final camStream = await mediaDevices.getUserMedia({
          'audio': false,
          'video': {'facingMode': 'user'},
        });
        final camTracks = camStream.getVideoTracks();
        if (camTracks.isEmpty) return false;
        final videoTrack = camTracks.first;

        if (localStream == null) {
          localStream = camStream;
        } else {
          localStream!.addTrack(videoTrack);
        }

        for (final pc in _peerConnections.values) {
          pc.addTrack(videoTrack, localStream!);
        }
        return true; // Caller should send updated offer to peers
      } catch (e) {
        isVideoDisabled = true;
        lastMediaError = 'Could not access camera: $e';
        return false;
      }
    }
    return false;
  }

  void setVideoDisabled(bool disabled) {
    toggleVideoTrack(disabled);
  }

  Future<void> createPeerConnection(
    String peerId, {
    List<Map<String, dynamic>>? iceServers,
    required Function(html.MediaStream remoteStream) onRemoteStream,
    required Function(Map<String, dynamic> candidate) onIceCandidate,
    Function(String state)? onConnectionStateChange,
  }) async {
    if (_peerConnections.containsKey(peerId)) {
      _peerConnections[peerId]?.close();
    }
    _remoteDescSet[peerId] = false;
    _pendingIceCandidates[peerId] = [];
    _remoteStreams.remove(peerId);

    final effectiveIceServers = (iceServers != null && iceServers.isNotEmpty)
        ? iceServers
        : [
            {'urls': 'stun:stun.l.google.com:19302'},
            {'urls': 'stun:stun1.l.google.com:19302'},
          ];

    final pc = html.RtcPeerConnection({'iceServers': effectiveIceServers});
    _peerConnections[peerId] = pc;

    if (localStream != null) {
      for (final track in localStream!.getTracks()) {
        pc.addTrack(track, localStream!);
      }
    }

    pc.onIceCandidate.listen((event) {
      final c = event.candidate;
      if (c != null && c.candidate != null) {
        onIceCandidate({
          'candidate': c.candidate,
          'sdpMid': c.sdpMid,
          'sdpMLineIndex': c.sdpMLineIndex,
        });
      }
    });

    pc.onIceConnectionStateChange.listen((_) {
      onConnectionStateChange?.call(pc.iceConnectionState ?? 'unknown');
    });

    pc.onTrack.listen((event) {
      final streams = event.streams;
      if (streams != null && streams.isNotEmpty) {
        final stream = streams.first;
        _remoteStreams[peerId] = stream;
        onRemoteStream(stream);
      } else {
        final fallbackStream = _remoteStreams.putIfAbsent(peerId, () => html.MediaStream());
        final track = event.track;
        if (track != null) {
          fallbackStream.addTrack(track);
        }
        onRemoteStream(fallbackStream);
      }
    });
  }

  bool hasPeerConnection(String peerId) => _peerConnections.containsKey(peerId);

  Future<Map<String, dynamic>?> createOffer(String peerId) async {
    final pc = _peerConnections[peerId];
    if (pc == null) return null;

    final desc = await pc.createOffer({
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': true,
    });
    await pc.setLocalDescription({
      'type': desc.type,
      'sdp': desc.sdp,
    });

    return {
      'type': desc.type,
      'sdp': desc.sdp,
    };
  }

  Future<Map<String, dynamic>?> handleOfferAndCreateAnswer(
    String peerId,
    Map<String, dynamic> offerSdp,
  ) async {
    final pc = _peerConnections[peerId];
    if (pc == null) return null;

    await pc.setRemoteDescription({
      'type': offerSdp['type'] ?? 'offer',
      'sdp': offerSdp['sdp'],
    });
    _remoteDescSet[peerId] = true;
    await _flushPendingIceCandidates(peerId);

    final answer = await pc.createAnswer();
    await pc.setLocalDescription({
      'type': answer.type,
      'sdp': answer.sdp,
    });

    return {
      'type': answer.type,
      'sdp': answer.sdp,
    };
  }

  Future<void> handleAnswer(String peerId, Map<String, dynamic> answerSdp) async {
    final pc = _peerConnections[peerId];
    if (pc == null) return;

    await pc.setRemoteDescription({
      'type': answerSdp['type'] ?? 'answer',
      'sdp': answerSdp['sdp'],
    });
    _remoteDescSet[peerId] = true;
    await _flushPendingIceCandidates(peerId);
  }

  Future<void> addIceCandidate(String peerId, Map<String, dynamic> candidateMap) async {
    final pc = _peerConnections[peerId];
    if (pc == null || _remoteDescSet[peerId] != true) {
      _pendingIceCandidates.putIfAbsent(peerId, () => []).add(candidateMap);
      return;
    }

    try {
      final candidate = html.RtcIceCandidate({
        'candidate': candidateMap['candidate'],
        'sdpMid': candidateMap['sdpMid'],
        'sdpMLineIndex': candidateMap['sdpMLineIndex'],
      });
      await pc.addIceCandidate(candidate);
    } catch (e) {
      debugPrint('[AegisWebRtcManager] Failed to add ICE candidate: $e');
    }
  }

  Future<void> _flushPendingIceCandidates(String peerId) async {
    final queued = _pendingIceCandidates.remove(peerId);
    if (queued == null || queued.isEmpty) return;
    for (final candidateMap in queued) {
      await addIceCandidate(peerId, candidateMap);
    }
  }

  void removePeer(String peerId) {
    _remoteDescSet.remove(peerId);
    _pendingIceCandidates.remove(peerId);
    _remoteStreams.remove(peerId);
    final pc = _peerConnections.remove(peerId);
    pc?.close();
  }

  void dispose() {
    for (final pc in _peerConnections.values) {
      pc.close();
    }
    _peerConnections.clear();
    _remoteDescSet.clear();
    _pendingIceCandidates.clear();
    _remoteStreams.clear();

    if (localStream != null) {
      for (final track in localStream!.getTracks()) {
        track.stop();
      }
      localStream = null;
    }
  }
}
