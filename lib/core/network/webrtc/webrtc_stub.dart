import 'package:flutter/material.dart';

class AegisVideoRenderer extends ChangeNotifier {
  bool isInitialized = false;
  bool hasVideo = false;
  bool isMuted;
  dynamic mediaStream;

  AegisVideoRenderer({this.isMuted = false});

  Future<void> initialize() async {
    isInitialized = true;
    notifyListeners();
  }

  void setRemoteVideoEnabled(bool enabled) {}

  void attachMediaStream(dynamic stream) {
    mediaStream = stream;
    hasVideo = stream != null;
    notifyListeners();
  }

  void setAudioGain(double gain) {}

  @override
  void dispose() {
    isInitialized = false;
    hasVideo = false;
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
    if (placeholder != null) return placeholder!;
    return Container(
      color: Colors.black26,
      child: const Center(
        child: Icon(Icons.videocam, color: Colors.white70, size: 32),
      ),
    );
  }
}

class AegisWebRtcManager {
  dynamic localStream;
  bool isAudioMuted = false;
  bool isVideoDisabled = false;
  String? lastMediaError;

  Future<dynamic> initializeLocalMedia({bool video = true, bool audio = true}) async {
    return null;
  }

  void setAudioMuted(bool muted) {
    isAudioMuted = muted;
  }

  Future<bool> toggleVideoTrack(bool disabled) async {
    isVideoDisabled = disabled;
    return false;
  }

  void setVideoDisabled(bool disabled) {
    isVideoDisabled = disabled;
  }

  Future<void> createPeerConnection(
    String peerId, {
    List<Map<String, dynamic>>? iceServers,
    required Function(dynamic remoteStream) onRemoteStream,
    required Function(Map<String, dynamic> candidate) onIceCandidate,
    Function(String state)? onConnectionStateChange,
  }) async {}

  bool hasPeerConnection(String peerId) => false;

  Future<Map<String, dynamic>?> createOffer(String peerId) async => null;

  Future<Map<String, dynamic>?> handleOfferAndCreateAnswer(
    String peerId,
    Map<String, dynamic> offerSdp,
  ) async => null;

  Future<void> handleAnswer(String peerId, Map<String, dynamic> answerSdp) async {}

  Future<void> addIceCandidate(String peerId, Map<String, dynamic> candidate) async {}

  void removePeer(String peerId) {}

  void dispose() {}
}
