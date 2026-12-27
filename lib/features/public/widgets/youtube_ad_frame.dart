import 'dart:html' as html;
import 'dart:ui_web' as ui;
import 'package:flutter/material.dart';

class YoutubeAdFrame extends StatelessWidget {
  static int _nextView = 0;
  final String videoId;
  const YoutubeAdFrame({super.key, required this.videoId});

  @override
  Widget build(BuildContext context) {
    final viewType = 'krm-youtube-${videoId}-${_nextView++}';
    ui.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
      final frame = html.IFrameElement()
        ..src = 'https://www.youtube-nocookie.com/embed/$videoId'
        ..title = 'സമുദായ വീഡിയോ'
        ..allow = 'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share'
        ..allowFullscreen = true
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%';
      return frame;
    });
    return HtmlElementView(viewType: viewType);
  }
}
