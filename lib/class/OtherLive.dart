import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'Concert.dart';
import 'ConcertInfo.dart';

/// 「其他」現場：客串、電視演唱、音樂活動。全部放在 assets/other_lives.json。
///
/// 每筆的格式與演唱會 JSON 相同（見 ConcertInfo.dart 開頭），另外多一個 type：
///   guest 客串／tv 電視／event 活動
/// id 是 o{年}_{當年第幾筆}，影片放在 Video/Other/{年}_{第幾筆}/{曲序}_0.mp4，
/// 封面放在 Image/Other/{年}_{第幾筆}/poster.png（正方形，沒有就顯示分類圖示）。
/// 只列中島みゆき有唱的歌；已公開的 id 與曲序不要更動，否則影片和網址會對不上。
class OtherLive {
  OtherLive.fromJson(Map<String, dynamic> json)
      : type = json['type'],
        info = ConcertInfo.fromJson(json);

  final String type;
  final ConcertInfo info;

  String get id => info.id;

  String get posterUrl =>
      'https://raw.githubusercontent.com/kuanyi0226/Yuki_DataBase/main/Image/Other/${id.substring(1)}/poster.png';

  static Future<List<OtherLive>>? _cache;

  static Future<List<OtherLive>> loadAll() => _cache ??= _read();

  static Future<List<OtherLive>> _read() async {
    try {
      final text = await rootBundle.loadString('assets/other_lives.json');
      return [for (final json in jsonDecode(text)) OtherLive.fromJson(json)];
    } catch (_) {
      _cache = null; // 這次沒讀到（例如斷線），下次再試
      rethrow;
    }
  }

  static Future<OtherLive?> load(String id) async {
    for (final live in await loadAll()) {
      if (live.id == id) return live;
    }
    return null;
  }

  /// 唱過這首歌的「其他」現場
  static Future<List<OtherLive>> ofSong(String song) async => [
        for (final live in await loadAll())
          if (live._songs.contains(song)) live
      ];

  List<String> get _songs =>
      [for (final setlist in info.setlists) ...setlist.songs.map((s) => s.song)];

  /// 影片播放器用的資料，year 保留開頭的 o（與夜会的 y 相同做法）
  Concert toConcert() => info.toConcert()..songs = _songs;
}
