import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:project5_miyuki/screens/auth_system/auth_page.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';

import './l10n/l10n.dart';
import './materials/web_theme.dart';
import './navigation/web_router.dart';
import './navigation/web_session.dart';
import './screens/web_home_viewport.dart'
    if (dart.library.js_interop) './screens/web_home_viewport_web.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

class MyApp extends StatefulWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final WebSession _webSession;
  late final GoRouter _webRouter;
  late final RouterConfig<RouteMatchList> _webRouterConfig;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      listenWebKeyboardInset();
      webKeyboardInset.addListener(_onKeyboardInset);
      _webSession = WebSession();
      _webRouter = createWebRouter(
        _webSession,
        publicConcertsEnabled: const bool.fromEnvironment('PUBLIC_CONCERTS', defaultValue: true),
        onWebSession: setWebPublicConcert,
      );
      _webRouterConfig = webRouterConfig(_webRouter);
    }
  }

  void _onKeyboardInset() {
    if (webKeyboardInset.value > 0) revealFocusedField();
  }

  @override
  void dispose() {
    if (kIsWeb) {
      webKeyboardInset.removeListener(_onKeyboardInset);
      _webRouter.dispose();
      _webSession.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    //check internet connections
    return StreamProvider<InternetConnectionStatus>(
      initialData: InternetConnectionStatus.connected,
      create: (_) {
        if (kIsWeb) return Stream.value(InternetConnectionStatus.connected);
        return InternetConnectionChecker().onStatusChange;
      },
      child: kIsWeb
          ? _buildWebApp()
          : MaterialApp(
              debugShowCheckedModeBanner: false,
              title: '雪クラブ Yuki Club',
              theme: buildYukiDarkTheme(),
              darkTheme: buildYukiDarkTheme(),
              themeMode: ThemeMode.dark,
              scrollBehavior: const YukiScrollBehavior(),
              home: AuthPage(),
              supportedLocales: L10n.all,
              //locale: const Locale("ja"),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate
              ],
            ),
    );
  }

  Widget _buildWebApp() {
    final theme = buildYukiDarkTheme();
    return ChangeNotifierProvider<WebSession>.value(
      value: _webSession,
      child: ValueListenableBuilder<Locale?>(
        valueListenable: L10n.selected,
        builder: (context, locale, _) => MaterialApp.router(
          locale: locale,
          routerConfig: _webRouterConfig,
          debugShowCheckedModeBanner: false,
          title: webPageTitle('雪クラブ Yuki Club'),
          theme: theme,
          darkTheme: theme,
          themeMode: ThemeMode.dark,
          scrollBehavior: const YukiScrollBehavior(),
          // 網頁版把鍵盤高度補進 viewInsets，讓 Scaffold 自動把輸入欄推到鍵盤上方。
          builder: (context, child) => ValueListenableBuilder<double>(
            valueListenable: webKeyboardInset,
            builder: (context, inset, _) {
              final media = MediaQuery.of(context);
              return MediaQuery(
                data: media.copyWith(
                  gestureSettings: mobileWebGestureSettings(media.gestureSettings, defaultTargetPlatform),
                  viewInsets: media.viewInsets.copyWith(bottom: inset),
                ),
                child: child!,
              );
            },
          ),
          supportedLocales: L10n.all,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
        ),
      ),
    );
  }
}
