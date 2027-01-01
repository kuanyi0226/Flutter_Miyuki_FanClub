import 'dart:math' as math;

import 'package:animated_background/animated_background.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:project5_miyuki/services/firebase/analytics_service.dart';
import 'package:project5_miyuki/widgets/RatingCard.dart';
import '../class/MiyukiUser.dart';
import '../materials/InitData.dart';
import '../navigation/web_paths.dart';
import '../navigation/web_session.dart';
import '../screens/yakai/yakai_songlist_page.dart';
import '../services/firebase/report_service.dart';
import 'package:provider/provider.dart';
import '../services/string_service.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';
import '../class/Concert.dart';
import '../services/custom_search_delegate.dart';
import 'admin_page.dart';
import 'concert/concert_page.dart' show readConcerts;
import 'concert/songlist_page.dart';
import 'release_page.dart';
import 'web_song_entry.dart';
import '../class/Song.dart';
import '../widgets/NetworkVideoPlayer.dart';
import '../widgets/KanaTitle.dart';
import '../widgets/RubyText.dart';
import '../widgets/VideoPlayerWidget.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';
import '../class/MyDecoder.dart';
import '../class/OtherLive.dart';
import '../materials/colors.dart';
import '../materials/web_theme.dart';
import '../services/translate_service.dart';
import '../widgets/web_page_shell.dart';

/// 歌詞的顯示方式
enum LyricsMode { japanese, chinese, both }

class SongPage extends StatefulWidget {
  Song? song;
  Concert? concert;
  int? song_index;

  final Future<(Concert, int)?> Function()? loadVideo;

  SongPage({
    this.loadVideo,
    this.song,
    this.concert,
    this.song_index,
  });

  @override
  State<SongPage> createState() => _SongPageState(
        song: song,
        concert: concert,
        song_index: song_index,
      );
}

class _SongPageState extends State<SongPage> with TickerProviderStateMixin {
  Song? song;
  Concert? concert;
  int? song_index;
  // 日中對照的各段；沒有中文、或兩邊段落數不同時是 null
  List<({String label, List<LyricsGroup> groups})>? _alignedLyrics;
  // 使用者選過的歌詞顯示方式，換歌時沿用
  static LyricsMode? _chosenLyricsMode;
  static bool? _chosenFurigana;
  List<(String, String)> _readings = [];
  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  _SongPageState({
    this.song,
    this.concert,
    this.song_index,
  });

  @override
  void initState() {
    super.initState();
    _tabController =
        TabController(length: 3, vsync: this, initialIndex: _curr_index - 1);
    //setAnalytics();
    _loadLyrics();
    _loadOtherLives();
  }

  /// 「現場」分頁的代號：2007_0、y1989、o2002_0（「其他」：客串、電視等）
  late List<String> _liveIds = [
    for (final id in song!.live ?? const [])
      if (id != '') id,
  ];
  List<OtherLive> _otherLives = [];

  /// 加上「其他」現場，全部依第一天的日期排列
  Future<void> _loadOtherLives() async {
    try {
      final lives = await OtherLive.ofSong(song!.name);
      if (lives.isEmpty) return;
      if (InitData.concertList.isEmpty) {
        InitData.concertList = await readConcerts();
      }
      if (!mounted) return;
      final dates = {
        ...InitData.yakaiFirstDates,
        for (final concert in InitData.concertList)
          '${concert.year}_${concert.year_index}': concert.firstDate,
        for (final live in lives) live.id: live.toConcert().firstDate,
      };
      // 查不到日期的場次至少依年份
      String date(String id) => dates[id] ?? MyDecoder.yearToConcertYear(id);
      setState(() {
        _otherLives = lives;
        _liveIds = [..._liveIds, for (final live in lives) live.id]
          ..sort((a, b) => date(a).compareTo(date(b)));
      });
    } catch (_) {
      // 讀不到時只顯示原本的演唱會與夜会
    }
  }

  String _liveName(String id) {
    for (final live in _otherLives) {
      if (live.id == id) return live.info.title;
    }
    return MyDecoder.yearToConcertName(id);
  }

  void _loadLyrics() {
    _alignedLyrics = Song.alignLyrics(song!.lyrics_jp, song!.lyrics_cn);
    _readings = Song.readings(song!.furigana);
  }

  /// 有假名表，或歌詞裡有 女(ひと) 這種讀音
  bool get _hasFurigana =>
      _readings.isNotEmpty || Song.hasInlineReading(song!.lyrics_jp);

  /// 漢字上方標假名：預設開
  bool get _showFurigana => _hasFurigana && (_chosenFurigana ?? true);

  bool get _hasChineseLyrics => (song!.lyrics_cn ?? '').trim() != '';

  /// 沒選過時先開日文；沒有中文歌詞的歌一律日文
  LyricsMode get _lyricsMode {
    if (!_hasChineseLyrics) return LyricsMode.japanese;
    final mode = _chosenLyricsMode ?? LyricsMode.japanese;
    return mode == LyricsMode.both && _alignedLyrics == null
        ? LyricsMode.japanese
        : mode;
  }

  Future<void> _editLyrics() async {
    final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => LyricsEditPage(song: song!)));
    if (saved == true && mounted) setState(_loadLyrics);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _showCommentButton.dispose();
    super.dispose();
  }

  Future<void> setAnalytics() async {
    if (_analytics == null) print('Analytics is null: Song page');
    await AnalyticsService.turnOnAnalytics(_analytics);
  }

  //analytics
  Future<void> _commentAnalytics(String action) async {
    await _analytics.logEvent(
        name: 'comment',
        parameters: {"song_name": song!.name, "action": action});
  }

  //bottom navigation
  static const _livesTab = 1;
  static const _releasesTab = 2;
  static const _lyricsTab = 3;
  static const _commentsTab = 4;
  int _curr_index = _livesTab;
  // 橫向的分頁（現場、發行、歌詞，對應 _curr_index 1～3；VIP 高度不夠時多一個留言）
  late TabController _tabController;
  // 橫向左欄的新增留言按鈕是否顯示（見 _onCommentsScroll）
  final _showCommentButton = ValueNotifier(false);

  void _onTap(int index) {
    if (kIsWeb && index == 0) {
      final router = GoRouter.of(context);
      Navigator.of(context).popUntil((route) => route.isFirst);
      router.go(WebPaths.home);
      return;
    }
    setState(() {
      _curr_index = index;
    });
    // 直向用底部按鈕切換時，橫向的分頁列也跟著同步（分頁列沒有留言時維持原分頁）
    if (index > 0 && index <= _tabController.length && _tabController.index != index - 1) {
      _tabController.index = index - 1;
    }
    //back to home
    if (_curr_index == 0) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  //add comment
  Future _createComment() async {
    //user info
    MiyukiUser miyukiUser =
        await MiyukiUser.readUser(InitData.miyukiUser.email!);

    final commentController = TextEditingController();
    commentController.text = '';
    String snackBarString = AppLocalizations.of(context)!.comment_thank;
    return showDialog(
        context: context,
        builder: (context) => AlertDialog(
              scrollable: true,
              title: Text(
                AppLocalizations.of(context)!.comment,
                style: TextStyle(color: theme_purple, fontSize: 20),
              ),
              content: TextField(
                autofocus: true,
                minLines: 2,
                // 不限行數，讓整個對話框捲動：網頁版輸入框內部捲動後，瀏覽器接收點擊的
                // 隱藏輸入框不會跟著捲，手機上點哪裡指標都會跑到別行
                maxLines: null,
                keyboardType: TextInputType.multiline,
                controller: commentController,
                decoration: InputDecoration(
                    hintText: AppLocalizations.of(context)!.type_here),
              ),
              actions: [
                TextButton(
                    onPressed: () {
                      setState(() {
                        if (commentController.text.length >= 16) {
                          if (kIsWeb ||
                              Provider.of<InternetConnectionStatus>(context,
                                      listen: false) ==
                                  InternetConnectionStatus.connected) {
                            final now = DateTime.now();
                            //newComment: uid + userName + sentTime + comment
                            String userName = (miyukiUser.vip == true)
                                ? ('❆' + miyukiUser.name!)
                                : miyukiUser.name!;
                            String newComment = InitData.miyukiUser.uid! +
                                '%%' +
                                userName +
                                '%%' +
                                '${now.timeZoneName}: ${now.year}/${now.month}/${now.day} ${now.hour}:${now.minute}' +
                                '%%' +
                                commentController.text;
                            Song.addComment(song!.name, newComment);

                            if (song!.comment!.elementAt(0) == '') {
                              //every song's comment was init as ''
                              song!.comment!.clear();
                            }
                            song!.comment!.add(newComment);
                            _commentAnalytics("add");

                            Navigator.of(context).pop();
                            snackBarString =
                                AppLocalizations.of(context)!.comment_thank;
                          } else {
                            snackBarString =
                                AppLocalizations.of(context)!.no_wifi;
                            Navigator.of(context).pop();
                          }
                        } else {
                          snackBarString = AppLocalizations.of(context)!
                              .comment_length_error;
                        }
                      });

                      var snackBar = SnackBar(content: Text(snackBarString));
                      ScaffoldMessenger.of(context).showSnackBar(snackBar);
                    },
                    child: Text(
                      AppLocalizations.of(context)!.send,
                      style: TextStyle(color: theme_purple, fontSize: 18),
                    )),
              ],
            ));
  }

  //delete comment
  Future _deleteComment(String deleteComment) async {
    final commentController = TextEditingController();
    commentController.text = '';
    String snackBarString = AppLocalizations.of(context)!.comment_deleted;
    return showDialog(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(
                AppLocalizations.of(context)!.comment_delete,
                style: TextStyle(color: theme_purple, fontSize: 20),
              ),
              content:
                  Text(AppLocalizations.of(context)!.comment_delete_confirm),
              actions: [
                TextButton(
                    onPressed: () {
                      setState(() {
                        if (kIsWeb ||
                            Provider.of<InternetConnectionStatus>(context,
                                    listen: false) ==
                                InternetConnectionStatus.connected) {
                          //delete from firebase
                          Song.deleteComment(song!.name, deleteComment);
                          //delete from current display
                          for (int i = 0; i < song!.comment!.length; i++) {
                            if (song!.comment!.elementAt(i) == deleteComment) {
                              song!.comment!.removeAt(i); //delete comment
                              break;
                            }
                          }
                          //avoid error: don't let the list be empty
                          if (song!.comment!.isEmpty) {
                            song!.comment!.add('');
                          }
                          _commentAnalytics("delete");
                        } else {
                          snackBarString =
                              AppLocalizations.of(context)!.no_wifi;
                        }

                        //finish
                        Navigator.of(context).pop();
                        var snackBar = SnackBar(content: Text(snackBarString));
                        ScaffoldMessenger.of(context).showSnackBar(snackBar);
                      });
                    },
                    child: Text(
                      AppLocalizations.of(context)!.delete,
                      style: TextStyle(color: Colors.red, fontSize: 18),
                    )),
              ],
            ));
  }

  //report comment
  Future _reportComment(String reportComment) async {
    final reportController = TextEditingController();
    reportController.text = '';
    String snackBarString = '';
    return showDialog(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(
                AppLocalizations.of(context)!.comment_report,
                style: TextStyle(color: theme_purple, fontSize: 20),
              ),
              content: TextField(
                controller: reportController,
                decoration:
                    InputDecoration(hintText: 'Describe this comment...'),
              ),
              actions: [
                TextButton(
                    onPressed: () {
                      setState(() {
                        if (kIsWeb ||
                            Provider.of<InternetConnectionStatus>(context,
                                    listen: false) ==
                                InternetConnectionStatus.connected) {
                          if (reportController.text.length >= 15) {
                            String reportString = 'Song Name: ' +
                                song!.name +
                                ';Comment context: ' +
                                reportComment +
                                ';Report Context: ' +
                                reportController.text;
                            ReportService.createReport(
                                sender: InitData.miyukiUser.uid!,
                                type: 'Comment',
                                text: reportString);
                            _commentAnalytics("report");
                            Navigator.of(context).pop();
                            snackBarString =
                                AppLocalizations.of(context)!.comment_received;
                          } else {
                            snackBarString = AppLocalizations.of(context)!
                                .comment_length_error;
                          }
                        } else {
                          snackBarString =
                              AppLocalizations.of(context)!.no_wifi;
                          Navigator.of(context).pop();
                        }

                        var snackBar = SnackBar(content: Text(snackBarString));
                        ScaffoldMessenger.of(context).showSnackBar(snackBar);
                      });
                    },
                    child: Text(
                      AppLocalizations.of(context)!.report,
                      style: TextStyle(color: Colors.red, fontSize: 18),
                    )),
              ],
            ));
  }

  //switch the video
  Future _switchVideo(String concertYear) async {
    if (kIsWeb) {
      final current = song!;
      if (ModalRoute.of(context)?.settings is Page) {
        context.pushReplacement(WebPaths.song(current.name, concertId: concertYear, occurrence: 1),
            extra: (context.read<WebSession>().generation, current));
      } else {
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) =>
            WebSongEntry(songId: current.name, song: current, concertId: concertYear, occurrence: 1)));
      }
      return;
    }
    int newSongIndex = 0;
    Concert? newConcert;
    //get new concert and new song index
    //Concert
    if (concertYear[0] != 'y') {
      newConcert = await Concert.readConcert(concertYear);

      if (newConcert != null) {
        for (int i = 0; i < newConcert.songs!.length; i++) {
          if (newConcert.songs!.elementAt(i).contains(song!.name)) {
            newSongIndex = i + 1; //find song index in new concert
            break;
          }
        }
      }
    }
    //Yakai
    else {
      List<String> newYakaiSongList =
          MyDecoder.getYakaiSongList(yakai: concertYear);
      newConcert = Concert(
        name: MyDecoder.yearToConcertName(concertYear),
        year: concertYear,
        year_index: '0',
        songs: newYakaiSongList,
      );

      for (int i = 0; i < newYakaiSongList.length; i++) {
        if (MyDecoder.songNameToPure(newYakaiSongList.elementAt(i)) ==
            song!.name.trim()) {
          newSongIndex = i + 1;
          break;
        }
      }
    }

    print('Current Concert:' + newConcert.name);
    print('Current song index:' + newSongIndex.toString());

    if (!mounted) return;
    final page = SongPage(
      concert: newConcert,
      song_index: newSongIndex,
      song: song,
    );
    //switch video
    Navigator.pop(context);
    //push without animation
    Navigator.push(
        context,
        PageRouteBuilder(
            transitionDuration: const Duration(seconds: 0),
            pageBuilder: (_, __, ___) => page));
  }

  // 分頁數隨版面改變（旋轉螢幕、縮放視窗）時換一個控制器，盡量停在原本的分頁
  void _setTabCount(int count) {
    if (_tabController.length == count) return;
    final old = _tabController;
    final index = _curr_index >= _livesTab && _curr_index <= count
        ? _curr_index - 1
        : math.min(old.index, count - 1);
    _tabController = TabController(length: count, vsync: this, initialIndex: index);
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  // 影片加 GlobalKey：直向／橫向切換版面時沿用同一個播放器，不會重新載入
  final GlobalKey _videoKey = GlobalKey();

  Widget _buildVideo(double height) => SizedBox(
        height: height,
        child: KeyedSubtree(
          key: _videoKey,
          child: widget.loadVideo != null
              ? _WebConcertVideo(load: widget.loadVideo!)
              : (concert == null) //No video
                  ? _noVideoHint()
                  : NetworkVideoPlayer(
                      //video
                      concert: concert,
                      index: song_index,
                    ),
        ),
      );

  // 還沒選場次（例如從搜尋開啟歌曲）：提示去「現場」挑影片，不要一直轉圈
  Widget _noVideoHint() => VideoMessage(
        icon: Icons.music_video,
        text: _liveIds.isNotEmpty
            ? AppLocalizations.of(context)!.video_choose_live
            : null,
      );

  // 橫向時影片頂端往下留的距離；右邊各分頁第一個元件也留一樣多，兩邊頂端切齊
  // （評分卡外圍、每行歌詞上方本來就各留 8）
  static const _contentTop = 8.0;
  static const _barHeight = 48.0;

  // 左欄：影片（有的話）＋評分卡＋留言一起捲動，新增留言的按鈕在右下角
  Widget _commentsColumn(List<Widget> comments, {double videoHeight = 0}) =>
      Stack(fit: StackFit.expand, children: [
        NotificationListener<Notification>(
          onNotification: (n) => _onCommentsScroll(n, videoHeight),
          // 右欄也有捲動清單，左欄不接頁面的主要捲動控制器，兩邊各捲各的
          child: CustomScrollView(primary: false, slivers: [
            if (videoHeight > 0)
              SliverToBoxAdapter(child: _videoFrame(videoHeight)),
            ...comments,
          ]),
        ),
        Positioned(
          right: 8,
          bottom: 8,
          child: ValueListenableBuilder<bool>(
            valueListenable: _showCommentButton,
            builder: (context, show, child) => AnimatedScale(
              scale: show ? 1 : 0,
              duration: const Duration(milliseconds: 150),
              child: child,
            ),
            child: _addCommentButton(),
          ),
        ),
      ]);

  // 日文／中文／對照的切換、假名開關與譯者；有中文歌詞或假名的歌才顯示
  Widget _lyricsSwitch(LyricsMode mode) {
    final l10n = AppLocalizations.of(context)!;
    final translator = song!.translator ?? '';
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (_hasChineseLyrics) SegmentedButton<LyricsMode>(
          showSelectedIcon: false,
          style: const ButtonStyle(
            visualDensity: VisualDensity(horizontal: -2, vertical: -2),
            padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 12)),
            textStyle: WidgetStatePropertyAll(
                TextStyle(fontSize: 13, fontFamilyFallback: yukiWebFonts)),
          ),
          segments: [
            ButtonSegment(
                value: LyricsMode.japanese, label: Text(l10n.lyrics_japanese)),
            ButtonSegment(
                value: LyricsMode.chinese, label: Text(l10n.lyrics_chinese)),
            if (_alignedLyrics != null)
              ButtonSegment(
                  value: LyricsMode.both, label: Text(l10n.lyrics_both)),
          ],
          selected: {mode},
          onSelectionChanged: (value) =>
              setState(() => _chosenLyricsMode = value.first),
        ),
        if (_hasFurigana && mode != LyricsMode.chinese)
          FilterChip(
            showCheckmark: false,
            shape: const StadiumBorder(),
            visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
            label: Text(l10n.lyrics_furigana),
            labelStyle: const TextStyle(
                fontSize: 13, fontFamilyFallback: yukiWebFonts),
            selected: _showFurigana,
            onSelected: (value) => setState(() => _chosenFurigana = value),
          ),
        if (translator != '' && mode != LyricsMode.japanese)
          Text(l10n.lyrics_translator(translator),
              style: const TextStyle(fontSize: 12, color: yukiWebMuted)),
      ],
    );
  }

  Widget _lyricsView(LyricsMode mode, {required bool panel}) {
    if (mode == LyricsMode.both) return _bilingualLyrics(panel: panel);
    final lines = ((mode == LyricsMode.chinese
                ? song!.lyrics_cn
                : song!.lyrics_jp) ??
            '')
        .split('%');
    if (lines.first == '') {
      return const Center(
        child: Text('歌詞無し No Lyrics', style: TextStyle(fontSize: 18)),
      );
    }
    // 文字樣式要從 Scaffold 裡面取，不能用整頁的 context
    return LayoutBuilder(builder: (context, constraints) {
      final style = _lyricsStyle(DefaultTextStyle.of(context).style,
          constraints.maxWidth, panel: panel);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Padding(
              padding:
                  EdgeInsets.symmetric(horizontal: panel ? 4 : 8, vertical: 8),
              child: _lyricsLine(line, style,
                  japanese: mode == LyricsMode.japanese, oneLine: panel),
            ),
        ],
      );
    });
  }

  // 日中對照：一句日文（主）配一句中文（同樣大小、灰色）。兩句之間緊湊、每組與段落間留白；
  // 夠寬時左日右中，否則上下排
  static const _lyricsTwoColumnWidth = 660.0;
  bool _lyricsTwoColumns(double width, {required bool panel}) =>
      !panel && _alignedLyrics != null && width >= _lyricsTwoColumnWidth;

  Widget _bilingualLyrics({required bool panel}) =>
      LayoutBuilder(builder: (context, constraints) {
        final paragraphs = _alignedLyrics!;
        final twoColumns =
            _lyricsTwoColumns(constraints.maxWidth, panel: panel);
        final jpStyle = _lyricsStyle(
            DefaultTextStyle.of(context).style, constraints.maxWidth,
            panel: panel);
        // 左右兩欄時中文行高與日文（含假名）相同，兩邊才對齊
        final cnStyle = jpStyle.copyWith(
            height: twoColumns && _showFurigana ? 1.5 + RubyText.scale : null,
            color: yukiWebMuted);
        Widget lines(List<String> texts, TextStyle style,
                {bool japanese = false}) =>
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final text in texts)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 1),
                    child: _lyricsLine(text, style,
                        japanese: japanese, oneLine: panel),
                  ),
              ],
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, p) in paragraphs.indexed) ...[
              if (i > 0) const SizedBox(height: 18),
              if (p.label != '')
                Padding(
                  padding: EdgeInsets.fromLTRB(panel ? 4 : 8, 6, 8, 0),
                  child: Text(p.label, style: cnStyle),
                ),
              for (final g in p.groups)
                Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: panel ? 4 : 8, vertical: 7),
                  child: twoColumns
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                                child: lines(g.jp, jpStyle, japanese: true)),
                            const SizedBox(width: 20),
                            Expanded(child: lines(g.cn, cnStyle)),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            lines(g.jp, jpStyle, japanese: true),
                            const SizedBox(height: 2),
                            lines(g.cn, cnStyle),
                          ],
                        ),
                ),
            ],
          ],
        );
      });

  // 整首用同一個字級，縮到最長的句子放得下一行；縮到 _lyricsMinSize 還放不下的句子才單獨處理
  // （橫向面板再縮、直向折行），不讓少數長句拖小整首。日文、中文、對照、開關假名都是同一個大小。
  // 直向時，沒有中文也沒有假名的歌固定用 _lyricsSize。
  static const _lyricsSize = 15.0;
  static const _lyricsMinSize = 11.0;
  TextStyle _lyricsStyle(TextStyle base, double maxWidth,
      {required bool panel}) {
    final style =
        base.copyWith(fontSize: _lyricsSize, letterSpacing: 0, height: 1.5);
    if (!panel && !_hasChineseLyrics && !_hasFurigana) {
      return base.copyWith(fontSize: _lyricsSize);
    }
    final width = _lyricsTwoColumns(maxWidth, panel: panel)
        ? (maxWidth - 36) / 2
        : maxWidth - (panel ? 8 : 16);
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    final widths = <double>[];
    void measure(String line, [double extra = 0]) {
      if (line.trim().isEmpty) return;
      painter.text = TextSpan(text: line, style: style);
      painter.layout();
      widths.add(painter.width + extra + 2);
    }

    for (final line in (song!.lyrics_jp ?? '').split('%')) {
      final (:text, :ruby) = Song.rubyLine(line, _readings);
      // 假名比漢字寬時會把漢字撐開（見 RubyText），一起算進去
      measure(text, [
        for (var i = 0; i < ruby.length; i++)
          if (RubyText.gaps(text, ruby, i) case (final left, final right))
            _lyricsSize * (left + right),
      ].fold(0, (sum, extra) => sum + extra));
    }
    (song!.lyrics_cn ?? '').split('%').forEach(measure);
    painter.dispose();
    final limit = width * _lyricsSize / _lyricsMinSize;
    final fitting = widths.where((w) => w <= limit);
    // 超長句超過一成時整首都用最小字級，大小才不會差太多
    final longest = widths.length - fitting.length > widths.length * 0.1
        ? limit
        : fitting.fold(width, math.max);
    return style.copyWith(fontSize: _lyricsSize * width / longest);
  }

  Widget _lyricsLine(String line, TextStyle style,
      {required bool japanese, bool oneLine = false}) {
    final maxLines = oneLine ? 1 : null;
    final (text: plain, :ruby) = Song.rubyLine(line, _readings);
    final text = japanese && _showFurigana
        ? RubyText(plain, ruby: ruby, style: style, maxLines: maxLines)
        : Text(line, maxLines: maxLines, softWrap: !oneLine, style: style);
    return oneLine
        ? FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: text,
          )
        : text;
  }

  Widget _videoFrame(double height) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(color: Colors.black, child: _buildVideo(height)),
      );

  static const _pageMaxWidth = 1440.0;
  static const _panelGap = 16.0;
  static double _panelWidth(double width) => (width * 0.34).clamp(280.0, 420.0);

  // 影片下方放不放得下完整的評分卡（約 120）加上一則留言的開頭（約 60）。
  // 放不下時評分與留言改放面板的分頁，不要露出被切掉的半張評分卡
  static bool _commentsFitBelowVideo(Size screen) {
    final width = math.min(screen.width - 24, _pageMaxWidth);
    final videoHeight = (width - _panelGap - _panelWidth(width)) * 9 / 16;
    return screen.height - 16 - _barHeight >= videoHeight + 120 + 60;
  }

  // 橫向（VIP）：影片是主角，右邊一塊與畫面同高的面板放分頁內容。
  // 高度不夠（手機橫放、較扁的電腦視窗）：影片盡量放大、左邊不捲動，留言放進面板的分頁。
  // 高度夠（平板、電腦）：影片下方接評分卡與留言。
  Widget _videoLandscapeLayout({
    required bool short,
    required Widget title,
    required VoidCallback onSearch,
    required List<(IconData, String)> tabs,
    required Widget content,
    required List<Widget> comments,
  }) {
    return LayoutBuilder(builder: (context, constraints) {
      const gap = _panelGap;
      final width = constraints.maxWidth;
      final videoSpace = math.max(0.0, constraints.maxHeight - _barHeight);
      final panelMin =
          short ? (width * 0.25).clamp(280.0, 420.0) : _panelWidth(width);
      // 影片維持 16:9；高度不夠時影片縮小，多出來的寬度給面板
      final videoWidth =
          math.max(0.0, math.min(width - gap - panelMin, videoSpace * 16 / 9));
      final videoHeight = videoWidth * 9 / 16;
      final iconColor = Theme.of(context).appBarTheme.iconTheme?.color;
      return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: videoWidth,
          child: Column(children: [
            SizedBox(
              height: _barHeight,
              child: Row(children: [
                Expanded(child: _barTitle(title)),
                IconButton(
                  tooltip: tabs.first.$2,
                  color: iconColor,
                  onPressed: () => _onTap(0),
                  icon: Icon(tabs.first.$1),
                ),
                IconButton(
                  color: iconColor,
                  onPressed: onSearch,
                  icon: const Icon(Icons.search),
                ),
              ]),
            ),
            Expanded(
              child: short
                  ? Center(child: _videoFrame(videoHeight))
                  : _commentsColumn(comments, videoHeight: videoHeight),
            ),
          ]),
        ),
        const SizedBox(width: gap),
        Expanded(child: _sidePanel(tabs, content)),
      ]);
    });
  }

  Widget _sidePanel(List<(IconData, String)> tabs, Widget content) {
    final theme = Theme.of(context);
    return Material(
      color: yukiWebSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: yukiWebBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        SizedBox(
          height: _barHeight,
          child: TabBar(
            controller: _tabController,
            dividerHeight: 0,
            labelPadding: const EdgeInsets.symmetric(horizontal: 2),
            onTap: (index) => _onTap(index + 1),
            tabs: [
              for (final (_, label)
                  in tabs.sublist(_livesTab, _tabController.length + 1))
                Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)))
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: Stack(fit: StackFit.expand, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              // 面板本身已有外框，裡面的卡片只用底色區分、不再加框
              child: Theme(
                data: theme.copyWith(
                  cardTheme: theme.cardTheme.copyWith(
                    color: yukiWebSurfaceHigh,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                child: content,
              ),
            ),
            if (_tabController.index == _commentsTab - 1)
              Positioned(right: 8, bottom: 8, child: _addCommentButton()),
          ]),
        ),
      ]),
    );
  }

  // 橫向（沒有影片）：上方一條工具列；左欄是評分卡＋留言，右欄是現場／發行／歌詞分頁內容
  Widget _landscapeLayout({
    required Widget title,
    required VoidCallback onSearch,
    required List<(IconData, String)> tabs,
    required Widget content,
    required List<Widget> comments,
  }) {
    return LayoutBuilder(builder: (context, constraints) {
      // 左右兩欄之間的距離（太窄時右欄卡片看起來和左欄黏在一起）
      const gap = 28.0;
      final half = (constraints.maxWidth - gap) / 2;
      return Column(children: [
        // 分頁文字的左緣對齊右欄內容的左緣（每個分頁左右各留 10）
        _landscapeBar(half + gap - 10, title, onSearch, tabs),
        const Divider(height: 1),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: half, child: _commentsColumn(comments)),
            const SizedBox(width: gap),
            Expanded(child: content),
          ]),
        ),
      ]);
    });
  }

  // 左欄捲動時決定「＋」要不要顯示：評分卡還在左欄下半部時先藏起來，免得蓋住評分按鈕。
  // 評分卡頂端離左欄底部超過 200（評分卡約 140＋按鈕區 56），或已捲到底，才顯示。
  bool _onCommentsScroll(Notification n, double commentsTop) {
    final metrics = switch (n) {
      ScrollNotification(:final metrics) => metrics,
      ScrollMetricsNotification(:final metrics) => metrics,
      _ => null,
    };
    if (metrics != null) {
      _showCommentButton.value =
          commentsTop - metrics.pixels <= metrics.viewportDimension - 200 ||
              metrics.pixels >= metrics.maxScrollExtent - 1;
    }
    return false;
  }

  // 橫向的返回鍵＋歌名
  Widget _barTitle(Widget title) {
    final appBarTheme = Theme.of(context).appBarTheme;
    final route = ModalRoute.of(context);
    // 與 AppBar 自動顯示返回鍵的條件相同
    final canPop =
        (route?.canPop ?? false) || (route?.impliesAppBarDismissal ?? false);
    return Row(children: [
      if (canPop) BackButton(color: appBarTheme.iconTheme?.color),
      const SizedBox(width: 12),
      Expanded(
        child: DefaultTextStyle.merge(
          style: appBarTheme.titleTextStyle,
          child: title,
        ),
      ),
    ]);
  }

  // 橫向上方工具列（沒有影片）：左邊返回＋歌名，右邊分頁、主頁、搜尋；返回、搜尋的位置與直向相同
  Widget _landscapeBar(double titleWidth, Widget title, VoidCallback onSearch,
      List<(IconData, String)> tabs) {
    final iconColor = Theme.of(context).appBarTheme.iconTheme?.color;
    return SizedBox(
      height: _barHeight,
      child: Row(children: [
        SizedBox(width: titleWidth, child: _barTitle(title)),
        Expanded(
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerHeight: 0,
            labelPadding: const EdgeInsets.symmetric(horizontal: 10),
            onTap: (index) => _onTap(index + 1),
            // 只有現場、發行、歌詞；留言在左欄
            tabs: [
              for (final (_, label) in tabs.sublist(_livesTab, _commentsTab))
                Tab(text: label)
            ],
          ),
        ),
        IconButton(
          tooltip: tabs.first.$2,
          color: iconColor,
          onPressed: () => _onTap(0),
          icon: Icon(tabs.first.$1),
        ),
        IconButton(
          color: iconColor,
          onPressed: onSearch,
          icon: const Icon(Icons.search),
        ),
      ]),
    );
  }

  //Add Comment Button
  Widget _addCommentButton() => FloatingActionButton.small(
        backgroundColor: theme_purple,
        onPressed: _createComment,
        child: Icon(Icons.add),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final screen = MediaQuery.sizeOf(context);
    final landscape = screen.width > screen.height && screen.width >= 600;
    final hasVideo = InitData.miyukiUser.vip != false;
    final videoLandscape = landscape && hasVideo;
    final shortLandscape = videoLandscape && !_commentsFitBelowVideo(screen);
    if (landscape) {
      _setTabCount(shortLandscape ? _commentsTab : _lyricsTab);
    }
    // 橫向時右邊各分頁第一個元件往下留 _contentTop，與影片頂端切齊
    final top = landscape ? _contentTop : 0.0;
    final tabs = [
      (Icons.home, l10n.home),
      (Icons.calendar_month, l10n.lives),
      (Icons.album_outlined, l10n.releases),
      (Icons.lyrics, l10n.lyrics),
      (Icons.comment, l10n.comment),
    ];
    final title = KanaTitle(
      StringService.dashToSpace(song!.name),
      kana: InitData.songKana[song!.name],
      style: TextStyle(fontSize: 18),
    );
    void openSearch() =>
        showSearch(context: context, delegate: CustomSearchDelegate());
    // 評分卡＋留言：直向在留言分頁，橫向在左欄（VIP 高度不夠時在面板的留言分頁）
    final commentSlivers = <Widget>[
      SliverToBoxAdapter(
        child: RatingCard(
          song: song!,
          // 評分卡在影片下方時，左右與影片切齊
          margin: videoLandscape && !shortLandscape
              ? const EdgeInsets.symmetric(vertical: 8)
              : const EdgeInsets.all(8),
        ),
      ),
      (song!.comment!.elementAt(0) != '')
          ? SliverList(
              delegate: SliverChildBuilderDelegate(
                childCount: song!.comment!.length,
                ((context, index) {
                  //0:uid,1:userName,2:sent time,3:comment
                  String rawComment = song!.comment!.elementAt(index);
                  List<String> commentSplit = rawComment.split('%%');
                  bool isMine = (InitData.miyukiUser.uid == commentSplit[0]);
                  return CommentTile(
                    commentRaw: rawComment,
                    // 管理員可以刪除任何人的留言
                    isMyComment: isMine || InitData.miyukiUser.isAdmin,
                    onDelete: () async => _deleteComment(rawComment),
                    onReport: () async => _reportComment(rawComment),
                  );
                }),
              ),
            )
          : SliverToBoxAdapter(
              child: Center(
                child: Text(
                  'コメント無し No Comment',
                  style: TextStyle(fontSize: 18),
                ),
              ),
            ),
      SliverToBoxAdapter(child: SizedBox(height: 30)),
    ];
    final lyricsMode = _lyricsMode;
    // 目前顯示的分頁：橫向依分頁列
    final pane = landscape ? _tabController.index + 1 : _curr_index;
    final content = Column(children: [
              if (!landscape) ...[
                hasVideo ? _buildVideo(245) : Container(height: 4), //No vip
                SizedBox(height: 5),
              ],
              (pane == _livesTab) //bottom bar
                  ? //Live List
                  _liveIds.isNotEmpty
                      ? Expanded(
                          child: ListView.builder(
                              padding: landscape
                                  ? const EdgeInsets.only(top: _contentTop)
                                  : null,
                              itemCount: _liveIds.length,
                              itemBuilder: ((context, index) {
                                //shorten concert name
                                String concertName =
                                    _liveName(_liveIds[index]);

                                return Container(
                                  height: 60,
                                  // 卡片之間留一點距離（只留下方，第一張仍與影片頂端切齊）
                                  margin: const EdgeInsets.only(bottom: 6),
                                  child: GestureDetector(
                                    onTap: () async {
                                      String concertYear = _liveIds[index];
                                      //Others
                                      if (concertYear[0] == 'o') {
                                        context.push(
                                            WebPaths.otherLive(concertYear));
                                        return;
                                      }
                                      //Yakai
                                      if (concertYear[0] == 'y') {
                                        if (kIsWeb) {
                                          context.push(
                                              WebPaths.yakai(concertYear));
                                          return;
                                        }
                                        Navigator.of(context).push(
                                            MaterialPageRoute(
                                                builder: (context) =>
                                                    YakaiSonglistPage(
                                                        yakai_year:
                                                            concertYear)));
                                      } else {
                                        if (kIsWeb) {
                                          context.push(
                                            WebPaths.concert(concertYear),
                                          );
                                          return;
                                        }
                                        //Concert
                                        //Read the concert tapped
                                        Concert tap_concert =
                                            await Concert.readConcert(
                                                concertYear);
                                        //Jump to the correspond concert songlist page
                                        Navigator.of(context).push(
                                            MaterialPageRoute(
                                                builder: (context) =>
                                                    SonglistPage(
                                                      concert: tap_concert,
                                                      concert_type: 'Concert',
                                                    )));
                                      }
                                    },
                                    child: Card(
                                      elevation: 10,
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(10.0),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          //Year（字級小於演唱會名稱，與卡片邊緣留距離）
                                          Card(
                                            color: theme_dark_grey,
                                            margin: const EdgeInsets.only(
                                                left: 12, right: 6),
                                            child: Container(
                                              height: 22,
                                              width: 44,
                                              child: Center(
                                                child: Text(
                                                  MyDecoder.yearToConcertYear(
                                                      _liveIds[index]
                                                          .replaceFirst(
                                                              'o', '')),
                                                  style:
                                                      TextStyle(fontSize: 12),
                                                ),
                                              ),
                                            ),
                                          ),
                                          //Concert Name（欄位較窄時縮短並以 … 結尾）
                                          Flexible(
                                            child: SizedBox(
                                              width: videoLandscape
                                                  ? double.infinity
                                                  : 220,
                                              child: Align(
                                                alignment: videoLandscape
                                                    ? Alignment.centerLeft
                                                    : Alignment.center,
                                                child: Text(
                                                  concertName,
                                                  style: TextStyle(fontSize: 13),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ),
                                          ),
                                          (InitData.miyukiUser.vip == false)
                                              ? Container() //not vip
                                              : IconButton(
                                                  onPressed: () async {
                                                    _switchVideo(
                                                        _liveIds[index]);
                                                  },
                                                  icon: Icon(Icons.music_video))
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              })),
                        )
                      : Padding(
                          padding: EdgeInsets.only(top: top),
                          child: Text(
                            '公演無し No Live',
                            style: TextStyle(fontSize: 18),
                          ),
                        )
                  : (pane == _lyricsTab)
                      ? //Lyrics
                      Expanded(
                          child: SingleChildScrollView(
                            child: Padding(
                              // 橫向：每行歌詞上方本來就留 8，外框頂端不再加距離（沒歌詞、有切換列時補上）
                              padding: landscape
                                  ? EdgeInsets.fromLTRB(videoLandscape ? 4 : 15,
                                      _hasChineseLyrics ||
                                              _hasFurigana ||
                                              (song!.lyrics_jp ?? '') == ''
                                          ? _contentTop
                                          : 0,
                                      videoLandscape ? 4 : 15, 15)
                                  : const EdgeInsets.symmetric(vertical: 15),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (InitData.miyukiUser.isAdmin)
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: TextButton.icon(
                                        onPressed: _editLyrics,
                                        // 鉛筆和歌詞左緣切齊
                                        style: TextButton.styleFrom(
                                          padding: EdgeInsets.fromLTRB(
                                              videoLandscape ? 4 : 8, 8, 8, 8),
                                        ),
                                        icon: const Icon(Icons.edit, size: 18),
                                        label: const Text('編輯歌詞'),
                                      ),
                                    ),
                                  if (_hasChineseLyrics || _hasFurigana)
                                    Padding(
                                      padding: EdgeInsets.fromLTRB(
                                          videoLandscape ? 4 : 8, 0, 0, 8),
                                      child: _lyricsSwitch(lyricsMode),
                                    ),
                                  _lyricsView(lyricsMode,
                                      panel: videoLandscape),
                                ],
                              ),
                            ),
                          ),
                        )
                      : (pane == _releasesTab)
                          ? Expanded(
                              child: Padding(
                              padding: EdgeInsets.only(top: top),
                              child: SongReleaseList(songId: song!.name),
                            ))
                          : // Comment（直向的留言分頁；橫向時在左欄）
                          Expanded(
                              child: CustomScrollView(slivers: commentSlivers),
                            ),
            ]);
    final page = WebPageShell(
      maxWidth: videoLandscape ? _pageMaxWidth : 1200,
      padding: kIsWeb
          ? (landscape
              ? EdgeInsets.fromLTRB(12, videoLandscape ? 8 : 0, 12, 8)
              : const EdgeInsets.symmetric(horizontal: 28, vertical: 18))
          : null,
      child: Stack(
        children: [
          //Background（網頁版不跑每幀重繪的泡泡動畫，避免手機卡頓與耗記憶體）
          if (!kIsWeb)
            AnimatedBackground(
              behaviour: BubblesBehaviour(
                options: BubbleOptions(
                  bubbleCount: 10,
                  maxTargetRadius: 100,
                ),
              ),
              vsync: this,
              child: Container(),
            ),
          videoLandscape
              ? _videoLandscapeLayout(
                  short: shortLandscape,
                  title: title,
                  onSearch: openSearch,
                  tabs: tabs,
                  content: content,
                  comments: commentSlivers,
                )
              : landscape
                  ? _landscapeLayout(
                      title: title,
                      onSearch: openSearch,
                      tabs: tabs,
                      content: content,
                      comments: commentSlivers,
                    )
                  : content,
        ],
      ),
    );
    return Scaffold(
      // 鍵盤（搜尋頁、留言視窗）跳出時不擠壓後面的歌曲頁，換頁淡入淡出時畫面不會跳動
      resizeToAvoidBottomInset: false,
      appBar: landscape
          ? null
          : AppBar(
              title: SizedBox(width: 230, child: title),
              actions: [
                IconButton(
                    onPressed: openSearch, icon: const Icon(Icons.search))
              ],
            ),
      body: landscape ? SafeArea(child: page) : page,

      //Add Comment Button（直向在留言分頁顯示；橫向在左欄右下角）
      floatingActionButton: landscape
          ? null
          : Visibility(
              visible: _curr_index == _commentsTab,
              child: _addCommentButton(),
            ),
      //Bottom Bar（橫向時改成上方工具列的分頁，留言改放左欄）
      bottomNavigationBar: landscape
          ? null
          : BottomNavigationBar(
              type: BottomNavigationBarType.fixed,
              fixedColor: theme_pink,
              currentIndex: _curr_index,
              items: [
                for (final (icon, label) in tabs)
                  BottomNavigationBarItem(icon: Icon(icon), label: label),
              ],
              onTap: (idx) => _onTap(idx),
            ),
    );
  }
}

class CommentTile extends StatefulWidget {
  final String commentRaw;
  final bool isMyComment;
  final VoidCallback onDelete;
  final VoidCallback onReport;

  const CommentTile({
    Key? key,
    required this.commentRaw,
    required this.isMyComment,
    required this.onDelete,
    required this.onReport,
  }) : super(key: key);

  @override
  State<CommentTile> createState() => _CommentTileState();
}

class _CommentTileState extends State<CommentTile> {
  bool _isTranslated = false;
  bool _isLoading = false;
  String? _translatedText;

  @override
  Widget build(BuildContext context) {
    List<String> commentSplit = widget.commentRaw.split('%%');
    String name = commentSplit.elementAt(1);
    String time = commentSplit.elementAt(2);
    String originalText = commentSplit.elementAt(3);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(1.0),
          child: ListTile(
            title: Text(
              name,
              style: (name.isNotEmpty && name[0] == '❆')
                  ? TextStyle(
                      overflow: TextOverflow.ellipsis,
                      fontSize: 18,
                      color: theme_light_blue)
                  : TextStyle(overflow: TextOverflow.ellipsis, fontSize: 18),
            ),
            subtitle: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Time
                Padding(
                  padding: const EdgeInsets.only(top: 2, bottom: 4),
                  child: Text(
                    StringService.commentTimeFix(time),
                    style: TextStyle(fontSize: 10, color: Colors.grey[400]),
                  ),
                ),
                // Comment Text
                Text(
                  _isTranslated ? (_translatedText ?? '') : originalText,
                  style: TextStyle(fontSize: 17, color: Colors.white),
                ),
                // Translate Button
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero, // remove default padding
                      minimumSize: const Size(50, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: _isLoading
                        ? null // cannot press while loading
                        : () async {
                            // Status 1: currently translated -> show original and reset state
                            if (_isTranslated) {
                              setState(() {
                                _isTranslated = false;
                              });
                            }
                            // Status 2: currently original -> translate and show translation
                            else {
                              // if translation doesn't exist, translate iton
                              if (_translatedText == null) {
                                setState(() {
                                  _isLoading = true;
                                });

                                String result =
                                    await TranslateService.translateText(
                                        originalText);

                                if (mounted) {
                                  setState(() {
                                    _translatedText = result;
                                    _isTranslated = true;
                                    _isLoading = false;
                                  });
                                }
                              }
                              // if translation already exists, just show it
                              else {
                                setState(() {
                                  _isTranslated = true;
                                });
                              }
                            }
                          },
                    child: _isLoading
                        ? const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.grey),
                          )
                        : Text(
                            _isTranslated
                                ? "原文を表示(See original)"
                                : "翻訳(Google Translate)",
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey),
                          ),
                  ),
                ),
              ],
            ),
            trailing: widget.isMyComment
                ? IconButton(
                    onPressed: widget.onDelete, icon: const Icon(Icons.delete))
                : IconButton(
                    onPressed: widget.onReport, icon: const Icon(Icons.report)),
          ),
        ),
        const Divider(),
      ],
    );
  }
}


class _WebConcertVideo extends StatefulWidget {
  const _WebConcertVideo({required this.load});
  final Future<(Concert, int)?> Function() load;

  @override
  State<_WebConcertVideo> createState() => _WebConcertVideoState();
}

class _WebConcertVideoState extends State<_WebConcertVideo> {
  late Future<(Concert, int)?> _video = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<(Concert, int)?>(
    future: _video,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(child: IconButton(
          tooltip: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
          icon: const Icon(Icons.refresh),
          onPressed: () => setState(() => _video = widget.load()),
        ));
      }
      final video = snapshot.data;
      return video == null
          ? VideoMessage(
              icon: Icons.videocam_off_outlined,
              text: AppLocalizations.of(context)!.video_unavailable)
          : NetworkVideoPlayer(concert: video.$1, index: video.$2);
    },
  );
}
