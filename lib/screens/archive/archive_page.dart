import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../class/ArchiveItem.dart';
import '../../l10n/app_localizations.dart';
import '../../materials/colors.dart';
import '../../navigation/web_paths.dart';
import '../../widgets/web_page_shell.dart';
import '../concert/concert_guest_login.dart';
import '../release_page.dart';
import 'archive_list.dart';

/// 「資料室」：上排是分類（作品、廣播、電視、電影、活動），下排是分類裡的小標籤；
/// 作品的「專輯」再多一排（全部、原創、精選集、現場、其他）
class ArchivePage extends StatefulWidget {
  const ArchivePage({super.key, this.type, this.guestMode = false});

  final String? type;

  /// 沒有登入也能看，但不顯示圖片
  final bool guestMode;

  @override
  State<ArchivePage> createState() => _ArchivePageState();
}

class _ArchivePageState extends State<ArchivePage>
    with TickerProviderStateMixin {
  late final TabController _typeTab = TabController(
      length: ArchiveType.values.length,
      vsync: this,
      initialIndex: _type.index);
  late final Map<ArchiveType, TabController> _groupTabs = {
    for (final type in ArchiveType.values)
      type: TabController(
          length: type == ArchiveType.releases
              ? ReleaseGroup.values.length + 1 // 最後一個是書籍
              : type.groups.length,
          vsync: this),
  };
  late final TabController _albumTab = TabController(
      length: AlbumGroup.values.length,
      vsync: this,
      initialIndex: AlbumGroup.originals.index); // 專輯預設看原創
  final ScrollController _scroll = ScrollController();

  ArchiveType get _type =>
      ArchiveType.values.asNameMap()[widget.type] ?? ArchiveType.releases;

  @override
  void didUpdateWidget(ArchivePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _typeTab.index = _type.index;
  }

  @override
  void dispose() {
    _typeTab.dispose();
    for (final tab in _groupTabs.values) {
      tab.dispose();
    }
    _albumTab.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// 換標籤只更新目前這一筆網址，與「現場」相同
  void _selectType(int index) {
    Router.neglect(
      context,
      () => context.replace(WebPaths.archives(ArchiveType.values[index].name)),
    );
    _scrollToTop();
  }

  void _selectGroup(int index) {
    setState(() {});
    _scrollToTop();
  }

  void _scrollToTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final groupTab = _groupTabs[_type]!;
    final isBooks = _type == ArchiveType.releases &&
        groupTab.index == ReleaseGroup.values.length;
    final isAlbums = _type == ArchiveType.releases &&
        groupTab.index == ReleaseGroup.albums.index;
    final groupNames = _type == ArchiveType.releases
        ? [
            strings.all,
            strings.release_album,
            strings.release_single,
            strings.release_video,
            strings.archive_books,
          ]
        : [for (final group in _type.groups) archiveLabel(strings, group)];
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.archive),
        actions: [if (widget.guestMode) const ConcertGuestLogin()],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(
              48 * (1 + (groupNames.isEmpty ? 0 : 1) + (isAlbums ? 1 : 0))),
          child: Column(
            children: [
              TabBar(
                onTap: _selectType,
                controller: _typeTab,
                indicatorColor: theme_pink,
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                tabs: [
                  for (final type in ArchiveType.values)
                    _tab(archiveLabel(strings, type.name)),
                ],
              ),
              if (groupNames.isNotEmpty)
                TabBar(
                  key: ValueKey(_type),
                  onTap: _selectGroup,
                  controller: groupTab,
                  indicatorColor: theme_pink,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  tabs: [for (final name in groupNames) _tab(name)],
                ),
              if (isAlbums)
                TabBar(
                  onTap: _selectGroup,
                  controller: _albumTab,
                  indicatorColor: theme_pink,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  tabs: [
                    for (final name in [
                      strings.all,
                      strings.release_original,
                      strings.release_best,
                      strings.lives,
                      strings.live_other,
                    ])
                      _tab(name),
                  ],
                ),
            ],
          ),
        ),
      ),
      body: WebPageShell(
        maxWidth: 1280,
        child: _type == ArchiveType.releases && !isBooks
            ? ReleaseArchiveList(
                group: ReleaseGroup.values[groupTab.index],
                albumGroup: AlbumGroup.values[_albumTab.index],
                showImages: !widget.guestMode,
                controller: _scroll)
            : ArchiveList(
                key: ValueKey(_type),
                type: _type,
                group:
                    _type.groups.isEmpty ? null : _type.groups[groupTab.index],
                showImages: !widget.guestMode,
                controller: _scroll),
      ),
    );
  }

  Widget _tab(String name) =>
      Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(name)));
}
