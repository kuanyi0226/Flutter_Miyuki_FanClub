import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project5_miyuki/class/ArchiveItem.dart';
import 'package:project5_miyuki/class/Concert.dart';
import 'package:project5_miyuki/class/ReleaseCatalog.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';
import 'package:project5_miyuki/materials/InitData.dart';
import 'package:project5_miyuki/navigation/web_paths.dart';
import 'package:project5_miyuki/navigation/web_router.dart';
import 'package:project5_miyuki/navigation/web_session.dart';
import 'package:project5_miyuki/screens/auth_system/login_or_register_page.dart';
import 'package:project5_miyuki/screens/concert/concert_page.dart';
import 'package:project5_miyuki/screens/concert/songlist_page.dart';
import 'package:project5_miyuki/screens/live/live_page.dart';
import 'package:project5_miyuki/screens/live/other_live_page.dart';
import 'package:project5_miyuki/widgets/ClubCachedImage.dart';

class _TestSession extends ChangeNotifier implements WebSession {
  @override
  WebSessionStatus status = WebSessionStatus.checking;

  void setStatus(WebSessionStatus value) {
    status = value;
    notifyListeners();
  }

  @override
  void retry() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('登入後只接受站內目標，保留編碼後的歌曲名稱', () {
    final song = WebPaths.song('100人目の恋人 #?', concertId: '2007_0', track: 2);
    expect(WebPaths.afterLogin(Uri.parse(WebPaths.loginFor(Uri.parse(song)))),
        song);
    expect(WebPaths.afterLogin(Uri.parse('/login?next=//example.com')), '/');
    expect(WebPaths.afterLogin(Uri.parse('/login?next=/login')), '/');
  });

  testWidgets('未登入直開任何指定頁都導入同一登入入口', (tester) async {
    final session = _TestSession()..setStatus(WebSessionStatus.signedOut);
    final router = createWebRouter(session);
    addTearDown(session.dispose);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      routerConfig: webRouterConfig(router),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ));
    await tester.pumpAndSettle();

    for (final path in [
      WebPaths.home,
      WebPaths.live,
      WebPaths.lives('other'),
      WebPaths.otherLive('o2002_1'),
      WebPaths.archive,
      WebPaths.archives('tv'),
      WebPaths.archiveItem('radio', 'ann'),
      WebPaths.concerts,
      WebPaths.concert('2007_0'),
      WebPaths.yakais,
      WebPaths.yakai('y1989'),
      WebPaths.song('100人目の恋人'),
      WebPaths.release('miyuki-yccw-00004'),
      WebPaths.chat,
      WebPaths.world,
    ]) {
      router.go(path);
      await tester.pumpAndSettle();
      final uri = router.routerDelegate.currentConfiguration.uri;
      expect(uri.path, WebPaths.login);
      expect(uri.queryParameters['next'], path == '/' ? null : path);
      expect(find.byType(LoginOrRegisterPage), findsOneWidget);
      expect(find.byType(SonglistPage), findsNothing);
    }
  });

  testWidgets('登入後的目標不存在時回到首頁', (tester) async {
    final session = _TestSession()..setStatus(WebSessionStatus.signedOut);
    final router =
        createWebRouter(session, homeBuilder: (_) => const Text('home'));
    addTearDown(session.dispose);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      routerConfig: webRouterConfig(router),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ));
    router.go('/login?next=/releases');
    await tester.pumpAndSettle();
    session.setStatus(WebSessionStatus.ready);
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, WebPaths.home);
    expect(find.text('home'), findsOneWidget);
  });

  test('資料室：每筆資料都讀得到，小標籤、封面與歌曲連結都存在', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final songs = File('songs.json').readAsStringSync();
    for (final type in ArchiveType.values) {
      final items = await ArchiveItem.load(type);
      expect(items, isNotEmpty);
      final ids = [
        for (final item in items)
          if (item.id != null) item.id
      ];
      expect(ids.toSet().length, ids.length, reason: '$type id 重複');
      for (final item in items) {
        // 有「全部」的分類（活動）可以不填 group
        expect(
            type.groups.contains(item.group) ||
                item.group == null &&
                    (type.groups.isEmpty || type.groups.contains('all')),
            isTrue,
            reason: item.title);
        final entries =
            item.id == null ? <ArchiveEntry>[] : await item.loadEntries();
        final keys = [
          for (final entry in entries)
            '${entry.date} ${entry.label} ${entry.place}'
        ];
        expect(keys.toSet().length, keys.length, reason: '${item.title} 重複');
        if (type == ArchiveType.releases || type == ArchiveType.movies) {
          expect(item.cover, isNotNull, reason: '${item.title} 沒有封面');
        }
        for (final cover in [
          item.cover,
          for (final entry in entries) entry.cover
        ].nonNulls) {
          expect(
              File('assets/images/archive_covers/$cover').existsSync(), isTrue,
              reason: cover);
        }
        for (final song in [
          ...item.songs,
          for (final entry in entries) ...entry.songs
        ]) {
          if (song.id != null) {
            expect(songs.contains('"${song.id}"'), isTrue, reason: song.id);
          }
        }
      }
    }
  });

  test('公開頁用到的網址，App 都有對應的頁面', () {
    final session = _TestSession();
    final router = createWebRouter(session);
    addTearDown(session.dispose);
    addTearDown(router.dispose);
    bool found(String path) =>
        !router.configuration.findMatch(Uri.parse(path)).isError;
    for (final path in [
      WebPaths.home,
      WebPaths.concerts,
      WebPaths.concert('2007_0'),
      WebPaths.yakais,
      WebPaths.otherLive('o2026_0'),
      WebPaths.yakai('y1989'),
      WebPaths.song('時代'),
      WebPaths.release('miyuki-10421'),
      WebPaths.archive,
      WebPaths.archives('radio'),
      WebPaths.archiveItem('radio', 'ann'),
    ]) {
      expect(found(path), isTrue, reason: path);
    }
    expect(found('/releases'), isFalse);
  });

  testWidgets('等初始化完成才開啟原本指定的演唱會', (tester) async {
    final session = _TestSession()..setStatus(WebSessionStatus.signedOut);
    final router = createWebRouter(session);
    addTearDown(session.dispose);
    addTearDown(router.dispose);
    final target = WebPaths.concert('2007_0');
    router.go(target);

    await tester.pumpWidget(MaterialApp.router(
      routerConfig: webRouterConfig(router),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ));
    await tester.pumpAndSettle();
    expect(find.byType(LoginOrRegisterPage), findsOneWidget);

    session.setStatus(WebSessionStatus.loading);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(SonglistPage), findsNothing);

    session.setStatus(WebSessionStatus.ready);
    await tester.pump();
    expect(router.routerDelegate.currentConfiguration.uri.path, target);
    expect(find.byType(SonglistPage), findsOneWidget);

    session.setStatus(WebSessionStatus.signedOut);
    await tester.pumpAndSettle();
    expect(find.byType(SonglistPage), findsNothing);
    expect(router.routerDelegate.currentConfiguration.uri.path, WebPaths.login);
  });

  testWidgets('公開演唱會沿用登入回跳，歌曲路由仍受保護', (tester) async {
    final session = _TestSession()..setStatus(WebSessionStatus.signedOut);
    final publicPaths = <String?>[];
    final router = createWebRouter(
      session,
      publicConcertsEnabled: true,
      onWebSession: (path, status) {
        publicPaths.add(path);
      },
    );
    addTearDown(session.dispose);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      routerConfig: webRouterConfig(router),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ));

    final list = WebPaths.concerts;
    // Use an unbundled concert ID to test routing without member image I/O.
    final detail = WebPaths.concert('9998_42');
    for (final target in [list, detail]) {
      router.go(target);
      // 此測試只驗證路由與 AppBar；未注入讀檔結果，因此不能等待 spinner 停止。
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(router.routerDelegate.currentConfiguration.uri.path, target);
      expect(publicPaths.last, target);
      expect(find.byType(target == list ? ConcertPage : SonglistPage),
          findsOneWidget);
      expect(find.byKey(const ValueKey('concert-guest-login')).hitTestable(),
          findsOneWidget);
    }

    await tester
        .tap(find.byKey(const ValueKey('concert-guest-login')).hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byType(LoginOrRegisterPage), findsOneWidget);
    session.setStatus(WebSessionStatus.ready);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(router.routerDelegate.currentConfiguration.uri.path, detail);
    expect(find.byType(SonglistPage), findsOneWidget);

    session.setStatus(WebSessionStatus.signedOut);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final song = WebPaths.song('100人目の恋人 #?');
    router.go(song);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    final login = router.routerDelegate.currentConfiguration.uri;
    expect(login.path, WebPaths.login);
    expect(login.queryParameters['next'], song);
    expect(find.byType(LoginOrRegisterPage), findsOneWidget);
  });

  testWidgets('資料室不登入也能看但沒有圖片，登入後停在同一頁並顯示圖片', (tester) async {
    final session = _TestSession()..setStatus(WebSessionStatus.signedOut);
    final router = createWebRouter(session, publicConcertsEnabled: true);
    addTearDown(session.dispose);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      routerConfig: webRouterConfig(router),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ));
    // 讀檔要在真實時間完成，分幾輪等待
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    String location() =>
        router.routerDelegate.currentConfiguration.uri.toString();
    final login = find.byKey(const ValueKey('concert-guest-login'));
    for (final (target, title) in [
      (WebPaths.archives('movies'), '中島みゆきLIVE 歌旅劇場版'),
      (WebPaths.archiveItem('movies', 'utatabi'), '中島みゆきLIVE 歌旅劇場版'),
      (WebPaths.archives('releases'), null),
    ]) {
      session.setStatus(WebSessionStatus.signedOut);
      router.go(target);
      await settle();
      expect(location(), target);
      if (title != null) {
        await tester.scrollUntilVisible(find.text(title), 300,
            scrollable: find
                .descendant(
                    of: find.byType(CustomScrollView),
                    matching: find.byType(Scrollable))
                .first);
      }
      expect(find.byType(Image), findsNothing);

      await tester.tap(login.hitTestable());
      await settle();
      expect(find.byType(LoginOrRegisterPage), findsOneWidget);
      session.setStatus(WebSessionStatus.loading);
      await tester.pump();
      session.setStatus(WebSessionStatus.ready);
      await settle();
      expect(location(), target);
      expect(login, findsNothing);
      expect(find.byType(Image), findsWidgets);
    }
  });

  testWidgets('演唱會網址能還原瀏覽紀錄並保留站內返回', (tester) async {
    final session = _TestSession()..setStatus(WebSessionStatus.ready);
    final router = createWebRouter(session);
    addTearDown(session.dispose);
    addTearDown(router.dispose);
    router.go(WebPaths.concerts);

    await tester.pumpWidget(MaterialApp.router(
      routerConfig: webRouterConfig(router),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ));
    await tester.pump();
    final provider = router.routeInformationProvider;
    final listLocation = router.routeInformationParser
        .restoreRouteInformation(router.routerDelegate.currentConfiguration)!;
    expect(find.byType(ConcertPage), findsOneWidget);
    expect(listLocation.uri.path, WebPaths.concerts);

    final detailPath = WebPaths.concert('2007_0');
    router.push(detailPath);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    final detailLocation = router.routeInformationParser
        .restoreRouteInformation(router.routerDelegate.currentConfiguration)!;
    expect(detailLocation.uri.path, detailPath);
    expect(find.byType(SonglistPage), findsOneWidget);

    await provider.didPushRouteInformation(listLocation);
    await tester.pump();
    expect(
      router.routeInformationParser
          .restoreRouteInformation(router.routerDelegate.currentConfiguration)!
          .uri
          .path,
      WebPaths.concerts,
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(ConcertPage), findsOneWidget);
    expect(find.byType(SonglistPage), findsNothing);

    await provider.didPushRouteInformation(detailLocation);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(SonglistPage), findsOneWidget);
    expect(router.canPop(), isTrue);
    router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(ConcertPage), findsOneWidget);
    expect(find.byType(SonglistPage), findsNothing);
  });

  testWidgets('現場：看完「其他」的曲目回到同一標籤，再返回首頁', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = _TestSession()..setStatus(WebSessionStatus.ready);
    final router =
        createWebRouter(session, homeBuilder: (_) => const Text('home'));
    addTearDown(session.dispose);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      routerConfig: webRouterConfig(router),
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ));
    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
    }

    Uri location() => router.routeInformationParser
        .restoreRouteInformation(router.routerDelegate.currentConfiguration)!
        .uri;
    await settle();

    // 海報快取需要一個資料夾；測試環境抓不到圖，會顯示分類圖示
    final cacheDir = Directory.systemTemp.createTempSync('yuki_test');
    addTearDown(() => cacheDir.deleteSync(recursive: true));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => cacheDir.path);
    await tester.runAsync(ClubCachedImage.initializeCache);
    InitData.concertList = [Concert(name: '', year: '2007', year_index: '0')];
    addTearDown(() => InitData.concertList = []);
    router.push(WebPaths.lives('other'));
    await settle();
    // 讀檔要在真實時間完成，分幾輪等待
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    // 電腦與手機寬度都不能溢出
    for (final size in [const Size(1200, 800), const Size(375, 812)]) {
      tester.view.physicalSize = size;
      await settle();
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.byKey(ValueKey(WebPaths.otherLive('o1986_0'))));
    await settle();
    expect(find.byType(OtherLivePage), findsOneWidget);
    expect(find.textContaining('港からやって来た女'), findsOneWidget);
    // 資訊和曲目在同一頁，沒有公演日程分頁
    expect(find.text('黒澤フィルムスタジオ'), findsOneWidget);
    expect(find.text('公演日程'), findsNothing);

    router.pop();
    await settle();
    expect(location().toString(), '/live?type=other');
    router.pop();
    await settle();
    expect(find.text('home'), findsOneWidget);
    expect(find.byType(LivePage), findsNothing);
  });

  testWidgets('資料室：換分類、看完詳細頁回到同一標籤，再返回首頁', (tester) async {
    final session = _TestSession()..setStatus(WebSessionStatus.ready);
    final router = createWebRouter(session,
        homeBuilder: (_) => const Scaffold(body: Text('home')));
    addTearDown(session.dispose);
    addTearDown(router.dispose);
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(MaterialApp.router(
      routerConfig: webRouterConfig(router),
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ));
    // 讀檔要在真實時間完成，分幾輪等待
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    String location() => router.routeInformationParser
        .restoreRouteInformation(router.routerDelegate.currentConfiguration)!
        .uri
        .toString();
    await settle();
    router.push(WebPaths.archives('radio'));
    await settle();
    // 每一類在電腦與手機寬度都不能溢出
    for (final size in [const Size(1200, 800), const Size(375, 812)]) {
      tester.view.physicalSize = size;
      for (final name in ['電視', '電影', '活動', '廣播']) {
        await tester.tap(find.text(name).first);
        await settle();
        expect(tester.takeException(), isNull);
      }
    }
    // 書籍在「作品」的最後一個小標籤
    await tester.tap(find.text('作品').first);
    await settle();
    // 封面要在卡片正中，不能頂到邊
    for (final card in tester.widgetList<Card>(find.byType(Card))) {
      final box = tester.getRect(find.byWidget(card));
      final cover = tester.getRect(find
          .descendant(of: find.byWidget(card), matching: find.byType(ClipRRect))
          .first);
      expect(cover.top - box.top, greaterThanOrEqualTo(8));
      expect(cover.center.dy, moreOrLessEquals(box.center.dy, epsilon: 1));
      expect(cover.width, cover.height);
    }
    await tester.tap(find.text('書籍'));
    await settle();
    expect(find.text('にほんの詩集 中島みゆき詩集'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // 活動：全部、歌緣、展覽
    await tester.tap(find.text('活動').first);
    await settle();
    expect(find.textContaining('Yamaha Guitar'), findsOneWidget);
    await tester.tap(find.text('歌緣'));
    await settle();
    expect(find.textContaining('RESPECT LIVE 2027'), findsOneWidget);
    expect(find.textContaining('Yamaha Guitar'), findsNothing);
    await tester.tap(find.text('展覽').first);
    await settle();
    expect(find.textContaining('Yamaha Guitar'), findsOneWidget);
    expect(find.textContaining('RESPECT LIVE'), findsNothing);
    await tester.tap(find.text('廣播').first);
    await settle();
    expect(location(), '/archive?type=radio');

    await tester.tap(find.text('中島みゆきのオールナイトニッポン 月イチ'));
    await settle();
    expect(location(), '/archive/radio/ann_tsukiichi');
    expect(find.text('第1回'), findsOneWidget);
    expect(tester.takeException(), isNull);

    router.pop();
    await settle();
    expect(location(), '/archive?type=radio');
    router.pop();
    await settle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('直開曲目頁可用共用返回鍵回首頁', (tester) async {
    final session = _TestSession()..setStatus(WebSessionStatus.ready);
    int homeBuilds = 0;
    final router = createWebRouter(
      session,
      homeBuilder: (context) {
        homeBuilds++;
        return const Scaffold(body: Text('測試首頁'));
      },
    );
    addTearDown(session.dispose);
    addTearDown(router.dispose);
    router.go('${WebPaths.concert('2007_0')}?type=x');
    final config = webRouterConfig(router);

    await tester.pumpWidget(MaterialApp.router(
      routerConfig: config,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ));
    await tester.pump();
    expect(homeBuilds, 0);
    expect(find.byType(BackButton), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('測試首頁'), findsOneWidget);
    // 網址列不留下前一頁的參數
    expect(config.routeInformationProvider!.value.uri.toString(), WebPaths.home);
  });

  testWidgets('直開頁面能替換目前路由', (tester) async {
    final session = _TestSession()..setStatus(WebSessionStatus.ready);
    final router = createWebRouter(session);
    addTearDown(session.dispose);
    addTearDown(router.dispose);
    router.go(WebPaths.concert('invalid'));
    await tester.pumpWidget(MaterialApp.router(
      routerConfig: webRouterConfig(router),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ));
    await tester.pumpAndSettle();

    final destination = WebPaths.concert('another-invalid');
    router.pushReplacement(destination);
    await tester.pumpAndSettle();
    expect(
      router.routeInformationParser
          .restoreRouteInformation(router.routerDelegate.currentConfiguration)!
          .uri
          .path,
      destination,
    );
    expect(tester.takeException(), isNull);
  });

  group('發行頁', () {
    test('同一發行物內有多個錄音版本時，歌曲索引只列一次', () async {
      final catalog = await ReleaseCatalog.load();
      final release = catalog.byId('miyuki-yccw-30088')!;
      expect(
          release.tracks.where((track) => track.songId == '心音'), hasLength(2));
      expect(release.tracks.lastWhere((track) => track.songId != null).note,
          'TV-MIX');
      expect(catalog.forSong('心音').where((item) => item.id == release.id),
          hasLength(1));
    });

    test('本人錄音與提供曲的同一首歌共用歌曲索引', () async {
      final catalog = await ReleaseCatalog.load();
      expect(
        catalog.forSong('かもめはかもめ').map((release) => release.artist),
        containsAll(['中島みゆき', '研ナオコ']),
      );
    });

    testWidgets('小螢幕可展開曲目的版本與製作資料', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final session = _TestSession()..setStatus(WebSessionStatus.ready);
      final router = createWebRouter(
        session,
        homeBuilder: (_) => const Scaffold(body: Text('測試首頁')),
      );
      addTearDown(session.dispose);
      addTearDown(router.dispose);
      await tester.runAsync(ReleaseCatalog.load);
      router.go(WebPaths.release('miyuki-yccw-00004'));
      await tester.pumpWidget(MaterialApp.router(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: webRouterConfig(router),
      ));
      await tester.pumpAndSettle();

      expect(find.text('私の声が聞こえますか'), findsOneWidget);
      expect(find.text('作詞'), findsNothing);
      final firstTrack = find.widgetWithText(ExpansionTile, 'あぶな坂');
      final arrow = find.descendant(
        of: firstTrack,
        matching: find.byIcon(Icons.expand_more),
      );
      final title = tester.getRect(find.text('あぶな坂'));
      final whitespace = Offset(
        (title.right + tester.getTopLeft(arrow).dx) / 2,
        title.center.dy,
      );

      await tester.tapAt(whitespace);
      await tester.pumpAndSettle();
      expect(find.text('作詞'), findsOneWidget);
      expect(find.text('中島みゆき'), findsWidgets);
      expect(find.text('編曲'), findsOneWidget);
      expect(find.text('西崎進'), findsOneWidget);

      await tester.tap(arrow);
      await tester.pumpAndSettle();
      expect(find.text('作詞'), findsNothing);
      await tester.tap(arrow);
      await tester.pumpAndSettle();
      expect(find.text('作詞'), findsOneWidget);
      expect(find.text('中島みゆき'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('測試首頁'), findsOneWidget);
    });
  });
}
