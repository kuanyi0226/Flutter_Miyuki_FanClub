import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../class/ConcertInfo.dart';
import '../../class/MyDecoder.dart';
import '../../class/OtherLive.dart';
import '../../l10n/app_localizations.dart';
import '../../materials/InitData.dart';
import '../../materials/colors.dart';
import '../../navigation/web_paths.dart';
import '../../widgets/ClubCachedImage.dart';
import '../../widgets/site_footer.dart';
import '../../widgets/web_page_shell.dart';
import '../concert/concert_page.dart' show readConcerts, yearDisplayCheck;

/// 篩選標籤；name 就是網址的 ?type=
enum LiveType { all, concert, yakai, other }

/// 列表上的一場，點擊後開啟各自原本的頁面
typedef _LiveItem = ({
  LiveType type,
  String title,
  String date, // 第一天，yyyy-MM-dd
  String posterUrl,
  String? kind, // 「其他」的類型：guest、tv、event
  String path,
});

/// 「現場」：演唱會、夜会、其他依第一天的日期排在一起
class LivePage extends StatefulWidget {
  const LivePage({super.key, this.type});

  final String? type;

  @override
  State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage> with TickerProviderStateMixin {
  static const _imageRoot =
      'https://raw.githubusercontent.com/kuanyi0226/Yuki_DataBase/main/Image';

  late Future<List<_LiveItem>> _items = _load();
  late final TabController _typeTab = TabController(
      length: LiveType.values.length, vsync: this, initialIndex: _type.index);
  late final TabController _decadeTab = TabController(length: 5, vsync: this);
  final ScrollController _scroll = ScrollController();

  LiveType get _type =>
      LiveType.values.asNameMap()[widget.type] ?? LiveType.all;

  @override
  void didUpdateWidget(LivePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _typeTab.index = _type.index;
  }

  @override
  void dispose() {
    _typeTab.dispose();
    _decadeTab.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<List<_LiveItem>> _load() async {
    if (InitData.concertList.isEmpty || ConcertInfo.isPreview) {
      InitData.concertList = await readConcerts();
    }
    final others = await OtherLive.loadAll();
    final items = <_LiveItem>[
      for (final concert in InitData.concertList)
        (
          type: LiveType.concert,
          title: concert.name,
          date: concert.firstDate ?? concert.year,
          posterUrl:
              '$_imageRoot/Concert/${concert.year}_${concert.year_index}/poster.png',
          kind: null,
          path: WebPaths.concert('${concert.year}_${concert.year_index}'),
        ),
      for (final id in InitData.YAKAIS)
        (
          type: LiveType.yakai,
          title: MyDecoder.yearToConcertName(id),
          date: InitData.yakaiFirstDates[id] ?? id.substring(1),
          posterUrl: '$_imageRoot/Yakai/${id.substring(1)}_0/poster.jpg',
          kind: null,
          path: WebPaths.yakai(id),
        ),
      for (final live in others)
        (
          type: LiveType.other,
          title: live.info.title,
          date: live.toConcert().firstDate!,
          posterUrl: '$_imageRoot/Other/${live.id.substring(1)}/poster.png',
          kind: live.type,
          path: WebPaths.otherLive(live.id),
        ),
    ];
    return items..sort((a, b) => a.date.compareTo(b.date));
  }

  /// 換標籤只更新目前這一筆網址：重新整理會留在同一個標籤，返回鍵直接離開本頁
  void _selectType(int index) {
    final type = LiveType.values[index];
    Router.neglect(
      context,
      () => context.replace(
          WebPaths.lives(type == LiveType.all ? null : type.name)),
    );
    _scrollToTop();
  }

  void _selectDecade(int index) {
    setState(() {});
    _scrollToTop();
  }

  void _scrollToTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  bool _visible(_LiveItem item) => switch (_type) {
        LiveType.all => true,
        LiveType.concert => item.type == LiveType.concert &&
            yearDisplayCheck(item.date.substring(0, 4), _decadeTab.index),
        _ => item.type == _type,
      };

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final showDecades = _type == LiveType.concert;
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.lives),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(showDecades ? 96 : 48),
          child: Column(
            children: [
              TabBar(
                onTap: _selectType,
                controller: _typeTab,
                indicatorColor: theme_pink,
                tabs: [
                  Tab(text: strings.all),
                  Tab(text: strings.concert),
                  Tab(text: strings.yakai),
                  Tab(text: strings.live_other),
                ],
              ),
              if (showDecades)
                TabBar(
                  onTap: _selectDecade,
                  controller: _decadeTab,
                  indicatorColor: theme_pink,
                  tabs: [
                    Tab(text: strings.all),
                    const Tab(text: '1970s'),
                    const Tab(text: '1980s'),
                    const Tab(text: '1990s'),
                    const Tab(text: '2000s'),
                  ],
                ),
            ],
          ),
        ),
      ),
      body: WebPageShell(
        maxWidth: 1280,
        child: FutureBuilder<List<_LiveItem>>(
          future: _items,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: IconButton(
                  tooltip: MaterialLocalizations.of(context)
                      .refreshIndicatorSemanticLabel,
                  icon: const Icon(Icons.refresh),
                  onPressed: () => setState(() => _items = _load()),
                ),
              );
            }
            return _buildList(snapshot.data!.where(_visible).toList());
          },
        ),
      ),
    );
  }

  Widget _buildList(List<_LiveItem> items) => LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = width >= 1100
              ? 4
              : width >= 760
                  ? 3
                  : 2;
          return CustomScrollView(
            controller: _scroll,
            slivers: [
              width < 600
                  ? SliverList.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, index) =>
                          _LiveCard(items[index], compact: true),
                    )
                  : SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: 1.18,
                      ),
                      itemCount: items.length,
                      itemBuilder: (_, index) =>
                          _LiveCard(items[index], compact: false),
                    ),
              const SliverSiteFooter(),
            ],
          );
        },
      );
}

/// 一場的卡片：手機為左圖右文，寬螢幕為上圖下文（與演唱會列表相同）
class _LiveCard extends StatelessWidget {
  const _LiveCard(this.item, {required this.compact});

  final _LiveItem item;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final theme = Theme.of(context).textTheme;
    final (label, icon) = switch (item.kind) {
      'tv' => (strings.live_tv, Icons.live_tv),
      'guest' => (strings.live_guest, Icons.people_outline),
      'event' => (strings.live_event, Icons.festival_outlined),
      _ => (
          item.type == LiveType.yakai ? strings.yakai : strings.concert,
          Icons.music_note_outlined
        ),
    };
    final poster = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ClubCachedImage(
        key: ValueKey(item.posterUrl),
        url: item.posterUrl,
        fit: BoxFit.contain,
        cacheWidth: compact ? 180 : 560,
        // 還沒有封面的場次（例如尚未演出）顯示分類圖示
        errorWidget: Center(child: Icon(icon, size: 40, color: theme_purple)),
      ),
    );
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text('${item.date.replaceAll('-', '.')}　$label',
            style: theme.bodySmall),
      ],
    );
    return Card(
      key: ValueKey(item.path),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.push(item.path),
        child: Padding(
          padding: EdgeInsets.all(compact ? 12 : 14),
          child: compact
              ? Row(
                  children: [
                    SizedBox(width: 82, height: 82, child: poster),
                    const SizedBox(width: 14),
                    Expanded(child: text),
                    const Icon(Icons.chevron_right),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SizedBox(width: double.infinity, child: poster),
                    ),
                    const SizedBox(height: 12),
                    text,
                  ],
                ),
        ),
      ),
    );
  }
}
