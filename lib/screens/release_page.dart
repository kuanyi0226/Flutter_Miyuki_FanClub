import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../class/ReleaseCatalog.dart';
import '../class/Song.dart';
import '../l10n/app_localizations.dart';
import '../navigation/web_paths.dart';
import '../services/string_service.dart';
import '../widgets/site_footer.dart';
import '../widgets/web_page_shell.dart';
import 'song_page.dart';

class SongReleaseList extends StatelessWidget {
  const SongReleaseList({super.key, required this.songId});

  final String songId;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    return _CatalogContent(
      builder: (catalog) {
        final releases = catalog.forSong(songId);
        if (releases.isEmpty) {
          return Center(child: Text(strings.release_empty));
        }
        return ListView.builder(
          itemCount: releases.length,
          itemBuilder: (context, index) {
            final release = releases[index];
            final credits = _releaseSongCredits(strings, release, songId);
            return _ReleaseTile(release: release, credits: credits);
          },
        );
      },
    );
  }
}

/// 「資料室」作品的分類（只收中島みゆき本人的作品）
enum ReleaseGroup {
  all,
  albums,
  singles,
  videos;

  bool contains(MusicRelease release) =>
      this == all ||
      this ==
          switch (release.category) {
            'single' || 'digital' => singles,
            'video' => videos,
            _ => albums,
          };
}

/// 「專輯」底下的小分類；卡帶與黑膠版本都放在 others，原創只留 CD 版
enum AlbumGroup {
  all,
  originals,
  best,
  live,
  others;

  bool contains(MusicRelease release) =>
      this == all ||
      this ==
          switch (release.category) {
            'album' when !release.title.contains('アナログ') => originals,
            'compilation' => best,
            'live' => live,
            _ => others,
          };
}

/// 「資料室」的作品列表，新的在前
class ReleaseArchiveList extends StatelessWidget {
  const ReleaseArchiveList(
      {super.key,
      required this.group,
      required this.controller,
      this.albumGroup = AlbumGroup.all,
      this.showImages = true});

  final ReleaseGroup group;

  /// 只在 [group] 是專輯時使用
  final AlbumGroup albumGroup;
  final ScrollController controller;
  final bool showImages;

  @override
  Widget build(BuildContext context) => _CatalogContent(
        builder: (catalog) {
          final releases = catalog.all
              .where((release) =>
                  release.artist == '中島みゆき' &&
                  group.contains(release) &&
                  (group != ReleaseGroup.albums ||
                      albumGroup.contains(release)))
              .toList();
          return CustomScrollView(
            controller: controller,
            slivers: [
              SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 420,
                  mainAxisExtent: 84,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 6,
                ),
                itemCount: releases.length,
                itemBuilder: (_, index) =>
                    _ReleaseTile(
                        release: releases[index],
                        grid: true,
                        showImage: showImages),
              ),
              const SliverSiteFooter(),
            ],
          );
        },
      );
}

/// 作品卡片：歌曲頁的「發行」與「資料室」共用
class _ReleaseTile extends StatelessWidget {
  const _ReleaseTile({
    required this.release,
    this.credits = const [],
    this.grid = false,
    this.showImage = true,
  });

  final MusicRelease release;
  final List<({String label, String value})> credits;

  /// 資料室的格狀列表：封面較大，間距由格子決定
  final bool grid;
  final bool showImage;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final theme = Theme.of(context).textTheme;
    // 卡片之間留一點距離；標題最多兩行、行距收緊，避免一筆佔太高
    return Card(
      margin: EdgeInsets.only(bottom: grid ? 0 : 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          if (kIsWeb) {
            context.push(WebPaths.release(release.id));
          } else {
            Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ReleasePage(releaseId: release.id),
            ));
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              if (showImage) ...[
                _ReleaseCover(cover: release.cover, size: grid ? 60 : 48),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      release.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style:
                          theme.bodyLarge?.copyWith(fontSize: 15, height: 1.35),
                    ),
                    DefaultTextStyle.merge(
                      style: theme.bodyMedium?.copyWith(height: 1.3),
                      child: Column(
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                _releaseMetadata(strings, release).join(' · '),
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                          ),
                          if (credits.isNotEmpty)
                            _ReleaseSongCreditsLine(credits: credits),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right,
                  color: ListTileTheme.of(context).iconColor),
            ],
          ),
        ),
      ),
    );
  }
}

List<({String label, String value})> _releaseSongCredits(
  AppLocalizations strings,
  MusicRelease release,
  String songId,
) {
  final tracks =
      release.tracks.where((track) => track.songIds.contains(songId));
  final lyricists = <String>{};
  final composers = <String>{};
  final arrangers = <String>{};
  for (final track in tracks) {
    if (track.lyricist?.trim().isNotEmpty ?? false) {
      lyricists.add(track.lyricist!.trim());
    }
    if (track.composer?.trim().isNotEmpty ?? false) {
      composers.add(track.composer!.trim());
    }
    if (track.arranger?.trim().isNotEmpty ?? false) {
      arrangers.add(track.arranger!.trim());
    }
  }

  return [
    if (lyricists.isNotEmpty)
      (
        label: strings.release_credit_short_lyricist,
        value: lyricists.join(' / ')
      ),
    if (composers.isNotEmpty)
      (
        label: strings.release_credit_short_composer,
        value: composers.join(' / ')
      ),
    if (arrangers.isNotEmpty)
      (
        label: strings.release_credit_short_arranger,
        value: arrangers.join(' / ')
      ),
  ];
}

class _ReleaseSongCreditsLine extends StatelessWidget {
  const _ReleaseSongCreditsLine({required this.credits});

  final List<({String label, String value})> credits;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Tooltip(
      message: credits
          .map((credit) => '${credit.label} ${credit.value}')
          .join(' · '),
      child: SizedBox(
        width: double.infinity,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var index = 0; index < credits.length; index++)
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    end: index == credits.length - 1 ? 0 : 12,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          credits[index].label,
                          style: TextStyle(
                            color: accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(credits[index].value, maxLines: 1, softWrap: false),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReleasePage extends StatefulWidget {
  const ReleasePage({super.key, required this.releaseId});

  final String releaseId;

  @override
  State<ReleasePage> createState() => _ReleasePageState();
}

class _ReleasePageState extends State<ReleasePage> {
  bool _openingSong = false;

  Future<void> _openSong(String songId) async {
    if (_openingSong) return;
    _openingSong = true;
    try {
      if (kIsWeb) {
        await context.push(WebPaths.song(songId));
      } else {
        final song = await Song.readSong(songId);
        if (!mounted) return;
        if (song.name == 'error') {
          _showSongError(AppLocalizations.of(context)!.concert_song_not_found);
          return;
        }
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => SongPage(song: song),
        ));
      }
    } catch (_) {
      if (mounted)
        _showSongError(AppLocalizations.of(context)!.release_song_open_error);
    } finally {
      _openingSong = false;
    }
  }

  void _showSongError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: WebPageShell(
          maxWidth: 840,
          child: _CatalogContent(
            builder: (catalog) {
              final release = catalog.byId(widget.releaseId);
              if (release == null) {
                return Center(child: Text(strings.release_not_found));
              }
              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount:
                    release.tracks.length + (release.price.isEmpty ? 1 : 2),
                itemBuilder: (context, index) {
                  if (index == 0) return _ReleaseHeader(release: release);
                  if (index > release.tracks.length) {
                    return _ReleasePrices(release.price);
                  }
                  final track = release.tracks[index - 1];
                  final songId = track.songId;
                  final title = Text(
                    track.title,
                    style: songId == null
                        ? null
                        : TextStyle(
                            color: Theme.of(context).colorScheme.primary),
                  );
                  final leading =
                      track.position.isEmpty ? null : Text(track.position);
                  final heading = songId == null
                      ? title
                      : Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Semantics(
                            container: true,
                            link: true,
                            child: InkWell(
                              onTap: () => _openSong(songId),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: title,
                              ),
                            ),
                          ),
                        );
                  final subtitle =
                      track.note == null ? null : Text(track.note!);
                  // 沒有製作資料也沒有相關歌曲，就不用展開
                  if (!track.hasCredits && track.relatedSongIds.isEmpty) {
                    return ListTile(
                        leading: leading, title: heading, subtitle: subtitle);
                  }
                  return ExpansionTile(
                    key: PageStorageKey(index),
                    leading: leading,
                    title: heading,
                    trailing: const _ReleaseTrackExpandButton(),
                    subtitle: subtitle,
                    expandedAlignment: AlignmentDirectional.centerStart,
                    childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    children: [
                      if (track.hasCredits)
                        _ReleaseTrackCredits(
                          labels: [
                            if (track.artist != null)
                              strings.release_credit_artist_label,
                            if (track.lyricist != null)
                              strings.release_credit_lyricist_label,
                            if (track.composer != null)
                              strings.release_credit_composer_label,
                            if (track.arranger != null)
                              strings.release_credit_arranger_label,
                          ],
                          values: [
                            if (track.artist != null) track.artist!,
                            if (track.lyricist != null) track.lyricist!,
                            if (track.composer != null) track.composer!,
                            if (track.arranger != null) track.arranger!,
                          ],
                        ),
                      for (final relatedSongId in track.relatedSongIds)
                        TextButton(
                          onPressed: () => _openSong(relatedSongId),
                          child: Text(StringService.dashToSpace(relatedSongId)),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ReleaseTrackCredits extends StatelessWidget {
  const _ReleaseTrackCredits({required this.labels, required this.values});

  final List<String> labels;
  final List<String> values;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final label in labels) Text(label)],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final value in values) Text(value)],
          ),
        ),
      ],
    );
  }
}

class _ReleaseTrackExpandButton extends StatelessWidget {
  const _ReleaseTrackExpandButton();

  @override
  Widget build(BuildContext context) {
    final controller = ExpansibleController.of(context);
    final strings = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final expanded = controller.isExpanded;
        return IconButton(
          onPressed: expanded ? controller.collapse : controller.expand,
          tooltip: expanded
              ? strings.release_collapse_track
              : strings.release_expand_track,
          icon: AnimatedRotation(
            turns: expanded ? 0.5 : 0,
            duration: const Duration(milliseconds: 200),
            child: const Icon(Icons.expand_more),
          ),
        );
      },
    );
  }
}

class _ReleaseHeader extends StatelessWidget {
  const _ReleaseHeader({required this.release});

  final MusicRelease release;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _ReleaseCover(cover: release.cover, size: 96),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(release.title, style: theme.textTheme.titleLarge),
                      const SizedBox(height: 6),
                      for (final line in _releaseMetadata(strings, release))
                        Text(line),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(strings.release_tracklist, style: theme.textTheme.titleMedium),
        if (release.partialTracklist) Text(strings.release_partial_tracklist),
      ],
    );
  }
}

/// 曲目與特典之後的價格表：左邊版本，右邊金額
class _ReleasePrices extends StatelessWidget {
  const _ReleasePrices(this.prices);

  final List<String> prices;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Text(AppLocalizations.of(context)!.release_price,
            style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              for (final (index, price) in prices.indexed) ...[
                if (index > 0)
                  const Divider(height: 1, indent: 16, endIndent: 16),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      // 「初回盤 Blu-ray 10,000円（税込）」最後一個空格前是版本
                      Expanded(
                        child: Text(price.contains(' ')
                            ? price.substring(0, price.lastIndexOf(' '))
                            : ''),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        price.split(' ').last,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ReleaseCover extends StatelessWidget {
  const _ReleaseCover({required this.cover, required this.size});

  final String? cover;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Icon(Icons.album_outlined, size: size / 2),
    );
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: cover == null
            ? fallback
            : Image.asset(
                'assets/images/release_covers/$cover',
                fit: BoxFit.contain,
                excludeFromSemantics: true,
                errorBuilder: (_, __, ___) => fallback,
              ),
      ),
    );
  }
}

class _CatalogContent extends StatefulWidget {
  const _CatalogContent({required this.builder});

  final Widget Function(ReleaseCatalog) builder;

  @override
  State<_CatalogContent> createState() => _CatalogContentState();
}

class _CatalogContentState extends State<_CatalogContent> {
  late Future<ReleaseCatalog> _catalog = ReleaseCatalog.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ReleaseCatalog>(
      future: _catalog,
      builder: (context, snapshot) {
        final catalog = snapshot.data;
        if (catalog != null) return widget.builder(catalog);
        if (snapshot.hasError) {
          return Center(
            child: TextButton.icon(
              onPressed: () => setState(() => _catalog = ReleaseCatalog.load()),
              icon: const Icon(Icons.refresh),
              label: Text(AppLocalizations.of(context)!.release_load_error),
            ),
          );
        }
        return const Center(child: CircularProgressIndicator());
      },
    );
  }
}

List<String> _releaseMetadata(AppLocalizations strings, MusicRelease release) {
  final category = switch (release.category) {
    'single' => strings.release_single,
    'album' => strings.release_album,
    'compilation' => strings.release_compilation,
    'live' => strings.release_live,
    'video' => strings.release_video,
    'box' => strings.release_box,
    'digital' => strings.release_digital,
    'soundtrack' => strings.release_soundtrack,
    'cassette' => strings.release_cassette,
    _ => strings.release_other,
  };
  return [
    if (release.artist != null) release.artist!,
    category,
    release.date ?? strings.release_unknown_date,
  ];
}
