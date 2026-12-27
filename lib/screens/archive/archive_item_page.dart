import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../class/ArchiveItem.dart';
import '../../l10n/app_localizations.dart';
import '../../materials/colors.dart';
import '../../navigation/web_paths.dart';
import '../../widgets/site_footer.dart';
import '../../widgets/web_page_shell.dart';
import '../concert/concert_guest_login.dart';
import 'archive_list.dart';

/// 「資料室」的詳細頁：上方是基本資料，下方列出每次播出、上映或公演
class ArchiveItemPage extends StatefulWidget {
  const ArchiveItemPage(
      {super.key,
      required this.type,
      required this.itemId,
      this.guestMode = false});

  final String type;
  final String itemId;

  /// 沒有登入也能看，但不顯示圖片
  final bool guestMode;

  @override
  State<ArchiveItemPage> createState() => _ArchiveItemPageState();
}

class _ArchiveItemPageState extends State<ArchiveItemPage> {
  /// 次數多的節目才用年份標籤分開，其他一頁列完
  static const _maxWithoutYears = 40;

  late final Future<(ArchiveItem, List<ArchiveEntry>)?> _data = _load();
  int _yearIndex = 0;

  Future<(ArchiveItem, List<ArchiveEntry>)?> _load() async {
    final type = ArchiveType.values.asNameMap()[widget.type];
    if (type == null) return null;
    final item = (await ArchiveItem.load(type))
        .where((item) => item.id == widget.itemId)
        .firstOrNull;
    return item == null ? null : (item, await item.loadEntries());
  }

  void _openSong(String songId) {
    // 已經開了歌曲頁就不重複開（見 other_live_page.dart）
    if (ModalRoute.of(context)?.isCurrent == false) return;
    context.push(WebPaths.song(songId));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(archiveLabel(strings, widget.type)),
        actions: [if (widget.guestMode) const ConcertGuestLogin()],
      ),
      body: WebPageShell(
        maxWidth: 840,
        child: FutureBuilder<(ArchiveItem, List<ArchiveEntry>)?>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final data = snapshot.data;
            if (data == null) {
              return Center(child: Text(strings.archive_not_found));
            }
            return _buildContent(data.$1, data.$2);
          },
        ),
      ),
    );
  }

  Widget _buildContent(ArchiveItem item, List<ArchiveEntry> entries) {
    final years = entries.length > _maxWithoutYears
        ? {for (final entry in entries) entry.year}.toList()
        : const <String>[];
    final visible = years.isEmpty
        ? entries
        : entries.where((entry) => entry.year == years[_yearIndex]).toList();
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
            child: _ItemHeader(item,
                type: ArchiveType.values.byName(widget.type),
                showImages: !widget.guestMode,
                onSongTap: _openSong)),
        if (years.isNotEmpty)
          SliverToBoxAdapter(
            child: DefaultTabController(
              length: years.length,
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: theme_pink,
                onTap: (index) => setState(() => _yearIndex = index),
                tabs: [for (final year in years) Tab(text: year)],
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 10)),
        SliverList.builder(
          key: ValueKey(_yearIndex),
          itemCount: visible.length,
          itemBuilder: (_, index) => _EntryCard(visible[index],
              peopleLabel: archiveLabel(AppLocalizations.of(context)!,
                  widget.type == 'radio' ? 'guest' : 'appear'),
              showImages: !widget.guestMode,
              onSongTap: _openSong),
        ),
        const SliverSiteFooter(),
      ],
    );
  }
}

class _ItemHeader extends StatelessWidget {
  const _ItemHeader(this.item,
      {required this.type, required this.showImages, required this.onSongTap});

  final ArchiveItem item;
  final ArchiveType type;
  final bool showImages;
  final ValueChanged<String> onSongTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final theme = Theme.of(context).textTheme;
    final facts = [
      (strings.archive_date, item.period),
      if (item.place != null)
        (
          type == ArchiveType.releases
              ? strings.archive_publisher
              : strings.archive_place,
          item.place!
        ),
      if (item.time != null) (strings.archive_time, item.time!),
      if (item.countLabel != null) (strings.archive_count, item.countLabel!),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (showImages && item.cover != null) ...[
              ArchiveCover(item.cover!,
                  width: type.wideCover ? 144 : 120, wide: type.wideCover),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title, style: theme.headlineSmall),
                  if (item.tags.isNotEmpty) ArchiveTags(item.tags),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (label, value) in facts)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 104,
                              child: Text(label, style: theme.bodySmall),
                            ),
                            Expanded(child: Text(value)),
                          ],
                        ),
                      ),
                    if (item.note != null) Text(item.note!),
                    if (item.about != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(item.about!, style: theme.bodyMedium),
                      ),
                  ],
                ),
              ),
              if (item.songs.isNotEmpty)
                _SongList(item.songs, onSongTap: onSongTap),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard(this.entry,
      {required this.peopleLabel,
      required this.showImages,
      required this.onSongTap});

  final ArchiveEntry entry;
  final String peopleLabel;
  final bool showImages;
  final ValueChanged<String> onSongTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final theme = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                if (showImages && entry.cover != null) ...[
                  ArchiveCover(entry.cover!, width: 48),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(entry.period, style: theme.titleSmall),
                          if (entry.label != null)
                            Text(entry.label!, style: theme.bodySmall),
                          if (entry.isRerun)
                            Text(strings.archive_rerun,
                                style: theme.bodySmall
                                    ?.copyWith(color: theme_purple)),
                          if (entry.place != null) Text(entry.place!),
                        ],
                      ),
                      if (entry.people != null)
                        Text('$peopleLabel　${entry.people}'),
                      if (entry.note != null)
                        Text(entry.note!, style: theme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (entry.songs.isNotEmpty)
            _SongList(entry.songs, onSongTap: onSongTap),
        ],
      ),
    );
  }
}

/// 曲目：三首以內直接列出，更多就先收起來；有歌曲頁的可以點
class _SongList extends StatelessWidget {
  const _SongList(this.songs, {required this.onSongTap});

  static const _maxInline = 3;
  static const _padding = EdgeInsets.fromLTRB(16, 0, 16, 10);

  final List<ArchiveSong> songs;
  final ValueChanged<String> onSongTap;

  @override
  Widget build(BuildContext context) {
    final lines = [for (final song in songs) _line(context, song)];
    if (lines.length <= _maxInline) {
      return Padding(
        padding: _padding,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: lines),
      );
    }
    return ExpansionTile(
      dense: true,
      shape: const Border(),
      title: Text(AppLocalizations.of(context)!.archive_songs(songs.length)),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      childrenPadding: _padding,
      children: lines,
    );
  }

  Widget _line(BuildContext context, ArchiveSong song) {
    final songId = song.id;
    final text = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        '♪ ${song.title}${song.artist == null ? '' : '（${song.artist}）'}',
        style: songId == null
            ? null
            : TextStyle(color: Theme.of(context).colorScheme.primary),
      ),
    );
    if (songId == null) return text;
    return Semantics(
      link: true,
      child: InkWell(onTap: () => onSongTap(songId), child: text),
    );
  }
}
