import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:project5_miyuki/materials/InitData.dart';

/// 歌詞的一段：[label] 是段落前的 [1]、[2] 標記（沒有就是空字串）
typedef LyricsParagraph = ({String label, List<String> lines});

/// 對照的一組：一句日文配一句中文（行數不同的段落整段一組）
typedef LyricsGroup = ({List<String> jp, List<String> cn});

class Song {
  String name;
  String? author = '中島みゆき'; //作詞
  String? composer = '中島みゆき'; //作曲
  List? live;

  String? lyrics_jp;
  String? lyrics_cn;
  String? lyrics_en;
  String? translator; //中文譯者
  String? furigana; //日文歌詞的假名（見 readings）

  List? comment;
  String? review_cn;
  String? review_en;

  List? ratings;

  Song({
    required this.name,
    required this.author,
    required this.composer,
    this.live,
    this.lyrics_jp,
    this.lyrics_en,
    this.lyrics_cn,
    this.translator,
    this.furigana,
    this.comment,
    this.review_cn,
    this.review_en,
    this.ratings,
  });

  Map<String, dynamic> toJson() => {
        '1': name,
        '2': author,
        '3': composer,
        '4': live,
        '5': comment,
        '6': review_cn,
        '7': review_en,
        '8': _lyricsJpToJson(lyrics_jp, furigana),
        '9': _lyricsCnToJson(lyrics_cn, translator),
        '10': lyrics_en,
        '11': ratings,
      };

  /// 日文歌詞欄：有假名時是 {lyrics, furigana}，沒有就維持字串
  static dynamic _lyricsJpToJson(String? lyrics, String? furigana) =>
      (furigana ?? '') == ''
          ? lyrics
          : {'lyrics': lyrics ?? '', 'furigana': furigana};

  /// 中文歌詞欄：{lyrics, translator}；沒填譯者就不寫，沒有歌詞時是空字串
  static dynamic _lyricsCnToJson(String? lyrics, String? translator) =>
      (lyrics ?? '') == ''
          ? ''
          : {
              'lyrics': lyrics,
              if ((translator ?? '') != '') 'translator': translator,
            };

  static Song fromJson(Map<String, dynamic> json) {
    // 日文、中文歌詞欄：舊資料是字串，新資料是 map
    Map lyrics(String field) =>
        json[field] is Map ? json[field] : {'lyrics': json[field]};
    final jp = lyrics('8'), cn = lyrics('9');
    return Song(
        name: json['1'],
        author: json['2'],
        composer: json['3'],
        live: json['4'],
        // 少數歌曲的留言欄是空字串或空陣列；頁面固定用 [''] 表示沒有留言
        comment: json['5'] is List && json['5'].isNotEmpty ? json['5'] : [''],
        review_cn: json['6'],
        review_en: json['7'],
        lyrics_jp: jp['lyrics'],
        furigana: jp['furigana'],
        lyrics_cn: cn['lyrics'],
        translator: cn['translator'],
        lyrics_en: json['10'],
        ratings: json['11'],
      );
  }

  // 要標假名的字：漢字與數字
  static final _kanji =
      RegExp(r'[0-9０-９\u3400-\u9fff\uf900-\ufaff々〆ヶ]+');
  static final _digit = RegExp(r'[0-9０-９]');

  /// 假名表：以 % 分隔的「詞=讀音」，例如 走る=はしる%思い出=おもいで。
  /// 長的詞優先，同一個字在不同詞裡讀音不同時各寫各的。
  static List<(String, String)> readings(String? furigana) => [
        for (final entry in (furigana ?? '').split('%'))
          if (entry.split('=') case [final word, final reading]
              when word.trim() != '' && reading.trim() != '')
            (word.trim(), reading.trim()),
      ]..sort((a, b) => b.$1.length.compareTo(a.$1.length));

  // 歌詞裡直接寫在漢字後面的讀音，例如 女(ひと)、20才（はたち）
  static final _inlineReading = RegExp(
      r'([0-9０-９]*[\u3400-\u9fff\uf900-\ufaff々〆ヶ]+)[(（]([ぁ-ゖァ-ヺー]+)[)）]');

  // 括號前中間夾著假名的詞，例如 束の間(つかのま) 的「束の」
  static final _beforeInline = RegExp(
      r'([0-9０-９\u3400-\u9fff\uf900-\ufaff々〆ヶ]+)([のがつ])$');

  static bool hasInlineReading(String? lyrics) =>
      _inlineReading.hasMatch(lyrics ?? '');

  /// 括號讀音屬於前面幾個漢字：機嫌損(そこ)なう 只有「損」，人間(ひと) 是整個詞
  static int _inlineBaseLength(
      String kanji, String reading, List<(String, String)> readings) {
    bool starts(String text) =>
        readings.any((entry) => entry.$1.startsWith(text));
    if (starts(kanji)) return kanji.length;
    for (var i = kanji.length - 1; i > 0; i--) {
      if (readings.any((entry) => entry.$1 == kanji.substring(0, i)) &&
          starts(kanji.substring(i))) return kanji.length - i;
    }
    return reading.length < kanji.length ? 1 : kanji.length;
  }

  /// 一行歌詞標假名時要顯示的文字，與要標的範圍（起、迄、讀音）。
  /// 送假名不標，只標漢字的部分；歌詞裡用括號寫好的讀音優先，並拿掉括號。
  static ({String text, List<(int, int, String)> ruby}) rubyLine(
      String line, List<(String, String)> readings) {
    final text = StringBuffer();
    final inline = <(int, int, String)>[];
    var end = 0;
    for (final match in _inlineReading.allMatches(line)) {
      text.write(line.substring(end, match.start));
      final start = text.length;
      final before = _beforeInline.firstMatch(text.toString());
      text.write(match[1]!);
      end = match.end;
      // 讀音也含中間的假名：束＝つか、間＝ま
      final split = before == null
          ? null
          : RegExp('^(.+)${before[2]}(.+)\$').firstMatch(match[2]!);
      if (split != null) {
        inline
          ..add((before!.start, before.start + before[1]!.length, split[1]!))
          ..add((start, text.length, split[2]!));
        continue;
      }
      inline.add((
        text.length - _inlineBaseLength(match[1]!, match[2]!, readings),
        text.length,
        match[2]!,
      ));
    }
    text.write(line.substring(end));
    final plain = text.toString();
    return (
      text: plain,
      ruby: [
        ...inline,
        for (final ruby in _tableRuby(plain, readings))
          if (!inline.any((own) => ruby.$1 < own.$2 && own.$1 < ruby.$2)) ruby,
      ]..sort((a, b) => a.$1.compareTo(b.$1)),
    );
  }

  static List<(int, int, String)> _tableRuby(
      String line, List<(String, String)> readings) {
    final ruby = <(int, int, String)>[];
    if (_lyricsLabel.hasMatch(line)) return ruby;
    // 1=いち 不可以標到 10 或 21 的一部分
    bool insideNumber(int i) =>
        i > 0 &&
        i < line.length &&
        _digit.hasMatch(line[i - 1]) &&
        _digit.hasMatch(line[i]);
    var at = 0;
    while (at < line.length) {
      final match = insideNumber(at)
          ? null
          : readings
              .where((entry) =>
                  line.startsWith(entry.$1, at) &&
                  !insideNumber(at + entry.$1.length))
              .firstOrNull;
      if (match == null) {
        at++;
        continue;
      }
      final (word, reading) = match;
      final parts = _kanji.allMatches(word).toList();
      // 走る＋はしる → 「走」對 (.+)、「る」照字面，取出「はし」
      var pattern = '', end = 0;
      for (final part in parts) {
        pattern += '${RegExp.escape(word.substring(end, part.start))}(.+?)';
        end = part.end;
      }
      final split =
          RegExp('^$pattern${RegExp.escape(word.substring(end))}\$')
              .firstMatch(reading);
      if (split == null) {
        ruby.add((at, at + word.length, reading));
      } else {
        for (final (i, part) in parts.indexed) {
          ruby.add((at + part.start, at + part.end, split.group(i + 1)!));
        }
      }
      at += word.length;
    }
    return ruby;
  }

  static final _lyricsLabel = RegExp(r'^\s*\[\d+\]\s*$');

  /// 以空行分段；[1]、[2] 標記不算歌詞行，中文沒寫標記也對得上
  static List<LyricsParagraph> lyricsParagraphs(String? lyrics) {
    final paragraphs = <LyricsParagraph>[];
    var label = '';
    var lines = <String>[];
    void close() {
      if (lines.isEmpty) return;
      paragraphs.add((label: label, lines: lines));
      label = '';
      lines = [];
    }

    for (final line in (lyrics ?? '').split('%')) {
      if (line.trim().isEmpty) {
        close();
      } else if (_lyricsLabel.hasMatch(line)) {
        close();
        label = line.trim();
      } else {
        lines.add(line);
      }
    }
    close();
    return paragraphs;
  }

  /// 不是空行，也不是 [1]、[2] 標記
  static bool isLyricsLine(String line) =>
      line.trim().isNotEmpty && !_lyricsLabel.hasMatch(line);

  /// 中文和日文的格式逐行相同時，回傳每一行日文對應的中文（還沒翻譯的是空字串）；
  /// 格式不同或沒有中文時回傳 null
  static List<String>? sameFormatLines(String? jp, String? cn) {
    if ((cn ?? '').replaceAll('%', '').trim().isEmpty) return null;
    final jpLines = (jp ?? '').split('%');
    final cnLines = cn!.split('%');
    for (final (i, line) in cnLines.indexed) {
      final lyrics = i < jpLines.length && isLyricsLine(jpLines[i]);
      if (line.trim().isNotEmpty && lyrics != isLyricsLine(line)) return null;
    }
    return [
      for (var i = 0; i < jpLines.length; i++)
        i < cnLines.length ? cnLines[i] : '',
    ];
  }

  /// 日中對照：每段照行的順序一句對一句；行數不同的段落整段一組。
  /// 格式逐行相同時，還沒翻譯的句子中文留空。
  /// 兩邊段落數不同（或缺一種語言）就無法對照，回傳 null。
  static List<({String label, List<LyricsGroup> groups})>? alignLyrics(
      String? jp, String? cn) {
    final jpParagraphs = lyricsParagraphs(jp);
    final sameFormat = sameFormatLines(jp, cn);
    if (sameFormat != null) {
      final jpLines = jp!.split('%');
      final cnLines = [
        for (final (i, line) in jpLines.indexed)
          if (isLyricsLine(line)) sameFormat[i],
      ].iterator;
      return [
        for (final p in jpParagraphs)
          (
            label: p.label,
            groups: [
              for (final line in p.lines)
                (
                  jp: [line],
                  cn: [
                    if (cnLines.moveNext() && cnLines.current.trim() != '')
                      cnLines.current,
                  ],
                ),
            ],
          ),
      ];
    }
    final cnParagraphs = lyricsParagraphs(cn);
    if (jpParagraphs.isEmpty || jpParagraphs.length != cnParagraphs.length) {
      return null;
    }
    return [
      for (final (i, p) in jpParagraphs.indexed)
        (
          label: p.label,
          groups: p.lines.length == cnParagraphs[i].lines.length
              ? [
                  for (final (n, line) in p.lines.indexed)
                    (jp: [line], cn: [cnParagraphs[i].lines[n]]),
                ]
              : [(jp: p.lines, cn: cnParagraphs[i].lines)],
        ),
    ];
  }

  static Future<Song> readSong(String name) async {
    var document =
        await FirebaseFirestore.instance.collection('songs').doc(name).get();
    if (document.exists) {
      Map<String, dynamic>? data = document.data();
      Song currSong = Song.fromJson(data!);
      if (currSong.ratings == null) currSong.ratings = [];
      return currSong;
    } else {
      return Song(
        name: 'error',
        author: 'error',
        composer: 'error',
        live: null,
        lyrics_jp: '',
        lyrics_cn: '',
        lyrics_en: '',
        comment: null,
        review_cn: '',
        review_en: '',
        ratings: [],
      );
    }
  }

  // 管理員修改歌詞（以 % 分行）；只寫有變動的欄位，成功後才更新 [song]
  static Future<void> updateLyrics(Song song,
      {required String jp,
      required String cn,
      required String en,
      required String furigana,
      required String translator}) async {
    final changes = <String, dynamic>{
      if (jp != (song.lyrics_jp ?? '') || furigana != (song.furigana ?? ''))
        '8': _lyricsJpToJson(jp, furigana),
      if (cn != (song.lyrics_cn ?? '') ||
          translator != (song.translator ?? ''))
        '9': _lyricsCnToJson(cn, translator),
      if (en != (song.lyrics_en ?? '')) '10': en,
    };
    if (changes.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('songs')
        .doc(song.name)
        .update(changes);
    song.lyrics_jp = jp;
    song.lyrics_cn = cn;
    song.lyrics_en = en;
    song.furigana = furigana;
    song.translator = translator;
  }

  //add comment
  static Future addComment(String songName, String newComment) async {
    Song currSong = await Song.readSong(songName);
    List<dynamic>? currComments = currSong.comment;
    if (currComments!.elementAt(0) == '') {
      //every song's comment was init as ''
      currComments.clear();
    }
    currComments.add(newComment);
    await FirebaseFirestore.instance
        .collection('songs')
        .doc(songName)
        .update({'5': currComments});
  }

  //delete comment
  static Future deleteComment(String songName, String deleteComment) async {
    Song currSong = await Song.readSong(songName);
    List<dynamic>? currComments = currSong.comment;
    //find target comment in the list
    for (int i = 0; i < currComments!.length; i++) {
      if (currComments.elementAt(i) == deleteComment) {
        currComments.removeAt(i); //delete comment
        break;
      }
    }
    //avoid error: don't let the list be empty
    if (currComments.isEmpty) {
      currComments.add('');
    }
    await FirebaseFirestore.instance
        .collection('songs')
        .doc(songName)
        .update({'5': currComments});
  }

  //updateRatings
  static Future<List> updateRatings(String songName, double newRating) async {
    Song currSong = await Song.readSong(songName);
    String userId = InitData.miyukiUser.uid!;
    String ratingStr = '[${newRating.toStringAsFixed(1)}]$userId';
    List<dynamic>? currRatings = currSong.ratings;
    if (currRatings!.isEmpty || currRatings == null) {
      currRatings = [];
    } else {
      if (currRatings.elementAt(0) == '') {
        //if song's ratings was init as ''
        currRatings = [];
      }
    }
    bool exist = false;
    for (int i = 0; i < currRatings.length; i++) {
      if (currRatings[i].contains(userId)) {
        currRatings[i] = ratingStr;
        exist = true;
        break;
      }
    }
    if (!exist) currRatings.add(ratingStr);

    await FirebaseFirestore.instance
        .collection('songs')
        .doc(songName)
        .update({'11': currRatings});

    return currRatings;
  }

  //the score user rated in the list
  static double readRating(List ratings) {
    for (int i = 0; i < ratings.length; i++) {
      if (ratings[i].contains(InitData.miyukiUser.uid)) {
        final regex = RegExp(
            r'\[?(\d+(\.\d+)?)\]?'); // Regex to match numbers with optional brackets
        final match = regex.firstMatch(ratings[i]);
        if (match != null) {
          return double.tryParse(match.group(1) ?? '')!;
        }
        break;
      }
    }
    return 0;
  }

  //user rated in the list before?
  static bool inRatingList(List ratings) {
    for (int i = 0; i < ratings.length; i++) {
      if (ratings[i].contains(InitData.miyukiUser.uid)) {
        return true;
      }
    }
    return false;
  }
}
