import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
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
  static const _videoRoot =
      'https://raw.githubusercontent.com/kuanyi0226/Yuki_DataBase/main/Video';

  Concert? concert;
  int? index;
  late final String _videoUrl;
  VideoPlayerController? controller;
  bool _handlingError = false;
  bool _retried = false;
  bool _missing = false; // GitHub 上確定沒有這支影片
  bool _failed = false; // 有影片，但這次載不下來
  _PageState({this.concert, this.index});

  @override
  void initState() {
    super.initState();
    print(
        'Video-current concert year: ${concert!.year}_${concert!.year_index}; song: ${index}');
    //Video Url
    // 演唱會 2007、夜会 y1989、其他 o2002
    final year = concert!.year;
    final folder = switch (year[0]) {
      'y' => 'Yakai/${year.substring(1)}',
      'o' => 'Other/${year.substring(1)}',
      _ => 'Concert/$year',
    };
    _videoUrl = '$_videoRoot/${folder}_${concert!.year_index}/${index}_0.mp4';
    _load();
  }

  void _load() {
    final old = controller;
    final current = VideoPlayerController.network(_videoUrl);
    controller = current;
    // 每個播放器只看自己的錯誤，重試時才不會把上一個的錯誤算進來
    current
      ..addListener(() => _onChanged(current))
      ..setLooping(true);
    old?.dispose();
    if (kIsWeb) {
      // 失敗時由 _onChanged 處理
      controller!.initialize().catchError((_) {});
    } else {
      //auto begin
      controller!.initialize().then((_) => controller!.play()).catchError((_) {});
    }
  }

  void _onChanged(VideoPlayerController source) {
    if (!mounted || source != controller) return;
    setState(() {});
    if (source.value.hasError && !_handlingError && !_failed && !_missing) {
      _handleError();
    }
  }

  // 播放器的錯誤分不出「沒有影片」和「網路不穩、GitHub 忙線、手機擋下播放」，
  // 要問過 GitHub，回 404 才算沒有影片；其他情況自動重試一次，再不行才請使用者重試
  Future<void> _handleError() async {
    _handlingError = true;
    int? status;
    try {
      status = (await http
              .head(Uri.parse(_videoUrl))
              .timeout(const Duration(seconds: 10)))
          .statusCode;
    } catch (_) {}
    if (!mounted) return;
    _handlingError = false;
    setState(() {
      if (status == 404) {
        _missing = true;
      } else if (_retried) {
        _failed = true;
      } else {
        _retried = true;
        _load();
      }
    });
  }

  void _retry() => setState(() {
        _failed = false;
        _retried = false;
        _load();
      });

  @override
  void dispose() {
    controller!.dispose();
    super.dispose();
  }

  // 不包 Column：影片要照外框大小縮放（歌曲頁橫向時外框依影片欄寬度而定）
  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    if (_missing) {
      return VideoMessage(
          icon: Icons.videocam_off_outlined, text: strings.video_unavailable);
    }
    if (_failed) {
      return GestureDetector(
        onTap: _retry,
        child:
            VideoMessage(icon: Icons.refresh, text: strings.video_load_failed),
      );
    }
    return Container(
      alignment: Alignment.center,
      child: VideoPlayerWidget(controller: controller),
    );
  }
}
