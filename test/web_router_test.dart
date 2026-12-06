import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';
import 'package:project5_miyuki/navigation/web_paths.dart';
import 'package:project5_miyuki/navigation/web_router.dart';
import 'package:project5_miyuki/navigation/web_session.dart';
import 'package:project5_miyuki/screens/auth_system/login_or_register_page.dart';
import 'package:project5_miyuki/screens/concert/concert_page.dart';
import 'package:project5_miyuki/screens/concert/songlist_page.dart';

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
      WebPaths.concerts,
      WebPaths.concert('2007_0'),
      WebPaths.song('100人目の恋人'),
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
    router.go(WebPaths.concert('2007_0'));

    await tester.pumpWidget(MaterialApp.router(
      routerConfig: webRouterConfig(router),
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
    expect(router.routerDelegate.currentConfiguration.uri.path, WebPaths.home);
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
}
