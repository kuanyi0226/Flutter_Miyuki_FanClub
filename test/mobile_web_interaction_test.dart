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

  testWidgets('鍵盤升起後，視窗裡正在輸入的欄位仍看得見', (tester) async {
    // iPhone：鍵盤升起後視窗只剩上半部
    tester.view.physicalSize = const Size(375, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final inset = ValueNotifier<double>(0);
    addTearDown(inset.dispose);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => ValueListenableBuilder<double>(
        valueListenable: inset,
        builder: (context, bottom, _) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(viewInsets: EdgeInsets.only(bottom: bottom)),
          child: child!,
        ),
      ),
      home: const AlertDialog(
        scrollable: true,
        title: Text('新增廣告'),
        content: Column(children: [
          SizedBox(height: 230),
          TextField(maxLines: null),
          SizedBox(height: 12),
          TextField(),
        ]),
        actions: [TextButton(onPressed: null, child: Text('儲存'))],
      ),
    ));
    for (final index in [0, 1]) {
      inset.value = 0;
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).at(index));
      await tester.pumpAndSettle();
      bool visible() {
        final field = tester.getRect(find.byType(EditableText).at(index));
        final view = tester.getRect(find.byType(SingleChildScrollView));
        return view.top <= field.top && field.bottom <= view.bottom;
      }

      inset.value = 390;
      await tester.pumpAndSettle();
      if (index == 0) expect(visible(), isFalse);
      revealFocusedField();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(visible(), isTrue, reason: '第 ${index + 1} 欄');
    }
  });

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
