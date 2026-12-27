import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// 「資料室」的分類；name 就是網址的 ?type= 和資料檔名（assets/archive/{name}.json）。
/// 作品的唱片與影像沿用 assets/releases.json，書籍是 assets/archive/books.json；
/// 書籍和其餘分類共用同一種格式（見 [ArchiveItem]）。
/// [groups] 是分類裡的小標籤，對應資料的 group；all 是全部，沒有就不顯示第二排標籤。
enum ArchiveType {
  releases,
  radio(['host', 'guest']),
  tv(['appear', 'voice', 'feature']),
  movies,
  events(['all', 'utaenishi', 'exhibition']);

  const ArchiveType([this.groups = const []]);

  final List<String> groups;

  /// 節目的照片多半是橫式，其餘（海報、書封）是直式
  bool get wideCover => this == radio || this == tv;

  String get file => this == releases ? 'books' : name;
}

/// 「資料室」的一筆資料：節目、劇場版、活動或書籍。
///
/// 必填：date（yyyy-MM-dd，不確定時可只寫到月）、title
/// 選填：end 結束日、place 電台／電視台／會場／出版社、time 時段、count 次數、note 說明
///   cover   封面、海報或照片，沒有就不顯示；檔案放 assets/images/archive_covers/（各版本也可以有自己的）
///   about   較長的介紹，只在詳細頁顯示
///   group   小標籤，看她的角色：
///           廣播 host 主持／guest 來賓；電視 appear 出演／voice 只有聲音／feature 特集；
///           活動 utaenishi 歌縁／exhibition 展覽，其他活動不用填
///   tags    host、message（只有留言）、tribute、exhibition、fanclub、bonus（劇場限定映像）
///           書籍 novel、essay、lyrics、poetry、script、photobook、picture_book、talk
///   songs   曲目，寫法見 [ArchiveSong]
///   live    「現場」已經有這一場時的代號，點了直接開現場頁
///   entries 每次播出、上映、公演或每種版本（重播也算一筆，見 [ArchiveEntry]）
///   id      有詳細頁才需要；entries 太多時改放 assets/archive/entries/{id}.json
class ArchiveItem {
  ArchiveItem(Map<String, dynamic> json)
      : id = json['id'],
        group = json['group'],
        date = json['date'],
        end = json['end'],
        title = json['title'],
        cover = json['cover'],
        place = json['place'],
        time = json['time'],
        count = json['count'],
        note = json['note'],
        about = json['about'],
        live = json['live'],
        tags = List<String>.from(json['tags'] ?? const []),
        songs = ArchiveSong.list(json['songs']),
        _entries = ArchiveEntry.list(json['entries']);

  final String? id;
  final String? group;
  final String date;
  final String? end;
  final String title;
  final String? cover;
  final String? place;
  final String? time;
  final int? count;
  final String? note;
  final String? about;
  final String? live;
  final List<String> tags;
  final List<ArchiveSong> songs;
  final List<ArchiveEntry> _entries;

  String get year => date.substring(0, 4);
  String get period => archivePeriod(date, end);
  String? get countLabel => count == null ? null : '全$count回';

  static final Map<ArchiveType, Future<List<ArchiveItem>>> _cache = {};

  /// 一個分類的全部資料，新的在前
  static Future<List<ArchiveItem>> load(ArchiveType type) =>
      _cache[type] ??= _read(type);

  static Future<List<ArchiveItem>> _read(ArchiveType type) async {
    try {
      final text =
          await rootBundle.loadString('assets/archive/${type.file}.json');
      return [for (final json in jsonDecode(text)) ArchiveItem(json)]
        ..sort((a, b) => b.date.compareTo(a.date));
    } catch (_) {
      _cache.remove(type); // 這次沒讀到（例如斷線），下次再試
      rethrow;
    }
  }

  /// 每次播出、上映或公演，舊的在前
  Future<List<ArchiveEntry>> loadEntries() async =>
      _entries.isNotEmpty || songs.isNotEmpty
          ? _entries
          : ArchiveEntry.list(jsonDecode(
              await rootBundle.loadString('assets/archive/entries/$id.json')));
}

/// 一次播出、上映或公演。label 是第幾回，people 是來賓或出演者，rerun 是重播
class ArchiveEntry {
  ArchiveEntry(Map<String, dynamic> json)
      : date = json['date'],
        end = json['end'],
        label = json['label'],
        cover = json['cover'],
        place = json['place'],
        people = json['people'],
        note = json['note'],
        isRerun = json['rerun'] == true,
        songs = ArchiveSong.list(json['songs']);

  final String date;
  final String? end;
  final String? label;
  final String? cover;
  final String? place;
  final String? people;
  final String? note;
  final bool isRerun;
  final List<ArchiveSong> songs;

  String get year => date.substring(0, 4);
  String get period => archivePeriod(date, end);

  static List<ArchiveEntry> list(dynamic json) =>
      [for (final item in json ?? const []) ArchiveEntry(item)];
}

/// 曲目：直接寫 songs.json 的歌名就會連到歌曲頁；
/// 其他歌手或沒有歌曲頁的寫成 {"title": 歌名, "artist": 歌手}
class ArchiveSong {
  ArchiveSong(dynamic json)
      : id = json is String ? json : null,
        title = json is String ? json.replaceAll('_', ' ') : json['title'],
        artist = json is String ? null : json['artist'];

  final String? id;
  final String title;
  final String? artist;

  static List<ArchiveSong> list(dynamic json) =>
      [for (final item in json ?? const []) ArchiveSong(item)];
}

/// 1979-04-02 → 1979.04.02；有結束日時省略相同的年份
String archivePeriod(String date, String? end) {
  final start = date.replaceAll('-', '.');
  if (end == null) return start;
  final sameYear = date.substring(0, 4) == end.substring(0, 4);
  return '$start – ${(sameYear ? end.substring(5) : end).replaceAll('-', '.')}';
}
