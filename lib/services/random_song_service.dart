import 'package:project5_miyuki/materials/InitData.dart';

/// 今日の曲：想成一本 1024 頁的日曆，每天翻一頁。每首歌由歌名算出自己寫在哪一頁，
/// 所以每個人算出來都一樣、一本翻完每首歌都會輪到，歌單增加時也不用調整這裡。
class RandomSongService {
  // 日曆的第 1 頁；統一用日本時間換日
  static final _firstDay = DateTime.utc(2026, 12, 23);

  static void selectSong() {
    InitData.todaySong = InitData.allSongs.isEmpty
        ? 'No Song'
        : pickSong(InitData.allSongs, dayOf(DateTime.now()));
  }

  /// 從第 1 頁那天起過了幾天
  static int dayOf(DateTime now) => now
      .toUtc()
      .add(const Duration(hours: 9))
      .difference(_firstDay)
      .inDays;

  static String pickSong(List<String> songs, int day) {
    var pages = 1024;
    while (pages < songs.length) pages *= 2; // 歌比頁數多時自動加頁
    final book = day ~/ pages; // 第幾本日曆
    final calendar = List<String?>.filled(pages, null);

    for (final song in [...songs]..sort()) {
      var page = _pageOf(song, book) % pages;
      while (calendar[page] != null) page = (page + 1) % pages; // 有歌了就放下一頁
      calendar[page] = song;
    }

    var today = day % pages;
    // 空白頁往後跳 301 頁借一首；301 是奇數，一定會走遍每一頁
    while (calendar[today] == null) today = (today + 301) % pages;
    return calendar[today]!;
  }

  // 把歌名每個字的編號混成一個數字；每本日曆的算法略有不同，順序才不會重複
  static int _pageOf(String song, int book) {
    var number = book * 100;
    for (final code in song.codeUnits) {
      number = (number * (31 + book) + code) % 1000003;
    }
    return number;
  }
}
