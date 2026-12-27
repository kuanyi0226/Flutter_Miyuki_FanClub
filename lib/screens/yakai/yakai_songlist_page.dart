import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../class/ConcertInfo.dart';
import '../../l10n/app_localizations.dart';
import '../../navigation/web_paths.dart';
import '../../widgets/web_page_shell.dart';
import '../concert/concert_info_view.dart';

/// 單一夜会資訊頁：與演唱會共用 [ConcertInfoView]。
/// 曲目來自 MyDecoder 的夜会歌單，日程與公演資訊來自 assets/yakais/{id}.json。
class YakaiSonglistPage extends StatefulWidget {
  const YakaiSonglistPage({super.key, required this.yakai_year});

  /// 夜会代碼，例如 y1989
  final String yakai_year;

  @override
  State<YakaiSonglistPage> createState() => _YakaiSonglistPageState();
}

class _YakaiSonglistPageState extends State<YakaiSonglistPage> {
  late final Future<ConcertInfo?> _info = ConcertInfo.load(widget.yakai_year);

  String get _posterUrl =>
      'https://raw.githubusercontent.com//kuanyi0226/Yuki_DataBase/main/Image/Yakai/${widget.yakai_year.substring(1)}_0/poster.jpg';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('夜会 Yakai')),
        body: FutureBuilder<ConcertInfo?>(
          future: _info,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final info = snapshot.data;
            if (info == null) {
              return Center(
                  child: Text(AppLocalizations.of(context)!.concert_not_found));
            }
            return WebPageShell(
              maxWidth: 1000,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ConcertInfoView(
                info: info,
                posterUrl: _posterUrl,
                onSongTap: _openSong,
              ),
            );
          },
        ),
      );

  void _openSong(SetlistSong item) {
    // 已經開了歌曲頁就不重複開（作法同 OtherLivePage）
    if (ModalRoute.of(context)?.isCurrent == false) return;
    context.push(WebPaths.song(item.song,
        concertId: widget.yakai_year, occurrence: item.occurrence));
  }
}
