import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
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
