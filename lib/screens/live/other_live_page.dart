import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../class/ConcertInfo.dart';
import '../../class/OtherLive.dart';
import '../../l10n/app_localizations.dart';
import '../../navigation/web_paths.dart';
import '../../widgets/web_page_shell.dart';
import '../concert/concert_guest_login.dart';
import '../concert/concert_info_view.dart';

/// 「其他」現場的類型名稱與圖示
(String, IconData) otherLiveKind(AppLocalizations strings, String type) =>
    switch (type) {
      'tv' => (strings.live_tv, Icons.live_tv),
      'guest' => (strings.live_guest, Icons.people_outline),
      _ => (strings.live_event, Icons.festival_outlined),
    };

/// 「其他」現場的曲目頁：與演唱會共用 [ConcertInfoView]，但資訊和曲目在同一頁
class OtherLivePage extends StatefulWidget {
  const OtherLivePage(
      {super.key, required this.liveId, this.guestMode = false});

  final String liveId;
  final bool guestMode;

  @override
  State<OtherLivePage> createState() => _OtherLivePageState();
}

class _OtherLivePageState extends State<OtherLivePage> {
  late final Future<OtherLive?> _live = OtherLive.load(widget.liveId);

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    return Scaffold(
      // 詳細頁會從不同頁面進來，標題列不寫分類名稱，以免看起來像上一頁
      appBar: AppBar(
        actions: [if (widget.guestMode) const ConcertGuestLogin()],
      ),
      body: FutureBuilder<OtherLive?>(
        future: _live,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final live = snapshot.data;
          if (live == null) {
            return Center(child: Text(strings.concert_not_found));
          }
          return WebPageShell(
            maxWidth: 1000,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ConcertInfoView(
              info: live.info,
              posterUrl: live.posterUrl,
              singlePage: true,
              showImages: !widget.guestMode,
              kind: otherLiveKind(strings, live.type),
              onSongTap: _openSong,
            ),
          );
        },
      ),
    );
  }

  /// 開啟歌曲頁並播放這個版本；songs/ 沒有的歌由歌曲頁顯示找不到
  void _openSong(SetlistSong item) {
    if (widget.guestMode) {
      context.go(WebPaths.loginFor(Uri.parse(WebPaths.song(item.song))));
      return;
    }
    // 已經開了歌曲頁就不重複開。不能等 push 結束再解除：
    // 按瀏覽器返回鍵時 push 不會完成，之後就點不動了
    if (ModalRoute.of(context)?.isCurrent == false) return;
    context.push(WebPaths.song(item.song,
        concertId: widget.liveId, occurrence: item.occurrence));
  }
}
