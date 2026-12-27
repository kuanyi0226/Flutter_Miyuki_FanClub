import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:http/http.dart' as http;

import 'Concert.dart';
import 'MyDecoder.dart';

/// 單一演唱會的完整資料，一場一個 JSON：assets/concerts/{year}_{year_index}.json
///
/// {
///   "id": "1985_1", "title": "歌暦 Page 85", "kana": "…", "duration": "2時間30分",
///   "intro": "", "production": "…", "source": "https://…",
///   "setlists": [                          // 陣列順序就是 Setlist 1、2、3…
///     { "label": "春", "default": true,     // label、default 可省略
///       "items": [
///         "あした天気になれ",                 // 歌名 = 演唱會 Firestore 歌單上的名稱（= songs 文件 ID）
///         { "song": "霧に走る", "note": "Instrumental" },   // 備註只顯示
///         { "mc": "こんばんは" },             // MC（內容可空字串）
///         { "section": "アンコール" } ] } ],  // 段落標題
///   "shows": [ { "date": "1985-12-14", "venue": "…", "area": "東京都墨田区",
///     "org": "…", "open": "17:30", "start": "18:30", "fees": ["S ￥4,500"],
///     "setlist": 1, "note": "" } ],          // setlist 為 null 表示未確認
///   "credits": [ { "group": "MUSICIANS", "rows": [["Drums", "…"]] } ],  // MUSICIANS／CAST／STAGE STAFF 會翻譯
///   "goods": [ { "name": "…", "spec": "", "price": "￥1,000",
///     "image": "pamphlet.jpg" } ]          // 檔名或完整網址，見 goodsImageUrl
/// }
///
/// 演唱會列表會自動列出 assets/concerts/ 裡的所有 JSON，新增一場只要放一個檔案。
/// 期間、場數、總覽、部分場次、同場同曲的「第幾次」、影片檔名都由程式計算，不寫在 JSON。
///
/// 夜会（id 為 y1989 等）格式相同，放在 assets/yakais/{id}.json，
/// 但不寫 title 和 setlists：名稱與曲目一律用 MyDecoder 的夜会歌單。
class ConcertInfo {
  ConcertInfo({
    required this.id,
    required this.title,
    required this.kana,
    required this.duration,
    required this.intro,
    required this.production,
    required this.source,
    required this.setlists,
    required this.shows,
    required this.credits,
    required this.goods,
  });

  final String id;
  final String title;
  final String kana;
  final String duration;
  final String intro;
  final String production;
  final String source;
  final List<Setlist> setlists;
  final List<ConcertShow> shows;
  final List<CreditGroup> credits;
  final List<ConcertGoods> goods;

  factory ConcertInfo.fromJson(Map<String, dynamic> json) => ConcertInfo(
        id: json['id'] ?? '',
        title: json['title'] ?? '',
        kana: json['kana'] ?? '',
        duration: json['duration'] ?? '',
        intro: json['intro'] ?? '',
        production: json['production'] ?? '',
        source: json['source'] ?? '',
        setlists: _list(json['setlists'], Setlist.fromJson),
        shows: _list(json['shows'], ConcertShow.fromJson),
        credits: _list(json['credits'], CreditGroup.fromJson),
        goods: _list(json['goods'], ConcertGoods.fromJson),
      );

  static const folder = 'assets/concerts/';
  static const yakaiFolder = 'assets/yakais/';
  static final _cache = <String, Future<ConcertInfo?>>{};

  /// 本機預覽模式（scripts/concert_preview.py）：直接讀磁碟上的 JSON 且不快取，
  /// 改完重新進頁面就看得到。Flutter 網頁版執行中不會重新打包資源，所以需要它。
  /// 只在 debug 且有帶網址時啟用，正式版一律讀打包的 assets。
  static const _previewUrl = String.fromEnvironment('CONCERT_PREVIEW_URL');
  static const isPreview = kDebugMode && _previewUrl != '';

  /// 讀取一場；沒有這場的 JSON 時回傳 null。
  static Future<ConcertInfo?> load(String id) =>
      isPreview ? _read(id) : _cache[id] ??= _read(id);

  /// 資料夾裡有幾個 JSON 就回傳幾場，依 id 排序。
  static Future<List<ConcertInfo>> loadAll() async {
    final ids = (await _ids())..sort();
    final all = await Future.wait(ids.map(load));
    return all.whereType<ConcertInfo>().toList();
  }

  static Future<List<String>> _ids() async {
    if (isPreview) {
      return (jsonDecode(await _fetch('')) as List).cast<String>();
    }
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    return manifest
        .listAssets()
        .where((path) => path.startsWith(folder) && path.endsWith('.json'))
        .map((path) => path.substring(folder.length, path.length - 5))
        .toList();
  }

  static Future<ConcertInfo?> _read(String id) async {
    try {
      final yakai = id.startsWith('y');
      final text = isPreview && !yakai
          ? await _fetch('$id.json')
          : await rootBundle
              .loadString('${yakai ? yakaiFolder : folder}$id.json');
      final json = jsonDecode(text) as Map<String, dynamic>;
      if (yakai) {
        json['title'] = MyDecoder.yearToConcertName(id);
        json['setlists'] = [
          {'items': MyDecoder.yakaiSetlistItems(id)}
        ];
      }
      // 網址與列表一律跟隨檔名，重新命名 JSON 後仍連到同一份資料。
      return ConcertInfo.fromJson(json..['id'] = id);
    } catch (e) {
      debugPrint('ConcertInfo: $id $e');
      return null;
    }
  }

  static Future<String> _fetch(String path) async {
    final response = await http.get(Uri.parse('$_previewUrl/$path'));
    if (response.statusCode != 200) throw 'HTTP ${response.statusCode}';
    return utf8.decode(response.bodyBytes);
  }

  /// 演唱會列表用的精簡資料（年份與當年第幾場由 id 拆出）
  Concert toConcert() {
    final parts = id.split('_');
    return Concert(
        name: title,
        year: parts.first,
        year_index: parts.last,
        firstDate: firstDate?.toIso8601String().substring(0, 10));
  }

  /// 預設 Setlist 的編號（1 起算）；沒標 default 就用第 1 份。
  int get defaultNo {
    final i = setlists.indexWhere((s) => s.isDefault);
    return i < 0 ? 1 : i + 1;
  }

  Setlist setlist(int no) => setlists[no - 1];

  /// 「Setlist 2」或「Setlist 2「夏」」
  String setlistName(int no) {
    final label = setlist(no).label;
    return 'Setlist $no${label.isEmpty ? '' : '「$label」'}';
  }

  List<ConcertShow> showsOf(int no) =>
      shows.where((s) => s.setlist == no).toList();

  DateTime? get firstDate => shows.isEmpty
      ? null
      : shows.map((s) => s.date).reduce((a, b) => a.isBefore(b) ? a : b);

  DateTime? get lastDate => shows.isEmpty
      ? null
      : shows.map((s) => s.date).reduce((a, b) => a.isAfter(b) ? a : b);

  /// GitHub 影片改名後的路徑：Video/Concert/{id}/{歌名}_{第幾次}.mp4
  /// （目前檔名尚未更改，歌曲頁仍用 Firestore 舊歌單的位置找影片）
  String videoPath(SetlistSong song) =>
      'Video/Concert/$id/${song.song}_${song.occurrence}.mp4';

  static const _imageBase =
      'https://raw.githubusercontent.com/kuanyi0226/Yuki_DataBase/main/Image';

  /// 商品圖片：JSON 只寫檔名時放在 Image/Concert/{id}/goods/ 底下
  /// （夜会是 Image/Yakai/{年份}_0/goods/，與海報同一個資料夾）；也可寫完整網址
  String goodsImageUrl(ConcertGoods goods) {
    if (goods.image.isEmpty || goods.image.startsWith('http')) {
      return goods.image;
    }
    final folder =
        id.startsWith('y') ? 'Yakai/${id.substring(1)}_0' : 'Concert/$id';
    return '$_imageBase/$folder/goods/${goods.image}';
  }

  /// 只在部分場次演唱的歌要顯示的場次提示，每場都有唱時回傳 null。
  /// 依序：1～3 場 → 那幾天；只有 1～3 場沒唱 → 「那幾天以外」；
  /// 場次未對應但 Setlist 有 label → label；其餘 → Setlist 編號。
  PartialHint? partialHint(OverviewSong song) {
    if (!song.isPartial(setlists.length)) return null;
    final sung = shows.where((s) => song.setlistNos.contains(s.setlist));
    final notSung = shows.where(
        (s) => s.setlist != null && !song.setlistNos.contains(s.setlist));
    String days(Iterable<ConcertShow> list) =>
        list.map((s) => '${s.date.month}/${s.date.day}').toSet().join('・');

    if (sung.isNotEmpty && sung.length <= 3) return PartialHint(days(sung));
    if (notSung.isNotEmpty && notSung.length <= 3) {
      return PartialHint(days(notSung), except: true);
    }
    final labels = song.setlistNos.map((no) => setlist(no).label);
    if (labels.every((l) => l.isNotEmpty)) {
      return PartialHint(labels.join('・'));
    }
    return PartialHint('Setlist ${song.setlistNos.join('・')}');
  }

  /// 總覽：以預設 Setlist 為骨架，把其他 Setlist 才有的歌插在前一首共通歌之後。
  /// 歌以「歌名＋第幾次」辨識，同場唱兩次的歌各占一列。
  List<OverviewSong> get overview => _merged.overview;

  /// 第 no 份 Setlist 的歌；第幾次已和總覽對齊（見 [_align]）。
  List<SetlistSong> songsOf(int no) => _merged.setlists[no - 1];

  late final ({
    List<OverviewSong> overview,
    List<List<SetlistSong>> setlists
  }) _merged = _merge();

  ({List<OverviewSong> overview, List<List<SetlistSong>> setlists}) _merge() {
    if (setlists.isEmpty) return (overview: [], setlists: []);
    final base = defaultNo - 1;
    final merged = [...setlists[base].songs];
    final aligned = [for (final s in setlists) s.songs];

    for (var i = 0; i < setlists.length; i++) {
      if (i == base) continue;
      aligned[i] = _align(setlists[i].songs, merged);
      final keys = aligned[i].map((x) => x.key).toSet();
      var prev = -1;
      for (final song in aligned[i]) {
        final at = merged.indexWhere((x) => x.key == song.key);
        if (at >= 0) {
          prev = at;
          continue;
        }
        // 跳過這份 Setlist 沒有的歌，放在下一首共通歌之前
        var pos = prev + 1;
        while (pos < merged.length && !keys.contains(merged[pos].key)) {
          pos++;
        }
        merged.insert(pos, song);
        prev = pos;
      }
    }

    final keysOf = [for (final l in aligned) l.map((x) => x.key).toSet()];
    // 段落標題放在該段落在總覽裡的第一首歌前。同一個段落即使各份的開頭曲不同
    // 也只標一次；一份裡有多次アンコール時，第 1、2 次是不同段落，各自標示。
    final shown = <String>{};
    return (
      overview: [
        for (final song in merged)
          OverviewSong(
            song,
            [
              for (var i = 0; i < setlists.length; i++)
                if (keysOf[i].contains(song.key)) i + 1,
            ],
            section: song.part != null && shown.add(song.part!.id)
                ? song.part!.title
                : null,
          ),
      ],
      setlists: aligned,
    );
  }

  /// 決定這份 Setlist 的每首歌是總覽裡的「第幾次」。
  /// 同名歌兩邊次數相同就依序對應；次數不同時（例如某場在 MC 裡先哼一段），
  /// 讓前後曲目最像的那次對應，多出來的算新的一次。
  static List<SetlistSong> _align(
      List<SetlistSong> songs, List<SetlistSong> merged) {
    List<int> find(List<SetlistSong> list, String name) => [
          for (var i = 0; i < list.length; i++)
            if (list[i].song == name) i
        ];
    final result = [...songs];

    for (final name in songs.map((s) => s.song).toSet()) {
      final mine = find(songs, name), theirs = find(merged, name);
      final pairs = <int, int>{}; // songs 的位置 → merged 的位置
      if (mine.length == theirs.length) {
        for (var k = 0; k < mine.length; k++) {
          pairs[mine[k]] = theirs[k];
        }
      } else {
        final candidates = [
          for (final a in mine)
            for (final b in theirs)
              (a: a, b: b, score: _similarity(songs, a, merged, b))
        ]..sort((x, y) => y.score != x.score
            ? y.score - x.score
            : x.a != y.a
                ? x.a - y.a
                : x.b - y.b);
        for (final c in candidates) {
          if (!pairs.containsKey(c.a) && !pairs.containsValue(c.b)) {
            pairs[c.a] = c.b;
          }
        }
      }
      var extra = theirs.length;
      for (final a in mine) {
        final b = pairs[a];
        result[a] =
            songs[a].withOccurrence(b == null ? ++extra : merged[b].occurrence);
      }
    }
    return result;
  }

  /// 兩個位置前後各 3 首的相似度，越近的鄰居分數越高
  static int _similarity(
      List<SetlistSong> x, int i, List<SetlistSong> y, int j) {
    var score = 0;
    for (final side in [-1, 1]) {
      Set<String> around(List<SetlistSong> list, int at, int reach) => {
            for (var d = 1; d <= reach; d++)
              if (at + side * d >= 0 && at + side * d < list.length)
                list[at + side * d].song
          };
      for (var reach = 1; reach <= 3; reach++) {
        score += around(x, i, reach).intersection(around(y, j, reach)).length;
      }
    }
    return score;
  }
}

/// 部分場次提示：text 為日期、label 或 Setlist 編號；except 表示「這些場次以外」
class PartialHint {
  const PartialHint(this.text, {this.except = false});

  final String text;
  final bool except;
}

/// 總覽中的一首歌，以及出現在哪些 Setlist。
class OverviewSong {
  OverviewSong(this.song, this.setlistNos, {this.section});

  final SetlistSong song;
  final List<int> setlistNos;

  /// 總覽中這首歌前面要顯示的段落標題，沒有則為 null
  final String? section;

  /// 不是每份 Setlist 都有 → 只在部分場次演唱
  bool isPartial(int setlistCount) => setlistNos.length < setlistCount;
}

class Setlist {
  Setlist({required this.label, required this.isDefault, required this.items});

  final String label;
  final bool isDefault;
  final List<SetlistItem> items;

  factory Setlist.fromJson(Map<String, dynamic> json) => Setlist(
        label: json['label'] ?? '',
        isDefault: json['default'] == true,
        items: [for (final x in json['items'] ?? []) SetlistItem.fromJson(x)],
      );

  /// 只取歌曲，附上第幾次演唱與所在段落（例如アンコール）。
  late final List<SetlistSong> songs = () {
    final seen = <String, int>{};
    final sections = <String, int>{};
    final result = <SetlistSong>[];
    SetlistPart? part;
    String? header;
    for (final item in items) {
      if (item.type == SetlistItemType.section) {
        header = item.text;
        final nth = sections[item.text] = (sections[item.text] ?? 0) + 1;
        part = SetlistPart(item.text, nth);
      } else if (item.type == SetlistItemType.song) {
        final occurrence = seen[item.text] = (seen[item.text] ?? 0) + 1;
        result.add(SetlistSong(item.text, item.note, occurrence, header, part,
            no: item.no, label: item.label, poem: item.poem));
        header = null;
      }
    }
    return result;
  }();
}

enum SetlistItemType { song, mc, section }

class SetlistItem {
  SetlistItem(this.type, this.text,
      {this.note = '', this.no = '', this.label = '', this.poem = false});

  final SetlistItemType type;
  final String text;
  final String note;

  /// 以下只有夜会用到，見 [SetlistSong]
  final String no;
  final String label;
  final bool poem;

  /// 字串 → 歌；{song, note}、{mc}、{section}
  factory SetlistItem.fromJson(dynamic json) {
    if (json is String) return SetlistItem(SetlistItemType.song, json);
    final map = json as Map<String, dynamic>;
    if (map.containsKey('mc'))
      return SetlistItem(SetlistItemType.mc, map['mc']);
    if (map.containsKey('section')) {
      return SetlistItem(SetlistItemType.section, map['section']);
    }
    return SetlistItem(SetlistItemType.song, map['song'],
        note: map['note'] ?? '',
        no: map['no'] ?? '',
        label: map['label'] ?? '',
        poem: map['poem'] == true);
  }
}

/// Setlist 中的一個段落：同名段落依出現順序編號（第 1 次、第 2 次アンコール…）
class SetlistPart {
  SetlistPart(this.title, this.nth);

  final String title;
  final int nth;

  String get id => '$title#$nth';
}

class SetlistSong {
  SetlistSong(this.song, this.note, this.occurrence, this.section, this.part,
      {this.no = '', this.label = '', this.poem = false});

  /// Firestore songs 文件 ID
  final String song;
  final String note;

  /// 同一份 Setlist 中第幾次唱這首（1 起算）
  final int occurrence;

  /// 在自己的 Setlist 裡，這首歌前面的段落標題（例如アンコール），沒有則為 null
  final String? section;

  /// 這首歌所屬的段落，本編為 null
  final SetlistPart? part;

  /// 夜会歌單自己的曲號（詩詞另外編號），空字串則依順序編號
  final String no;

  /// 顯示的曲名與 songs 文件不同時才有（例如「二雙の舟」）
  final String label;

  /// 夜会的詩詞，曲名用藍色標示
  final bool poem;

  SetlistSong withOccurrence(int value) =>
      SetlistSong(song, note, value, section, part,
          no: no, label: label, poem: poem);

  String get key => '$song#$occurrence';
}

class ConcertShow {
  ConcertShow({
    required this.date,
    required this.venue,
    required this.area,
    required this.org,
    required this.open,
    required this.start,
    required this.fees,
    required this.setlist,
    required this.note,
  });

  final DateTime date;
  final String venue;
  final String area;
  final String org;
  final String open;
  final String start;
  final List<String> fees;
  final int? setlist;
  final String note;

  factory ConcertShow.fromJson(Map<String, dynamic> json) => ConcertShow(
        date: DateTime.parse(json['date']),
        venue: json['venue'] ?? '',
        area: json['area'] ?? '',
        org: json['org'] ?? '',
        open: json['open'] ?? '',
        start: json['start'] ?? '',
        fees: [for (final f in json['fees'] ?? []) f.toString()],
        setlist: json['setlist'],
        note: json['note'] ?? '',
      );

  /// 「和歌山県和歌山市」→「和歌山市」
  String get city {
    final rest = area.replaceFirst(RegExp(r'^(東京都|北海道|京都府|大阪府|.{2,3}県)'), '');
    final match = RegExp(r'^.+?[市区町村]').firstMatch(rest);
    return match?.group(0) ?? (rest.isEmpty ? area : rest);
  }
}

class CreditGroup {
  CreditGroup(this.group, this.rows);

  final String group;
  final List<List<String>> rows;

  factory CreditGroup.fromJson(Map<String, dynamic> json) => CreditGroup(
        json['group'] ?? '',
        [
          for (final r in json['rows'] ?? []) [for (final c in r) c.toString()]
        ],
      );
}

class ConcertGoods {
  ConcertGoods({
    required this.name,
    required this.spec,
    required this.price,
    required this.image,
  });

  final String name;
  final String spec;
  final String price;
  final String image;

  factory ConcertGoods.fromJson(Map<String, dynamic> json) => ConcertGoods(
        name: json['name'] ?? '',
        spec: json['spec'] ?? '',
        price: json['price'] ?? '',
        image: json['image'] ?? '',
      );
}

List<T> _list<T>(dynamic json, T Function(Map<String, dynamic>) parse) =>
    [for (final x in json ?? []) parse(x as Map<String, dynamic>)];
