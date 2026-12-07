import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../class/Concert.dart';
import '../class/MyDecoder.dart';
import '../class/Song.dart';
import '../l10n/app_localizations.dart';
import '../materials/MyText.dart';
import '../screens/MyHomePage.dart';
import '../screens/Yuki_Sekai/yuki_world_entry.dart';
import '../screens/auth_system/login_or_register_page.dart';
import '../screens/concert/concert_page.dart';
import '../screens/concert/songlist_page.dart';
import '../screens/public_chat_room_page.dart';
import '../screens/release_page.dart';
import '../screens/song_page.dart';
import '../screens/web_home_layout.dart';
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
    redirect: (context, state) {
      final isLogin = state.uri.path == WebPaths.login;
      final isPublicConcert =
          publicConcertsEnabled && WebPaths.isConcert(state.uri.path);
      if (session.status == WebSessionStatus.signedOut &&
          !isLogin &&
          !isPublicConcert) {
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
            final concertPath = WebPaths.isConcert(path) ? path : null;
            onWebSession?.call(concertPath, session.status.name);
            if (publicConcertsEnabled &&
                concertPath != null &&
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
                  if (selection is (int, SongPage) &&
                      selection.$1 == session.generation) {
                    return selection.$2;
                  }
                  return _SongRoute(
                    key: ValueKey(state.uri),
                    songId: songId,
                    concertId: state.uri.queryParameters['concert'],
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
    _provider.routerReportsNewRouteInformation(
      routeInformation,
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

class _SongRoute extends StatefulWidget {
  const _SongRoute({
    super.key,
    required this.songId,
    this.concertId,
    this.track,
  });

  final String songId;
  final String? concertId;
  final int? track;

  @override
  State<_SongRoute> createState() => _SongRouteState();
}

class _SongRouteState extends State<_SongRoute> {
  late Future<SongPage?> _page = _loadPage();

  Future<SongPage?> _loadPage() async {
    final song = await Song.readSong(widget.songId);
    if (song.name == 'error') return null;
    final concertId = widget.concertId;
    final track = widget.track;
    if (concertId == null ||
        !WebPaths.concertIdPattern.hasMatch(concertId) ||
        track == null ||
        track < 1) {
      return SongPage(song: song);
    }

    final concert = await Concert.readConcert(concertId);
    final songs = concert.songs;
    if (songs == null || track > songs.length) return SongPage(song: song);
    final entry = songs[track - 1];
    if (entry is! String || MyDecoder.songNameToPure(entry) != widget.songId) {
      return SongPage(song: song);
    }
    return SongPage(song: song, concert: concert, song_index: track);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<SongPage?>(
      future: _page,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final page = snapshot.data;
        if (page != null) return page;
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: snapshot.hasError
                ? IconButton(
                    tooltip: MaterialLocalizations.of(context)
                        .refreshIndicatorSemanticLabel,
                    icon: const Icon(Icons.refresh),
                    onPressed: () {
                      setState(() => _page = _loadPage());
                    },
                  )
                : Text(AppLocalizations.of(context)!.concert_song_not_found),
          ),
        );
      },
    );
  }
}
