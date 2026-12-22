import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../materials/web_theme.dart';
import './BasicOverlayWidget.dart';

class VideoPlayerWidget extends StatelessWidget {
  final VideoPlayerController? controller;

  const VideoPlayerWidget({
    Key? key,
    @required this.controller,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) =>
      controller != null && controller!.value.isInitialized
          ? Container(
              alignment: Alignment.topCenter,
              child: buildVideo(),
            )
          : Container(
              height: 245,
              child: Center(
                child: CircularProgressIndicator(),
              ),
            );
  // 高度由外框決定：直向 245，橫向依影片欄寬度放大
  Widget buildVideo() => Container(
        child: Stack(
          children: [
            buildVideoPlayer(),
            Positioned.fill(child: BasicOverlayWidget(controller: controller!)),
          ],
        ),
      );
  Widget buildVideoPlayer() => AspectRatio(
        aspectRatio: controller!.value.aspectRatio,
        child: VideoPlayer(controller!),
      );
}

/// 影片區沒有影片可播時的提示（還沒選場次、或這場沒有影片）。
class VideoMessage extends StatelessWidget {
  const VideoMessage({super.key, required this.icon, this.text});

  final IconData icon;
  final String? text;

  @override
  Widget build(BuildContext context) => Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: yukiWebSurface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 40, color: yukiWebMuted),
          if (text != null) ...[
            const SizedBox(height: 10),
            Text(
              text!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: yukiWebMuted),
            ),
          ],
        ]),
      );
}
