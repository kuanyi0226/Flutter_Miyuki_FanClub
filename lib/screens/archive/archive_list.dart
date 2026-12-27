import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../class/ArchiveItem.dart';
import '../../l10n/app_localizations.dart';
import '../../materials/colors.dart';
import '../../navigation/web_paths.dart';
import '../../widgets/site_footer.dart';

/// 分類、小標籤與標示的名稱（資料檔裡的代號 → 畫面文字）
String archiveLabel(AppLocalizations strings, String key) => switch (key) {
      'all' => strings.all,
      'releases' => strings.archive_releases,
      'radio' => strings.archive_radio,
      'tv' => strings.archive_tv,
      'movies' => strings.archive_movies,
      'events' => strings.archive_events,
      'host' => strings.archive_host,
      'guest' => strings.archive_guest,
      'appear' => strings.archive_appear,
      'voice' => strings.archive_voice,
      'feature' => strings.archive_feature,
      'message' => strings.archive_message,
      'tribute' => strings.archive_tribute,
      'utaenishi' => strings.archive_utaenishi,
      'exhibition' => strings.archive_exhibition,
      'bonus' => strings.archive_bonus,
      'fanclub' => strings.archive_fanclub,
      'novel' => strings.archive_novel,
      'essay' => strings.archive_essay,
      'lyrics' => strings.archive_lyrics,
      'poetry' => strings.archive_poetry,
      'script' => strings.archive_script,
      'photobook' => strings.archive_photobook,
      'picture_book' => strings.archive_picture_book,
      'talk' => strings.archive_talk,
      _ => key,
    };

/// 廣播、電視、電影、活動、書籍共用的列表：新的在前，依年份分段
class ArchiveList extends StatefulWidget {
  const ArchiveList({
    super.key,
    required this.type,
    required this.group,
    required this.controller,
    this.showImages = true,
  });

  final ArchiveType type;
  final String? group;
  final bool showImages;
  final ScrollController controller;

  @override
  State<ArchiveList> createState() => _ArchiveListState();
}

class _ArchiveListState extends State<ArchiveList> {
  late Future<List<ArchiveItem>> _items = ArchiveItem.load(widget.type);

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ArchiveItem>>(
        future: _items,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: IconButton(
                tooltip: MaterialLocalizations.of(context)
                    .refreshIndicatorSemanticLabel,
                icon: const Icon(Icons.refresh),
                onPressed: () =>
                    setState(() => _items = ArchiveItem.load(widget.type)),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snapshot.data!
              .where((item) =>
                  widget.group == null ||
                  widget.group == 'all' ||
                  item.group == widget.group)
              .toList();
          return CustomScrollView(
            controller: widget.controller,
            slivers: [
              SliverList.builder(
                itemCount: items.length,
                itemBuilder: (_, index) => Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 840),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (index == 0 ||
                            items[index - 1].year != items[index].year)
                          _YearHeader(items[index].year),
                        _ArchiveCard(
                            type: widget.type,
                            item: items[index],
                            showImages: widget.showImages),
                      ],
                    ),
                  ),
                ),
              ),
              const SliverSiteFooter(),
            ],
          );
        },
      );
}

class _YearHeader extends StatelessWidget {
  const _YearHeader(this.year);

  final String year;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
        child: Text(year,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(color: theme_purple)),
      );
}

class _ArchiveCard extends StatelessWidget {
  const _ArchiveCard(
      {required this.type, required this.item, required this.showImages});

  final ArchiveType type;
  final ArchiveItem item;
  final bool showImages;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final path = item.id != null
        ? WebPaths.archiveItem(type.name, item.id!)
        : item.live != null
            ? WebPaths.otherLive(item.live!)
            : null;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: path == null ? null : () => context.push(path),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              if (showImages && item.cover != null) ...[
                ArchiveCover(item.cover!,
                    width: type.wideCover ? 90 : 64, wide: type.wideCover),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, style: theme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                        [
                          item.period,
                          if (item.place != null) item.place,
                          if (item.time != null) item.time,
                          if (item.countLabel != null) item.countLabel,
                        ].join('　'),
                        style: theme.bodySmall),
                    if (item.tags.isNotEmpty) ArchiveTags(item.tags),
                    if (item.note != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(item.note!, style: theme.bodyMedium),
                      ),
                  ],
                ),
              ),
              if (path != null) ...[
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 封面、海報或節目的照片；外框大小固定，圖片載入時版面不會跳動
class ArchiveCover extends StatelessWidget {
  const ArchiveCover(this.cover,
      {super.key, required this.width, this.wide = false});

  final String cover;
  final double width;
  final bool wide;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: width * (wide ? 2 / 3 : 1.45),
        child: Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Image.asset(
              'assets/images/archive_covers/$cover',
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ),
      );
}

/// 主持、留言、致敬演唱會等標示
class ArchiveTags extends StatelessWidget {
  const ArchiveTags(this.tags, {super.key});

  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final style =
        Theme.of(context).textTheme.labelSmall?.copyWith(color: theme_purple);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 6,
        children: [
          for (final tag in tags)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                border: Border.all(color: theme_purple),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(archiveLabel(strings, tag), style: style),
            ),
        ],
      ),
    );
  }
}
