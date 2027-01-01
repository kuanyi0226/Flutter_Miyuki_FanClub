import 'package:flutter/material.dart';

import '../class/Concert.dart';
import '../class/MyDecoder.dart';
import '../class/OtherLive.dart';
import '../class/Song.dart';
import '../l10n/app_localizations.dart';
import '../materials/InitData.dart';
import '../navigation/web_paths.dart';
import '../services/string_service.dart';
import '../widgets/KanaTitle.dart';
import 'song_page.dart';

class WebSongEntry extends StatefulWidget {
  const WebSongEntry({
    super.key,
    required this.songId,
    this.concertId,
    this.track,
    this.occurrence,
    this.song,
    this.loadConcert,
    this.readSong = Song.readSong,
  });

  final String songId;
  final String? concertId;
  final int? track;
  final int? occurrence;
  final Song? song;
  final Future<Song> Function(String) readSong;
  final Future<Concert> Function()? loadConcert;

  @override
  State<WebSongEntry> createState() => _WebSongEntryState();
}

class _WebSongEntryState extends State<WebSongEntry> {
  late Future<SongPage?> _page;

  @override
  void initState() {
    super.initState();
    _page = _load();
  }

  Future<SongPage?> _load() async {
    final song = widget.song ?? await widget.readSong(widget.songId);
    if (!mounted) return null;
    final id = widget.concertId;
    final yakai = id != null && RegExp(r'^y[0-9]{4}$').hasMatch(id);
    if (song.name == 'error' && !yakai) return null;
    final other = id != null && WebPaths.otherLiveIdPattern.hasMatch(id);
    if (id == null ||
        (!yakai && !other && !WebPaths.concertIdPattern.hasMatch(id))) {
      return SongPage(song: song);
    }
    final occurrence = widget.occurrence;
    if (yakai || occurrence != null) {
      song.name = widget.songId;
      if (song.author == '') song.author = '中島みゆき';
      if (song.composer == '') song.composer = '中島みゆき';
    }
    return SongPage(
        song: song,
        loadVideo: () async {
          final concert = yakai
              ? Concert(
                  name: MyDecoder.yearToConcertName(id),
                  year: id,
                  year_index: '0',
                  songs: MyDecoder.getYakaiSongList(yakai: id))
              : other
                  ? (await OtherLive.load(id))?.toConcert()
                  : await (widget.loadConcert?.call() ??
                      Concert.readConcert(id));
          if (!mounted || concert == null) return null;
          final track = widget.track ??
              MyDecoder.videoIndex(concert, widget.songId, occurrence ?? 1);
          final entries = concert.songs;
          if (track < 1 || entries == null || track > entries.length)
            return null;
          if (widget.track != null) {
            final entry = entries[track - 1];
            if (entry is! String ||
                MyDecoder.songNameToPure(entry) != widget.songId) return null;
          }
          return (concert, track);
        });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<SongPage?>(
        future: _page,
        builder: (context, snapshot) {
          final page = snapshot.data;
          if (snapshot.connectionState == ConnectionState.done &&
              page != null) {
            return page;
          }
          return Scaffold(
            appBar: AppBar(
                // 與歌曲頁的標題相同，載入完成時不會跳動
                title: SizedBox(
                  width: 230,
                  child: KanaTitle(
                    StringService.dashToSpace(widget.songId),
                    kana: InitData.songKana[widget.songId],
                    style: const TextStyle(fontSize: 18),
                  ),
                )),
            body: Center(
                child: snapshot.connectionState != ConnectionState.done
                    ? const CircularProgressIndicator()
                    : snapshot.hasError
                        ? IconButton(
                            tooltip: MaterialLocalizations.of(context)
                                .refreshIndicatorSemanticLabel,
                            icon: const Icon(Icons.refresh),
                            onPressed: () => setState(() => _page = _load()))
                        : Text(AppLocalizations.of(context)!
                            .concert_song_not_found)),
          );
        },
      );
}
