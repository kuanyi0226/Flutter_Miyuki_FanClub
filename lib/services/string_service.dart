import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../materials/web_theme.dart';

class StringService {
  static final Set<int> _warmedRunes = {};

  /// 表情符號與特殊符號不在網頁版字型裡，Flutter 遇到才下載，下載完成前會變成方塊；
  /// 資料一載入就先排版一次，讓它們提早下載。
  static void warmWebSymbols(Iterable<String?> texts) {
    if (!kIsWeb) return;
    final chars = StringBuffer();
    for (final text in texts) {
      for (final rune in (text ?? '').runes) {
        final symbol = rune >= 0x1F000 || (rune >= 0x2600 && rune < 0x2E80);
        if (symbol && _warmedRunes.add(rune)) chars.writeCharCode(rune);
      }
    }
    if (chars.isEmpty) return;
    final builder = ui.ParagraphBuilder(ui.ParagraphStyle())
      ..pushStyle(ui.TextStyle(fontFamilyFallback: yukiWebFonts))
      ..addText(chars.toString());
    builder.build().layout(const ui.ParagraphConstraints(width: 4000));
  }

  /// Return original Firestore IDs from the song list already loaded at login.
  static List<String> matchYukiSongIds(
    String question,
    Iterable<String> songs,
  ) {
    const aliases = {
      '銀の龍の背に乗って': ['銀龍の背に乗って', '騎在銀龍的背上', '銀龍'],
      '地上の星': ['地上的星'],
      '空と君のあいだに': ['天空與你之間', '天空和你之間'],
      '糸': ['いと'],
    };
    // Keep spaces in the searchable form so short Latin titles cannot match
    // inside ordinary words. Normalize underscores as title separators.
    String searchForm(String text) => katakanaToHiragana(
      fullwidthToHalfwidth(dashToSpace(text.toLowerCase())),
    ).replaceAll(RegExp(r'\s+'), ' ').trim();

    final prompt = searchForm(question);
    final matches = <({String id, int start, int end})>[];
    for (final id in songs) {
      for (final title in [id, ...(aliases[id] ?? const <String>[])]) {
        final key = searchForm(title);
        if (key.isEmpty) continue;
        final escaped = RegExp.escape(key);
        final pattern = RegExp(
          key.runes.length == 1
              ? '^$escaped\$|[「『《〈【"“]$escaped[」』》〉】"”]|'
                    '^$escaped(?=の|を|は|が|について|的|怎麼|何時|？|\\?)'
              : (RegExp(r'[a-z0-9]').hasMatch(key[0]) ? r'\b' : '') +
                    escaped +
                    (RegExp(r'[a-z0-9]').hasMatch(key[key.length - 1])
                        ? r'\b'
                        : ''),
        );
        for (final match in pattern.allMatches(prompt)) {
          matches.add((id: id, start: match.start, end: match.end));
        }
      }
    }
    matches.sort((a, b) => (b.end - b.start).compareTo(a.end - a.start));
    final selected = <({String id, int start, int end})>[];
    final ids = <String>{};
    for (final match in matches) {
      if (selected.any(
        (other) => other.start < match.end && match.start < other.end,
      )) {
        continue;
      }
      selected.add(match);
      ids.add(match.id);
      if (ids.length == 2) break;
    }
    return ids.toList();
  }

  //judge the matched song in searching system
  /// [kana] 是歌名的讀音，用假名也能找到
  static bool judgeSearchSongMatched(String query, String song,
      {String? kana}) {
    bool matched = false;
    String queryString = StringService.katakanaToHiragana(
        StringService.fullwidthToHalfwidth(query.trim().toLowerCase()));
    String songString = StringService.fullwidthToHalfwidth(
        StringService.katakanaToHiragana(
            StringService.dashToSpace('$song\n${kana ?? ''}'.toLowerCase())));
    List<String> queryList = queryString.split(' ');

    for (var query in queryList) {
      if (songString.contains(query)) {
        if (isLowercaseAZ(query)) {
          List<int> indices = findAllOccurrences(songString, query);
          for (int index in indices) {
            //dont search the case like, query: is, song: this...
            if (index == 0 || !isLowercaseAZ(songString[index - 1])) {
              matched = true;
              return matched;
            }
          }
        } else {
          //query is not english
          matched = true;
          return matched;
        }
      }
    }

    return matched;
  }

  /// 歌名後面的括號就是讀音時（「根雪（ねゆき）」），只留前面的歌名
  static String withoutKana(String title, String kana) =>
      title.replaceFirst(RegExp('[（(]${RegExp.escape(kana)}[）)]\$'), '');

  //Song Name
  static String dashToSpace(String originalString) {
    String result = 'Transform Error';
    result = originalString.replaceAll('_', ' ');
    return result;
  }

  static String fullwidthToHalfwidth(String input) {
    // Define the offset between fullwidth and halfwidth characters
    const int fullwidthOffset = 0xFEE0;

    // Convert the input string to a list of runes (Unicode code points)
    List<int> runes = input.runes.map((int rune) {
      // Check if the rune is within the fullwidth ASCII range
      if (rune >= 0xFF01 && rune <= 0xFF5E) {
        // Convert the fullwidth character to halfwidth by subtracting the offset
        return rune - fullwidthOffset;
      } else if (rune == 0x3000) {
        // Special case for the fullwidth space character
        return 0x0020;
      } else {
        // Return the rune as-is if it's not a fullwidth character
        return rune;
      }
    }).toList();

    // Convert the list of runes back to a string
    return String.fromCharCodes(runes);
  }

  static String katakanaToHiragana(String input) {
    // Define the offset between Katakana and Hiragana characters
    const int kanaOffset = 0x60;

    // Convert the input string to a list of runes (Unicode code points)
    List<int> runes = input.runes.map((int rune) {
      // Check if the rune is within the Katakana range
      if (rune >= 0x30A1 && rune <= 0x30F6) {
        // Convert the Katakana character to Hiragana by subtracting the offset
        return rune - kanaOffset;
      } else {
        // Return the rune as-is if it's not a Katakana character
        return rune;
      }
    }).toList();

    // Convert the list of runes back to a string
    return String.fromCharCodes(runes);
  }

  //Comment time (add zero)
  static String commentTimeFix(String commentTimeStamp) {
    int colonIndex = commentTimeStamp.lastIndexOf(':');
    String result = commentTimeStamp;
    //check hour
    if (commentTimeStamp[colonIndex - 2] == ' ') {
      result = insertCharAt(result, colonIndex - 1, '0');
    }
    //check minute
    if (colonIndex == commentTimeStamp.length - 2) {
      colonIndex = result.lastIndexOf(':');
      result = insertCharAt(result, colonIndex + 1, '0');
    }

    return result;
  }

  static String insertCharAt(String input, int index, String char) {
    if (index < 0 || index > input.length) {
      throw RangeError("Index out of bounds");
    }
    return input.substring(0, index) + char + input.substring(index);
  }

  static bool isLowercaseAZ(String input) {
    final regex = RegExp(r'^[a-z]+$');
    return regex.hasMatch(input);
  }

  //substring index
  static List<int> findAllOccurrences(String str, String substr) {
    List<int> indices = [];
    int startIndex = 0;

    while (true) {
      int index = str.indexOf(substr, startIndex);
      if (index == -1) {
        break; // No more occurrences
      }
      indices.add(index);
      startIndex =
          index + 1; // Move to the next character after the current match
    }

    return indices;
  }
}
