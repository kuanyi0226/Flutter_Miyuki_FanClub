import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';
import 'package:project5_miyuki/widgets/web_page_shell.dart';

import '../../class/Concert.dart';
import '../../class/ConcertInfo.dart';
import '../../class/MyDecoder.dart';
import '../../class/Song.dart';
import '../../services/string_service.dart';
import '../../navigation/web_paths.dart';
import '../../navigation/web_session.dart';
import '../song_page.dart';
import 'concert_info_view.dart';
import 'concert_guest_login.dart';

/// 單一演唱會資訊頁，資料來自 assets/concerts/{year}_{year_index}.json
class SonglistPage extends StatefulWidget {
  final Concert? concert;
  final String? concert_type;
  final String? concertId;
  final bool guestMode;
  const SonglistPage({
    super.key,
    this.concert,
    this.concertId,
    required this.concert_type,
    this.guestMode = false,
  });

  @override
  State<SonglistPage> createState() => _PageState();
}

class _PageState extends State<SonglistPage> {
  SemanticsHandle? _webSemantics;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) _webSemantics = SemanticsBinding.instance.ensureSemantics();
  }

  @override
  void dispose() {
    _webSemantics?.dispose();
    super.dispose();
  }

  String get _id =>
      widget.concertId ??
      '${widget.concert!.year}_${widget.concert!.year_index}';

  late final Future<ConcertInfo?> _info = ConcertInfo.load(_id).then((info) {
    // 網頁版中日文字型是遇到新字才下載，先排版一次避免切分頁時缺字
    if (info != null) StringService.warmWebFonts(info.texts);
    return info;
  });

  String get _posterUrl =>
      'https://raw.githubusercontent.com//kuanyi0226/Yuki_DataBase/main/Image/${widget.concert_type}/$_id/poster.png';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('コンサート Concert'),
          actions: [if (widget.guestMode) const ConcertGuestLogin()],
        ),
        body: FutureBuilder<ConcertInfo?>(
          future: _info,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final info = snapshot.data;
            // 沒有這場的 JSON（例如歌曲頁連到已移除的演唱會）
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
                showImages: !widget.guestMode,
                onSongTap: _openSong,
              ),
            );
          },
        ),
      );

  Future<void> _openSong(SetlistSong item) async {
    if (kIsWeb && widget.guestMode) {
      // 訪客先交給既有路由登入防護，不在登入前查歌曲或影片資料。
      context.go(WebPaths.loginFor(Uri.parse(WebPaths.song(item.song))));
      return;
    }
    final song = await Song.readSong(item.song);
    if (!mounted) return;
    // 非專場演出時其他歌手的歌不在 songs，提示後停在原頁
    if (song.name == 'error') {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content:
                Text(AppLocalizations.of(context)!.concert_song_not_found)));
      return;
    }
    final videoConcert = await _videoConcert();
    if (!mounted) return;
    final track = _videoIndex(videoConcert, item);
    final page = SongPage(
      concert: videoConcert,
      song_index: track,
      song: Song(
        name: item.song,
        author: song.author != '' ? song.author : '中島みゆき',
        composer: song.composer != '' ? song.composer : '中島みゆき',
        live: song.live,
        lyrics_jp: song.lyrics_jp,
        lyrics_cn: song.lyrics_cn,
        lyrics_en: song.lyrics_en,
        comment: song.comment,
        review_cn: song.review_cn,
        review_en: song.review_en,
        ratings: song.ratings,
      ),
    );
    if (kIsWeb) {
      final session = context.read<WebSession>();
      context.push(
        WebPaths.song(item.song, concertId: _id, track: track),
        extra: (session.generation, page),
      );
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  /// 歌曲頁的影片仍用舊 songs 陣列的位置命名（{位置}_0.mp4），
  /// 沒帶 songs 時讀一次 Firestore concerts/{id} 取得。
  Concert? _videoConcertCache;
  Future<Concert> _videoConcert() async {
    final concert = widget.concert ?? (await _info)!.toConcert();
    if (concert.songs != null) return concert;
    if (_videoConcertCache == null) {
      final read = await Concert.readConcert(_id);
      _videoConcertCache = read.name == 'error' ? concert : read;
    }
    return _videoConcertCache!;
  }

  /// 舊 songs 陣列中第 occurrence 次出現這首歌的位置（1 起算），找不到時取第一次
  int _videoIndex(Concert videoConcert, SetlistSong item) {
    final songs = videoConcert.songs ?? const [];
    var seen = 0, first = 0;
    for (var i = 0; i < songs.length; i++) {
      final String name;
      try {
        name = MyDecoder.songNameToPure(songs[i]);
      } catch (_) {
        continue; // 舊資料格式不符的列直接略過
      }
      if (name != item.song) continue;
      if (first == 0) first = i + 1;
      if (++seen == item.occurrence) return i + 1;
    }
    return first;
  }
}
