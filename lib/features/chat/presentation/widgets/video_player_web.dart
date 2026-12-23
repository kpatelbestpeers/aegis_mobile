// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
// ignore: avoid_web_libraries_in_flutter
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

int _inlineVideoCounter = 0;

class InlineVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final double height;
  final double width;

  const InlineVideoPlayer({
    super.key,
    required this.videoUrl,
    this.height = 200,
    this.width = 260,
  });

  @override
  State<InlineVideoPlayer> createState() => _InlineVideoPlayerState();
}

class _InlineVideoPlayerState extends State<InlineVideoPlayer> {
  late final String _viewId;

  @override
  void initState() {
    super.initState();
    _inlineVideoCounter++;
    _viewId = 'aegis_chat_video_${_inlineVideoCounter}_${widget.videoUrl.hashCode}';

    ui_web.platformViewRegistry.registerViewFactory(_viewId, (int id) {
      final video = html.VideoElement()
        ..src = widget.videoUrl
        ..controls = true
        ..preload = 'metadata'
        ..setAttribute('playsinline', 'true')
        ..setAttribute('webkit-playsinline', 'true')
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.borderRadius = '12px'
        ..style.backgroundColor = '#0b0f17'
        ..style.objectFit = 'contain';
      return video;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: HtmlElementView(viewType: _viewId),
      ),
    );
  }
}
