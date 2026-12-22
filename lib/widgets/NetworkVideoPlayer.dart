import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';
import 'package:video_player/video_player.dart';

import '../widgets/VideoPlayerWidget.dart';
import '../class/Concert.dart';

class NetworkVideoPlayer extends StatefulWidget {
  Concert? concert;
  int? index;
  NetworkVideoPlayer({this.concert, this.index});

  @override
  State<NetworkVideoPlayer> createState() =>
      _PageState(concert: concert, index: index);
}

class _PageState extends State<NetworkVideoPlayer> {
  Concert? concert;
  int? index;
  VideoPlayerController? controller;
  _PageState({this.concert, this.index});

  @override
  void initState() {
    super.initState();
    print(
        'Video-current concert year: ${concert!.year}_${concert!.year_index}; song: ${index}');
    //Video Url
    String videoUrl = '';
    if (concert!.year[0] != 'y') {
      videoUrl =
          'https://github.com/kuanyi0226/Nakajima_Miyuki_DataBase/raw/main/Video/Concert/${concert!.year}_${concert!.year_index}/${index}_0.mp4';
    } else {
      videoUrl =
          'https://github.com/kuanyi0226/Nakajima_Miyuki_DataBase/raw/main/Video/Yakai/${concert!.year.substring(1)}_${concert!.year_index}/${index}_0.mp4';
    }
    controller = VideoPlayerController.network(videoUrl)
      ..addListener(() => setState(() {}))
      ..setLooping(true);
    if (kIsWeb) {
      // GitHub 上沒有這支影片時會失敗，由 build 依 hasError 顯示提示
      controller!.initialize().catchError((_) {});
    } else {
      //auto begin
      controller!.initialize().then((_) => controller!.play()).catchError((_) {});
    }
  }

  @override
  void dispose() {
    controller!.dispose();
    super.dispose();
  }

  // 不包 Column：影片要照外框大小縮放（歌曲頁橫向時外框依影片欄寬度而定）
  @override
  Widget build(BuildContext context) => controller!.value.hasError
      ? VideoMessage(
          icon: Icons.videocam_off_outlined,
          text: AppLocalizations.of(context)!.video_unavailable)
      : Container(
          alignment: Alignment.center,
          child: VideoPlayerWidget(controller: controller),
        );
}
