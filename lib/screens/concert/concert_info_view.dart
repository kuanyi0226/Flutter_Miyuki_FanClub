import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';

import '../../class/ConcertInfo.dart';
import '../../materials/colors.dart';
import '../../materials/web_theme.dart';
import '../../widgets/ClubCachedImage.dart';
import '../../widgets/site_footer.dart';

/// 單一演唱會資訊頁：頁首＋「曲目／公演日程／公演資訊」三個分頁。
/// 所有內容來自 [ConcertInfo]（assets/concerts/{id}.json）。
/// [singlePage]（「其他」現場）沒有分頁：封面頁首、介紹和曲目放在同一頁。
class ConcertInfoView extends StatefulWidget {
  const ConcertInfoView({
    super.key,
    required this.info,
    required this.posterUrl,
    required this.onSongTap,
    this.showImages = true,
    this.singlePage = false,
    this.kind,
  });

  final ConcertInfo info;
  final String posterUrl;
  final void Function(SetlistSong song) onSongTap;
  final bool showImages;
  final bool singlePage;

  /// 單頁版標題上方的類型與圖示
  final (String, IconData)? kind;

  @override
  State<ConcertInfoView> createState() => _ConcertInfoViewState();
}

enum _Page { songs, schedule, info }

class _ConcertInfoViewState extends State<ConcertInfoView> {
  final _scroll = ScrollController();
  _Page _page = _Page.songs;

  /// 0 = 總覽，n = Setlist n
  late int _setlistTab = widget.info.setlists.length > 1 ? 0 : 1;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _openSetlist(int no) {
    setState(() {
      _page = _Page.songs;
      _setlistTab = no;
    });
    _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxWidth < 640;
      return CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(0, compact ? 4 : 8, 0, 16),
            sliver: SliverList.list(children: [
              if (widget.singlePage) ...[
                _CoverHeader(
                  showImages: widget.showImages,
                  info: info,
                  posterUrl: widget.posterUrl,
                  kind: widget.kind,
                  compact: compact,
                ),
                if (info.intro.isNotEmpty)
                  _Card(child: _ConcertIntro(text: info.intro)),
              ] else ...[
                _Header(
                  info: info,
                  posterUrl: widget.posterUrl,
                  compact: compact,
                  showImages: widget.showImages,
                ),
                _PageTabs(
                  current: _page,
                  onChanged: (p) => setState(() => _page = p),
                ),
                const SizedBox(height: 16),
              ],
              switch (_page) {
                _Page.songs => _SetlistCard(
                    info: info,
                    tab: _setlistTab,
                    onTab: (t) => setState(() => _setlistTab = t),
                    onSongTap: widget.onSongTap,
                  ),
                _Page.schedule => _ScheduleCard(
                    info: info,
                    compact: compact,
                    onSetlist: _openSetlist,
                  ),
                _Page.info => _InfoSection(
                    info: info,
                    compact: compact,
                    showImages: widget.showImages,
                  ),
              },
            ]),
          ),
          const SliverSiteFooter(),
        ],
      );
    });
  }
}

/* ───────────── 共用 ───────────── */

class _Palette {
  static const text = Color(0xfff4eff6);
  static const muted = yukiWebMuted;
  static const faint = Color(0xff6f7587);
  static const line = yukiWebBorder;
  static const accent = yukiWebAccent;
  static const accentSoft = Color(0xff352a3a);
  static const alt = Color(0xff9cc8e8);
  static const hover = yukiWebSurfaceHigh;
}

/// 依目前語言格式化日期
class _Dates {
  _Dates(BuildContext context)
      : _locale = switch (Localizations.localeOf(context).languageCode) {
          'zh' => 'zh_TW', // 本站中文是繁體，只用 'zh' 會出現「周六」
          _ => Localizations.localeOf(context).toLanguageTag(),
        };

  final String _locale;

  String monthDay(DateTime d) => '${d.month}/${d.day}';
  String weekday(DateTime d) => DateFormat.E(_locale).format(d);
  String full(DateTime d) => DateFormat.yMMMEd(_locale).format(d);

  String period(ConcertInfo info) {
    final a = info.firstDate, b = info.lastDate;
    if (a == null || b == null) return '';
    return a == b ? full(a) : '${full(a)} ～ ${full(b)}';
  }
}

String _songTitle(String id) => id.replaceAll('_', ' ');

class _Card extends StatelessWidget {
  const _Card({required this.child, this.title});

  final Widget child;
  final String? title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        // 用 Material 當底，點擊與滑過的效果才看得到
        child: Material(
          color: yukiWebSurface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: _Palette.line),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                  child: Text(title!,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                const Divider(height: 1, color: _Palette.line),
              ],
              child,
            ],
          ),
        ),
      );
}

/// 列與列之間加分隔線
class _Divided extends StatelessWidget {
  const _Divided({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: _Palette.line),
            children[i],
          ],
        ],
      );
}

/// 左標題、右內容的資料列；手機改成上下排列
class _KeyValues extends StatelessWidget {
  const _KeyValues({required this.rows, required this.compact});

  final List<(String, String)> rows;
  final bool compact;

  @override
  Widget build(BuildContext context) => _Divided(children: [
        for (final (key, value) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: compact
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(key,
                          style: const TextStyle(
                              color: _Palette.faint, fontSize: 12)),
                      Text(value, style: const TextStyle(fontSize: 14)),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 240,
                        child: Text(key,
                            style: const TextStyle(
                                color: _Palette.muted, fontSize: 14)),
                      ),
                      Expanded(
                          child: Text(value,
                              style: const TextStyle(fontSize: 14))),
                    ],
                  ),
          ),
      ]);
}

/* ───────────── 頁首與主分頁 ───────────── */

class _Header extends StatelessWidget {
  const _Header(
      {required this.info,
      required this.posterUrl,
      required this.compact,
      required this.showImages});

  final ConcertInfo info;
  final String posterUrl;
  final bool compact;
  final bool showImages;

  static const _factStyle = TextStyle(color: _Palette.muted, fontSize: 13);
  static const _strong =
      TextStyle(color: _Palette.text, fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final poster = compact ? 80.0 : 112.0;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 12 : 18),
      child: Row(
        children: [
          if (showImages) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: poster,
                height: poster,
                child: ClubCachedImage(
                    url: posterUrl, fit: BoxFit.cover, cacheWidth: 240),
              ),
            ),
            SizedBox(width: compact ? 14 : 20),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (info.kana.isNotEmpty)
                  Text(info.kana,
                      style: const TextStyle(
                          color: _Palette.faint,
                          fontSize: 12,
                          letterSpacing: 1)),
                Text(info.title,
                    style: TextStyle(
                        fontSize: compact ? 26 : 38,
                        fontWeight: FontWeight.w700,
                        height: 1.2)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 18,
                  runSpacing: 2,
                  children: [
                    Text(_Dates(context).period(info), style: _factStyle),
                    Text(l.concert_shows(info.shows.length),
                        style: _factStyle.merge(_strong)),
                    if (info.duration.isNotEmpty)
                      Text.rich(
                          TextSpan(children: [
                            TextSpan(text: '${l.concert_duration} '),
                            TextSpan(text: info.duration, style: _strong),
                          ]),
                          style: _factStyle),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PageTabs extends StatelessWidget {
  const _PageTabs({required this.current, required this.onChanged});

  final _Page current;
  final ValueChanged<_Page> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final labels = {
      _Page.songs: l.concert_tab_songs,
      _Page.schedule: l.concert_tab_schedule,
      _Page.info: l.concert_tab_info,
    };
    return Container(
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: _Palette.line))),
      child: Row(
        children: [
          for (final page in _Page.values)
            _UnderlineTab(
              label: labels[page]!,
              selected: page == current,
              onTap: () => onChanged(page),
              padding: const EdgeInsets.fromLTRB(2, 11, 2, 9),
              margin: const EdgeInsets.only(right: 26),
            ),
        ],
      ),
    );
  }
}

class _UnderlineTab extends StatelessWidget {
  const _UnderlineTab({
    required this.label,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 10),
    this.margin = EdgeInsets.zero,
  });

  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  final EdgeInsets padding;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final color = selected ? _Palette.accent : _Palette.muted;
    return Padding(
      padding: margin,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                  color: selected ? _Palette.accent : Colors.transparent,
                  width: 2),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: TextStyle(color: color, fontSize: 15)),
              if (subtitle != null)
                Text(subtitle!,
                    style: TextStyle(
                        color: selected ? _Palette.accent : _Palette.faint,
                        fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }
}

/* ───────────── 曲目 ───────────── */

class _SetlistCard extends StatelessWidget {
  const _SetlistCard({
    required this.info,
    required this.tab,
    required this.onTab,
    required this.onSongTap,
  });

  final ConcertInfo info;
  final int tab;
  final ValueChanged<int> onTab;
  final void Function(SetlistSong song) onSongTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (info.setlists.length > 1) _tabs(l),
          ...(tab == 0 ? _overview(l) : _setlist(tab)),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _tabs(AppLocalizations l) => _ScrollHintRow(
        selected: tab,
        children: [
          _UnderlineTab(
            label: l.concert_overview,
            selected: tab == 0,
            onTap: () => onTab(0),
          ),
          for (var no = 1; no <= info.setlists.length; no++)
            _UnderlineTab(
              label: info.setlistName(no),
              // 兩場以上才標場數
              subtitle: info.showsOf(no).length >= 2
                  ? l.concert_shows(info.showsOf(no).length)
                  : null,
              selected: tab == no,
              onTap: () => onTab(no),
            ),
        ],
      );

  List<Widget> _overview(AppLocalizations l) {
    final songs = info.overview;
    return [
      for (var i = 0; i < songs.length; i++) ...[
        if (songs[i].section != null) _SectionRow(songs[i].section!),
        _SongRow(
          number: i + 1,
          song: songs[i].song,
          onTap: () => onSongTap(songs[i].song),
          hint: switch (info.partialHint(songs[i])) {
            null => null,
            final h =>
              h.except ? l.concert_except(h.text) : l.concert_only(h.text),
          },
        ),
      ],
    ];
  }

  List<Widget> _setlist(int no) {
    final setlist = info.setlist(no);
    final songs = info.songsOf(no);
    var n = 0;
    return [
      for (final item in setlist.items)
        switch (item.type) {
          SetlistItemType.section => _SectionRow(item.text),
          SetlistItemType.mc => _McRow(item.text),
          SetlistItemType.song => () {
              final song = songs[n++];
              return _SongRow(
                  number: n, song: song, onTap: () => onSongTap(song));
            }(),
        },
    ];
  }
}

/// 橫向分頁列：左右還有內容時在邊緣顯示漸層和箭頭，點箭頭也能捲動
/// （桌面滑鼠不方便橫向拖曳）。目前選取的分頁會自動捲到畫面內。
class _ScrollHintRow extends StatefulWidget {
  const _ScrollHintRow({required this.children, required this.selected});

  final List<Widget> children;
  final int selected;

  @override
  State<_ScrollHintRow> createState() => _ScrollHintRowState();
}

class _ScrollHintRowState extends State<_ScrollHintRow> {
  static const _duration = Duration(milliseconds: 250);

  final _controller = ScrollController();
  final _selectedKey = GlobalKey();
  bool _before = false;
  bool _after = false;

  @override
  void initState() {
    super.initState();
    _revealSelected();
  }

  @override
  void didUpdateWidget(_ScrollHintRow old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _revealSelected();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _revealSelected() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final box = _selectedKey.currentContext?.findRenderObject();
        if (!mounted || box == null || !_controller.hasClients) return;
        // 只捲這一列，不影響整頁的上下位置
        _controller.position
            .ensureVisible(box, alignment: 0.5, duration: _duration);
      });

  bool _update(ScrollMetrics metrics) {
    final before = metrics.extentBefore > 1;
    final after = metrics.extentAfter > 1;
    if (before != _before || after != _after) {
      setState(() {
        _before = before;
        _after = after;
      });
    }
    return false;
  }

  void _page(int direction) {
    final p = _controller.position;
    _controller.animateTo(
      (p.pixels + direction * p.viewportDimension * 0.6)
          .clamp(p.minScrollExtent, p.maxScrollExtent),
      duration: _duration,
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          NotificationListener<ScrollMetricsNotification>(
            onNotification: (n) => _update(n.metrics),
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) => _update(n.metrics),
              child: SingleChildScrollView(
                controller: _controller,
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < widget.children.length; i++)
                      KeyedSubtree(
                        key: i == widget.selected ? _selectedKey : null,
                        child: widget.children[i],
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (_before) _edge(-1),
          if (_after) _edge(1),
        ],
      );

  Widget _edge(int direction) {
    final left = direction < 0;
    final outer = left ? Alignment.centerLeft : Alignment.centerRight;
    return Positioned(
      top: 0,
      bottom: 0,
      left: left ? 0 : null,
      right: left ? null : 0,
      width: 52,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _page(direction),
        child: Container(
          alignment: outer,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: outer,
              end: -outer,
              colors: [
                yukiWebSurface,
                yukiWebSurface,
                yukiWebSurface.withAlpha(0),
              ],
              stops: const [0, 0.45, 1],
            ),
          ),
          child: Icon(left ? Icons.chevron_left : Icons.chevron_right,
              color: _Palette.accent, size: 26),
        ),
      ),
    );
  }
}

const _numberWidth = 32.0;
const _rowPadding = EdgeInsets.symmetric(horizontal: 18, vertical: 10);
const _topLine =
    BoxDecoration(border: Border(top: BorderSide(color: _Palette.line)));

class _SongRow extends StatelessWidget {
  const _SongRow({
    required this.number,
    required this.song,
    required this.onTap,
    this.hint,
  });

  final int number;
  final SetlistSong song;
  final VoidCallback onTap;

  /// 只在部分場次演唱時的提示，例如「僅 12/11」
  final String? hint;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        hoverColor: _Palette.hover,
        child: Container(
          padding: _rowPadding,
          decoration: _topLine,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: _numberWidth,
                child: Text(
                    song.no.isEmpty
                        ? number.toString().padLeft(2, '0')
                        : song.no,
                    style: const TextStyle(
                        color: _Palette.faint,
                        fontSize: 13,
                        fontFamily: 'monospace',
                        height: 1.6)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                          text: _songTitle(
                              song.label.isEmpty ? song.song : song.label),
                          style: TextStyle(
                              fontSize: 15,
                              color: song.poem ? theme_light_blue : null)),
                      if (song.note.isNotEmpty)
                        TextSpan(
                            text: '  ${song.note}',
                            style: const TextStyle(
                                color: _Palette.faint, fontSize: 12.5)),
                    ]),
                    style: const TextStyle(height: 1.5)),
              ),
              if (hint != null) ...[
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(hint!,
                      textAlign: TextAlign.right,
                      style:
                          const TextStyle(color: _Palette.alt, fontSize: 12)),
                ),
              ],
            ],
          ),
        ),
      );
}

/// 段落標題（例如アンコール），橫跨整個卡片寬度
class _SectionRow extends StatelessWidget {
  const _SectionRow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        color: _Palette.accentSoft,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
        child: Text(text,
            style: const TextStyle(
                color: _Palette.accent, fontSize: 12, letterSpacing: 1.2)),
      );
}

/// MC 自成一列：和歌曲列一樣有分隔線，但較矮、字較淡，「MC」放在曲號的位置
class _McRow extends StatelessWidget {
  const _McRow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        decoration: _topLine,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(
              width: _numberWidth,
              child: Text('MC',
                  style: TextStyle(
                      color: _Palette.accent,
                      fontSize: 10.5,
                      letterSpacing: 1,
                      height: 1.9)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: const TextStyle(
                      color: _Palette.faint, fontSize: 12.5, height: 1.6)),
            ),
          ],
        ),
      );
}

/* ───────────── 公演日程 ───────────── */

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({
    required this.info,
    required this.compact,
    required this.onSetlist,
  });

  final ConcertInfo info;
  final bool compact;
  final ValueChanged<int> onSetlist;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final rows = [
      for (final show in info.shows)
        _ShowRow(
          show: show,
          compact: compact,
          // 未確認的場次留白；只有一份曲目表時顯示「曲目」
          setlistLabel: show.setlist == null
              ? null
              : info.setlists.length == 1
                  ? l.concert_tab_songs
                  : info.setlistName(show.setlist!),
          onSetlist: () => onSetlist(show.setlist!),
        ),
    ];
    return _Card(
      child: _Divided(children: [
        if (!compact) const _ScheduleHeader(),
        ...rows,
      ]),
    );
  }
}

/// 電腦版欄寬：日期｜會場｜地點｜曲目表｜備註｜展開
class _Cols {
  static const date = 76.0;
  static const venue = 16;
  static const city = 9;
  static const setlist = 130.0;
  static const note = 10;
  static const gap = 12.0;
}

class _ScheduleHeader extends StatelessWidget {
  const _ScheduleHeader();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    const style = TextStyle(color: _Palette.faint, fontSize: 12);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 9, 18, 9),
      child: Row(children: [
        SizedBox(width: _Cols.date, child: Text(l.concert_date, style: style)),
        const SizedBox(width: _Cols.gap),
        Expanded(flex: _Cols.venue, child: Text(l.concert_venue, style: style)),
        const SizedBox(width: _Cols.gap),
        Expanded(flex: _Cols.city, child: Text(l.concert_city, style: style)),
        const SizedBox(width: _Cols.gap),
        SizedBox(
            width: _Cols.setlist, child: Text(l.concert_setlist, style: style)),
        const SizedBox(width: _Cols.gap),
        Expanded(flex: _Cols.note, child: Text(l.concert_note, style: style)),
        const SizedBox(width: 20),
      ]),
    );
  }
}

class _ShowRow extends StatefulWidget {
  const _ShowRow({
    required this.show,
    required this.compact,
    required this.setlistLabel,
    required this.onSetlist,
  });

  final ConcertShow show;
  final bool compact;

  /// null = 未確認，留白
  final String? setlistLabel;
  final VoidCallback onSetlist;

  @override
  State<_ShowRow> createState() => _ShowRowState();
}

class _ShowRowState extends State<_ShowRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final show = widget.show;
    final dates = _Dates(context);
    final chevron = AnimatedRotation(
      turns: _open ? 0.25 : 0,
      duration: const Duration(milliseconds: 150),
      child: const Icon(Icons.chevron_right, size: 18, color: _Palette.faint),
    );
    final note = Text(show.note,
        style: const TextStyle(color: _Palette.faint, fontSize: 12.5));
    final city = Text(show.city,
        style: const TextStyle(color: _Palette.muted, fontSize: 13));
    final venue = Text(show.venue, style: const TextStyle(fontSize: 14));
    final day =
        Text(dates.monthDay(show.date), style: const TextStyle(fontSize: 14));
    final weekday = Text(dates.weekday(show.date),
        style: const TextStyle(color: _Palette.faint, fontSize: 11.5));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          hoverColor: _Palette.hover,
          child: Padding(
            padding: EdgeInsets.symmetric(
                horizontal: widget.compact ? 14 : 18, vertical: 10),
            child: widget.compact
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: 52,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [day, weekday]),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          venue,
                          city,
                          if (show.note.isNotEmpty) note,
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _setlistButton(),
                    chevron,
                  ])
                : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: _Cols.date,
                      child: Row(children: [
                        day,
                        const SizedBox(width: 4),
                        weekday,
                      ]),
                    ),
                    const SizedBox(width: _Cols.gap),
                    Expanded(flex: _Cols.venue, child: venue),
                    const SizedBox(width: _Cols.gap),
                    Expanded(flex: _Cols.city, child: city),
                    const SizedBox(width: _Cols.gap),
                    SizedBox(
                        width: _Cols.setlist,
                        child: Align(
                            alignment: Alignment.centerLeft,
                            child: _setlistButton())),
                    const SizedBox(width: _Cols.gap),
                    Expanded(flex: _Cols.note, child: note),
                    SizedBox(width: 20, child: chevron),
                  ]),
          ),
        ),
        if (_open) _details(context, show),
      ],
    );
  }

  Widget _setlistButton() {
    final label = widget.setlistLabel;
    if (label == null) return const SizedBox.shrink();
    return InkWell(
      onTap: widget.onSetlist,
      child: Text(label,
          style: const TextStyle(
              color: _Palette.alt,
              fontSize: 13.5,
              decoration: TextDecoration.underline,
              decorationStyle: TextDecorationStyle.dotted,
              decorationColor: _Palette.alt)),
    );
  }

  Widget _details(BuildContext context, ConcertShow show) {
    final l = AppLocalizations.of(context)!;
    final rows = [
      (
        l.concert_doors,
        [show.open, show.start].where((s) => s.isNotEmpty).join(' ／ ')
      ),
      (l.concert_promoter, show.org),
      (l.concert_tickets, show.fees.join('　')),
      (l.concert_address, show.area),
    ].where((r) => r.$2.isNotEmpty);
    final indent = widget.compact ? 74.0 : 18 + _Cols.date + _Cols.gap;
    return Padding(
      padding: EdgeInsets.fromLTRB(indent, 0, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (key, value) in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 96,
                  child: Text(key,
                      style:
                          const TextStyle(color: _Palette.faint, fontSize: 12)),
                ),
                Expanded(
                    child: Text(value,
                        style: const TextStyle(
                            color: _Palette.muted, fontSize: 13))),
              ]),
            ),
        ],
      ),
    );
  }
}

/* ───────────── 公演資訊 ───────────── */

class _InfoSection extends StatelessWidget {
  const _InfoSection({
    required this.info,
    required this.compact,
    required this.showImages,
  });

  final ConcertInfo info;
  final bool compact;
  final bool showImages;

  /// 人數超過這個值就收合
  static const _collapseAfter = 14;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Card(
          title: l.concert_summary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _KeyValues(compact: compact, rows: [
                (l.concert_period, _Dates(context).period(info)),
                (l.concert_show_count, l.concert_shows(info.shows.length)),
                if (info.duration.isNotEmpty)
                  (l.concert_duration, info.duration),
                if (info.production.isNotEmpty)
                  (l.concert_production, info.production),
              ]),
              if (info.intro.trim().isNotEmpty) ...[
                const Divider(height: 1, color: _Palette.line),
                _ConcertIntro(key: ValueKey(info.id), text: info.intro.trim()),
              ],
            ],
          ),
        ),
        for (final group in info.credits) _credits(l, group),
        if (info.goods.isNotEmpty)
          _Card(
              title: l.concert_goods,
              child: _GoodsGrid(info: info, showImages: showImages)),
      ],
    );
  }

  /// JSON 的 group 是原站英文標題；常見的翻譯，其餘照原文
  static String _groupTitle(AppLocalizations l, String group) =>
      switch (group.toUpperCase()) {
        'MUSICIANS' => l.concert_musicians,
        'CAST' => l.concert_cast,
        'STAGE STAFF' => l.concert_staff,
        _ => group,
      };

  Widget _credits(AppLocalizations l, CreditGroup group) {
    final title = _groupTitle(l, group.group);
    final rows = _KeyValues(
        compact: compact,
        rows: [for (final r in group.rows) (r.first, r.last)]);
    if (group.rows.length <= _collapseAfter) {
      return _Card(title: title, child: rows);
    }
    return _Card(
      title: title,
      child: Theme(
        data: ThemeData(
          brightness: Brightness.dark,
          fontFamilyFallback: yukiWebFonts,
        ).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          title: Text(l.concert_people(group.rows.length),
              style: const TextStyle(color: _Palette.muted, fontSize: 14)),
          tilePadding: const EdgeInsets.symmetric(horizontal: 18),
          children: [rows],
        ),
      ),
    );
  }
}

/// 單頁版的頁首：左邊封面，右邊類型、標題，以及日期、會場、地點、主辦（沒有資料就不顯示）
class _CoverHeader extends StatelessWidget {
  const _CoverHeader({
    required this.info,
    required this.posterUrl,
    required this.kind,
    required this.compact,
    required this.showImages,
  });

  final ConcertInfo info;
  final String posterUrl;
  final (String, IconData)? kind;
  final bool compact;
  final bool showImages;

  /// 連續幾天在同一個會場時只列一次
  String _unique(String Function(ConcertShow show) value) =>
      info.shows.map(value).where((v) => v.isNotEmpty).toSet().join('、');

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final size = compact ? 116.0 : 200.0;
    final facts = [
      (Icons.event_outlined, l.concert_date, _Dates(context).period(info)),
      (Icons.location_on_outlined, l.concert_venue, _unique((s) => s.venue)),
      (Icons.map_outlined, l.concert_city, _unique((s) => s.area)),
      (Icons.campaign_outlined, l.concert_promoter, _unique((s) => s.org)),
    ];
    // 還沒有封面或未登入時顯示類型圖示，與「現場」列表相同
    final placeholder = Center(
        child: Icon(kind?.$2 ?? Icons.music_note_outlined,
            size: 40, color: _Palette.accent));
    return Padding(
      padding: EdgeInsets.only(top: compact ? 8 : 16, bottom: compact ? 18 : 24),
      child: Row(
        crossAxisAlignment:
            compact ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Container(
            width: size,
            height: size,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: yukiWebSurface,
              borderRadius: BorderRadius.circular(compact ? 12 : 16),
            ),
            foregroundDecoration: BoxDecoration(
              border: Border.all(color: _Palette.line),
              borderRadius: BorderRadius.circular(compact ? 12 : 16),
            ),
            child: showImages
                ? ClubCachedImage(
                    url: posterUrl,
                    fit: BoxFit.cover,
                    cacheWidth: 512,
                    errorWidget: placeholder,
                  )
                : placeholder,
          ),
          SizedBox(width: compact ? 16 : 28),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (kind case (final label, _)) ...[
                  Text(label,
                      style: const TextStyle(
                          color: _Palette.accent,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                ],
                Text(info.title,
                    style: TextStyle(
                        fontSize: compact ? 21 : 34,
                        fontWeight: FontWeight.w700,
                        height: 1.3)),
                SizedBox(height: compact ? 8 : 14),
                for (final (icon, label, value) in facts)
                  if (value.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(icon,
                                size: 16,
                                color: _Palette.faint,
                                semanticLabel: label),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(value,
                                style: TextStyle(
                                    color: _Palette.muted,
                                    fontSize: compact ? 13 : 14,
                                    height: 1.45)),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConcertIntro extends StatefulWidget {
  const _ConcertIntro({super.key, required this.text});

  final String text;

  @override
  State<_ConcertIntro> createState() => _ConcertIntroState();
}

class _ConcertIntroState extends State<_ConcertIntro> {
  static const _previewLimit = 150;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final characters = widget.text.characters;
    final canExpand = characters.length > _previewLimit;
    final isExpanded = canExpand && _expanded;
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            canExpand && !isExpanded
                ? '${characters.take(_previewLimit)}…'
                : widget.text,
            style: const TextStyle(
              color: _Palette.muted,
              fontSize: 14,
              height: 1.8,
            ),
          ),
          if (canExpand)
            Semantics(
              expanded: isExpanded,
              child: TextButton.icon(
                onPressed: () => setState(() => _expanded = !_expanded),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  alignment: AlignmentDirectional.centerStart,
                ),
                iconAlignment: IconAlignment.end,
                icon: Icon(isExpanded ? Icons.expand_less : Icons.expand_more),
                label: Text(isExpanded
                    ? l.concert_intro_collapse
                    : l.concert_intro_expand),
              ),
            ),
        ],
      ),
    );
  }
}

class _GoodsGrid extends StatelessWidget {
  const _GoodsGrid({required this.info, required this.showImages});

  final ConcertInfo info;
  final bool showImages;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final columns = (c.maxWidth / 180).floor().clamp(2, 6);
        // 整場商品都沒有圖片時（例如早期的夜会），不留空白方塊
        final showGoodsImages =
            showImages && info.goods.any((g) => g.image.isNotEmpty);
        // 用表格讓同一列等高，格線才會對齊
        final cells = [
          for (final g in info.goods)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showGoodsImages) ...[
                    AspectRatio(
                      aspectRatio: 1,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: ColoredBox(
                          color: _Palette.hover,
                          child: g.image.isEmpty
                              ? null
                              : ClubCachedImage(
                                  url: info.goodsImageUrl(g),
                                  fit: BoxFit.cover,
                                  cacheWidth: 400),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Text(g.name,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                  if (g.spec.isNotEmpty)
                    Text(g.spec,
                        style: const TextStyle(
                            color: _Palette.faint, fontSize: 12)),
                  if (g.price.isNotEmpty)
                    Text(g.price,
                        style: const TextStyle(
                            color: _Palette.accent, fontSize: 13)),
                ],
              ),
            ),
        ];
        while (cells.length % columns != 0) {
          cells.add(const Padding(padding: EdgeInsets.zero));
        }
        return Table(
          border: const TableBorder(
            horizontalInside: BorderSide(color: _Palette.line),
            verticalInside: BorderSide(color: _Palette.line),
          ),
          children: [
            for (var i = 0; i < cells.length; i += columns)
              TableRow(children: cells.sublist(i, i + columns)),
          ],
        );
      });
}
