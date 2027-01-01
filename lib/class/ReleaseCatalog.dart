import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ReleaseTrack {
  ReleaseTrack(Map<String, dynamic> json)
      : position = json['position'] as String,
        title = json['title'] as String,
        songId = json['songId'] as String?,
        relatedSongIds = List.unmodifiable(
          (json['relatedSongIds'] as List?)?.cast<String>() ?? const <String>[],
        ),
        note = json['note'] as String?,
        artist = json['artist'] as String?,
        lyricist = json['lyricist'] as String?,
        composer = json['composer'] as String?,
        arranger = json['arranger'] as String?;

  final String position;
  final String title;
  final String? songId;
  final List<String> relatedSongIds;
  final String? note;
  final String? artist;
  final String? lyricist;
  final String? composer;
  final String? arranger;

  Iterable<String> get songIds sync* {
    final primarySongId = songId;
    if (primarySongId != null) yield primarySongId;
    yield* relatedSongIds;
  }

  bool get hasCredits =>
      artist != null ||
      lyricist != null ||
      composer != null ||
      arranger != null;
}

class MusicRelease {
  MusicRelease(Map<String, dynamic> json)
      : id = json['id'] as String,
        title = json['title'] as String,
        artist = json['artist'] as String?,
        category = json['category'] as String,
        date = json['date'] as String?,
        price = List.unmodifiable(
          (json['price'] as List?)?.cast<String>() ?? const <String>[],
        ),
        cover = json['cover'] as String?,
        partialTracklist = json['partialTracklist'] == true,
        tracks = List.unmodifiable(
          (json['tracks'] as List).map(
            (track) => ReleaseTrack(track as Map<String, dynamic>),
          ),
        );

  final String id;
  final String title;
  final String? artist;
  final String category;
  final String? date;

  /// 各版本的價格（「版本 金額」），顯示在作品頁的曲目與特典之後
  final List<String> price;
  final String? cover;
  final bool partialTracklist;
  final List<ReleaseTrack> tracks;
}

class ReleaseCatalog {
  ReleaseCatalog._(List<MusicRelease> releases)
      : _byId = {for (final release in releases) release.id: release} {
    for (final release in releases) {
      final songIds = release.tracks.expand((track) => track.songIds).toSet();
      for (final songId in songIds) {
        (_bySong[songId] ??= []).add(release);
      }
    }
    for (final entry in _bySong.entries) {
      entry.value.sort((a, b) {
        final byDate = (b.date ?? '').compareTo(a.date ?? '');
        return byDate == 0 ? a.title.compareTo(b.title) : byDate;
      });
      _bySong[entry.key] = List.unmodifiable(entry.value);
    }
  }

  static ReleaseCatalog? _loaded;
  static Future<ReleaseCatalog>? _loading;

  final Map<String, MusicRelease> _byId;
  final Map<String, List<MusicRelease>> _bySong = {};

  static Future<ReleaseCatalog> load() {
    final catalog = _loaded;
    if (catalog != null) return SynchronousFuture(catalog);
    return _loading ??= _readAsset();
  }

  static Future<ReleaseCatalog> _readAsset() async {
    try {
      final json =
          jsonDecode(await rootBundle.loadString('assets/releases.json'));
      final catalog = ReleaseCatalog._(
        (json['releases'] as List)
            .map((release) => MusicRelease(release as Map<String, dynamic>))
            .toList(growable: false),
      );
      _loaded = catalog;
      return catalog;
    } finally {
      _loading = null;
    }
  }

  /// 全部作品，新的在前
  late final List<MusicRelease> all = List.unmodifiable(
    _byId.values.toList()
      ..sort((a, b) => (b.date ?? '').compareTo(a.date ?? '')),
  );

  MusicRelease? byId(String id) => _byId[id];

  List<MusicRelease> forSong(String songId) => _bySong[songId] ?? const [];
}
