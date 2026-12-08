import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project5_miyuki/class/Concert.dart';
import 'package:project5_miyuki/class/MyDecoder.dart';
import 'package:project5_miyuki/class/Song.dart';
import 'package:project5_miyuki/materials/web_theme.dart';
import 'package:project5_miyuki/screens/web_song_entry.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('$platform 短拖曳會捲動，手指微移仍可點選', (tester) async {
      var taps = 0;
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
              gestureSettings: mobileWebGestureSettings(
            const DeviceGestureSettings(),
            platform,
          )),
          child: Scaffold(
              body: ListView.builder(
            physics: const ClampingScrollPhysics(),
            controller: scroll,
            itemCount: 100,
            itemBuilder: (_, index) =>
                ListTile(title: Text('歌曲 $index'), onTap: () => taps++),
          )),
        );
      })));
      final start = tester.getCenter(find.text('歌曲 2'));
      final tap = await tester.startGesture(start);
      await tap.moveBy(const Offset(0, -3));
      await tap.up();
      expect(taps, 1);
      final drag = await tester.startGesture(start);
      await drag.moveBy(const Offset(0, -11));
      await drag.moveBy(const Offset(0, -5));
      await tester.pump();
      expect(scroll.offset, greaterThan(0));
      await drag.up();
      expect(taps, 1);
    });
  }

  testWidgets('等待歌曲時可返回，遲到的結果不會再開頁', (tester) async {
    final pending = Completer<Song>();
    var reads = 0;
    await tester.pumpWidget(MaterialApp(
        home: Builder(
      builder: (context) => Scaffold(
          body: TextButton(
              child: const Text('歌單'),
              onPressed: () {
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => WebSongEntry(
                              songId: '時代',
                              readSong: (_) {
                                reads++;
                                return pending.future;
                              },
                            )));
              })),
    )));
    await tester.tap(find.text('歌單'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('時代'), findsOneWidget);
    expect(reads, 1);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    pending.complete(Song(name: '時代', author: '', composer: ''));
    await tester.pump();
    expect(find.text('歌單'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('重複演唱採用對應曲序，缺少該次時保留第一筆', () {
    final concert =
        Concert(year: '2007', name: '', songs: ['01 時代', null, '03 時代']);
    expect(MyDecoder.videoIndex(concert, '時代', 2), 3);
    expect(MyDecoder.videoIndex(concert, '時代', 3), 1);
  });
}
