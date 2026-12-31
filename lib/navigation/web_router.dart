import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../class/Concert.dart';
import '../screens/web_song_entry.dart';
import '../class/Song.dart';
import '../l10n/app_localizations.dart';
import '../materials/InitData.dart';
import '../materials/MyText.dart';
import '../screens/MyHomePage.dart';
import '../screens/Yuki_Sekai/yuki_world_entry.dart';
import '../screens/archive/archive_item_page.dart';
import '../screens/archive/archive_page.dart';
import '../screens/auth_system/login_or_register_page.dart';
import '../screens/concert/concert_page.dart';
import '../screens/concert/songlist_page.dart';
import '../screens/live/live_page.dart';
import '../screens/live/other_live_page.dart';
import '../screens/public_chat_room_page.dart';
import '../screens/release_page.dart';
import '../screens/web_home_layout.dart';
import '../screens/yakai/yakai_page.dart';
import '../screens/yakai/yakai_songlist_page.dart';
import 'web_paths.dart';
import 'web_session.dart';

GoRouter createWebRouter(
  WebSession session, {
  WidgetBuilder homeBuilder = _buildHome,
  bool publicConcertsEnabled = false,
  void Function(String? path, String status)? onWebSession,
}) {
  // 這些 push 的目標都有可直接開啟的網址，保留原本的站內返回堆疊。
  GoRouter.optionURLReflectsImperativeAPIs = true;
  return GoRouter(
    refreshListenable: session,
    // 網址不存在時回首頁，不顯示 go_router 的英文錯誤頁。
    onException: (_, __, router) => router.go(WebPaths.home),
    redirect: (context, state) {
      final isLogin = state.uri.path == WebPaths.login;
      final isPublic =
          publicConcertsEnabled && WebPaths.isPublic(state.uri.path);
      if (session.status == WebSessionStatus.signedOut &&
          !isLogin &&
          !isPublic) {
        return WebPaths.loginFor(state.uri);
      }
      if (session.status == WebSessionStatus.ready && isLogin) {
        return WebPaths.afterLogin(state.uri);
      }
      return null;
    },
    routes: [
      // 新增網頁分頁時，在這裡登記即可共用登入與初始化。
      ShellRoute(
        observers: [webHomeRouteObserver],
        builder: (context, state, child) => ListenableBuilder(
          listenable: session,
          child: child,
          builder: (context, protectedNavigator) {
            final path = state.uri.path;
            final publicPath = WebPaths.isPublic(path) ? path : null;
            onWebSession?.call(publicPath, session.status.name);
            if (publicConcertsEnabled &&
                publicPath != null &&
                session.status == WebSessionStatus.signedOut) {
              return protectedNavigator!;
            }
            switch (session.status) {
              case WebSessionStatus.signedOut:
                return const LoginOrRegisterPage();
              case WebSessionStatus.checking:
              case WebSessionStatus.loading:
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              case WebSessionStatus.failed:
                return Scaffold(
                  body: Center(
                    child: IconButton(
                      tooltip: MaterialLocalizations.of(context)
                          .refreshIndicatorSemanticLabel,
                      icon: const Icon(Icons.refresh),
                      onPressed: session.retry,
                    ),
                  ),
                );
              case WebSessionStatus.ready:
                return protectedNavigator!;
            }
          },
        ),
        routes: [
          GoRoute(
            path: WebPaths.login,
            builder: (context, state) => const SizedBox.shrink(),
          ),
          GoRoute(
            path: WebPaths.home,
            builder: (context, state) => _WebHomeRoute(builder: homeBuilder),
            // 受保護分頁共用站內返回的起點，包含直接開啟的連結。
            routes: [
              GoRoute(
                path: WebPaths.live,
                builder: (context, state) =>
                    LivePage(type: state.uri.queryParameters['type']),
              ),
              GoRoute(
                path: WebPaths.otherLivePattern,
                builder: (context, state) {
                  final liveId = state.pathParameters['liveId']!;
                  return ListenableBuilder(
                    listenable: session,
                    builder: (context, _) => OtherLivePage(
                      key: ValueKey(liveId),
                      liveId: liveId,
                      guestMode: session.status == WebSessionStatus.signedOut,
                    ),
                  );
                },
              ),
              GoRoute(
                path: WebPaths.archive,
                builder: (context, state) => ListenableBuilder(
                  listenable: session,
                  builder: (context, _) => ArchivePage(
                    type: state.uri.queryParameters['type'],
                    guestMode: session.status == WebSessionStatus.signedOut,
                  ),
                ),
              ),
              GoRoute(
                path: WebPaths.archiveItemPattern,
                builder: (context, state) {
                  final type = state.pathParameters['type']!;
                  final itemId = state.pathParameters['itemId']!;
                  return ListenableBuilder(
                    listenable: session,
                    builder: (context, _) => ArchiveItemPage(
                      key: ValueKey('$type/$itemId'),
                      type: type,
                      itemId: itemId,
                      guestMode: session.status == WebSessionStatus.signedOut,
                    ),
                  );
                },
              ),
              GoRoute(
                path: WebPaths.concerts,
                builder: (context, state) => ListenableBuilder(
                  listenable: session,
                  builder: (context, _) => ConcertPage(
                    guestMode: session.status == WebSessionStatus.signedOut,
                  ),
                ),
              ),
              GoRoute(
                path: WebPaths.concertPattern,
                builder: (context, state) {
                  final concertId = state.pathParameters['concertId']!;
                  if (!WebPaths.concertIdPattern.hasMatch(concertId)) {
                    return Scaffold(
                      body: Center(
                        child: Text(
                          AppLocalizations.of(context)!.concert_not_found,
                        ),
                      ),
                    );
                  }
                  return ListenableBuilder(
                    listenable: session,
                    builder: (context, _) => SonglistPage(
                      key: ValueKey(concertId),
                      concertId: concertId,
                      concert_type: 'Concert',
                      guestMode: session.status == WebSessionStatus.signedOut,
                    ),
                  );
                },
              ),
              GoRoute(
                path: WebPaths.yakais,
                builder: (context, state) => YakaiPage(),
              ),
              GoRoute(
                path: WebPaths.yakaiPattern,
                builder: (context, state) {
                  final yakaiId = state.pathParameters['yakaiId']!;
                  if (!InitData.YAKAIS.contains(yakaiId)) {
                    return Scaffold(
                      appBar: AppBar(title: const Text('夜会 Yakai')),
                      body: Center(
                        child: Text(
                          AppLocalizations.of(context)!.concert_not_found,
                        ),
                      ),
                    );
                  }
                  return YakaiSonglistPage(
                      key: ValueKey(yakaiId), yakai_year: yakaiId);
                },
              ),
              GoRoute(
                path: WebPaths.releasePattern,
                builder: (context, state) {
                  final releaseId = state.pathParameters['releaseId']!;
                  return ReleasePage(
                      key: ValueKey(releaseId), releaseId: releaseId);
                },
              ),
              GoRoute(
                path: WebPaths.songPattern,
                builder: (context, state) {
                  final songId = state.pathParameters['songId']!;
                  final selection = state.extra;
                  return WebSongEntry(
                    key: ValueKey(state.uri),
                    songId: songId,
                    song: selection is (int, Song) &&
                            selection.$1 == session.generation
                        ? selection.$2
                        : null,
                    loadConcert:
                        selection is (int, Future<Concert> Function()) &&
                                selection.$1 == session.generation
                            ? selection.$2
                            : null,
                    concertId: state.uri.queryParameters['concert'],
                    occurrence: int.tryParse(
                        state.uri.queryParameters['occurrence'] ?? ''),
                    track:
                        int.tryParse(state.uri.queryParameters['track'] ?? ''),
                  );
                },
              ),
              GoRoute(
                path: WebPaths.chat,
                builder: (context, state) => PublicChatRoomPage(),
              ),
              GoRoute(
                path: WebPaths.world,
                builder: (context, state) => const YukiWorldEntry(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

RouterConfig<RouteMatchList> webRouterConfig(GoRouter router) => RouterConfig(
      routeInformationProvider: _WebRouteInformationProvider(
        router.routeInformationProvider,
      ),
      routeInformationParser: router.routeInformationParser,
      routerDelegate: router.routerDelegate,
      backButtonDispatcher: router.backButtonDispatcher,
    );

class _WebRouteInformationProvider extends RouteInformationProvider {
  _WebRouteInformationProvider(this._provider);

  final RouteInformationProvider _provider;

  @override
  RouteInformation get value => _provider.value;

  @override
  void addListener(VoidCallback listener) => _provider.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _provider.removeListener(listener);

  @override
  void routerReportsNewRouteInformation(
    RouteInformation routeInformation, {
    RouteInformationReportingType type = RouteInformationReportingType.none,
  }) {
    // 登入往返只更新目前紀錄，避免按返回又碰到登入轉址。
    final isLoginRedirect = value.uri.path == WebPaths.login ||
        routeInformation.uri.path == WebPaths.login;
    // 返回主頁時 go_router 會留下前一頁的參數（例如 /?type=yakai），在這裡去掉。
    final isHomeWithQuery = routeInformation.uri.path == WebPaths.home &&
        routeInformation.uri.hasQuery;
    _provider.routerReportsNewRouteInformation(
      isHomeWithQuery
          ? RouteInformation(
              uri: Uri(path: WebPaths.home), state: routeInformation.state)
          : routeInformation,
      type: isLoginRedirect ? RouteInformationReportingType.neglect : type,
    );
  }
}

Widget _buildHome(BuildContext context) => MyHomePage(title: APPNAME_JP);

class _WebHomeRoute extends StatefulWidget {
  const _WebHomeRoute({required this.builder});

  final WidgetBuilder builder;

  @override
  State<_WebHomeRoute> createState() => _WebHomeRouteState();
}

class _WebHomeRouteState extends State<_WebHomeRoute> {
  bool _hasOpened = false;

  @override
  Widget build(BuildContext context) {
    // 直開分頁只建立返回位置，等真正開啟首頁才開始首頁的資料訂閱。
    _hasOpened |= ModalRoute.isCurrentOf(context) == true;
    return _hasOpened ? widget.builder(context) : const SizedBox.shrink();
  }
}
