class WebPaths {
  static const home = '/';
  static const login = '/login';
  static const live = '/live';
  static const otherLivePattern = '/live/:liveId';
  static const archive = '/archive';
  static const archiveItemPattern = '/archive/:type/:itemId';
  static const concerts = '/concerts';
  static const concertPattern = '/concerts/:concertId';
  static const yakais = '/yakais';
  static const yakaiPattern = '/yakais/:yakaiId';
  static const releasePattern = '/releases/:releaseId';
  static const songPattern = '/songs/:songId';
  static const chat = '/chat';
  static const world = '/yuki-world';
  static final concertIdPattern = RegExp(r'^\d{4}_\d+$');

  /// 「其他」現場的代號，例如 o2002_0（演唱會是 2007_0、夜会是 y1989）
  static final otherLiveIdPattern = RegExp(r'^o\d{4}_\d+$');

  static bool isConcert(String path) =>
      path == concerts ||
      (path.startsWith('$concerts/') &&
          concertIdPattern.hasMatch(path.substring(concerts.length + 1)));

  static bool isOtherLive(String path) =>
      path.startsWith('$live/') &&
      otherLiveIdPattern.hasMatch(path.substring(live.length + 1));

  /// 不登入也能看的頁面：演唱會、「其他」現場與資料室（訪客看不到圖片）
  static bool isPublic(String path) =>
      isConcert(path) ||
      isOtherLive(path) ||
      path == archive ||
      path.startsWith('$archive/');

  /// 「現場」列表；type 是篩選標籤（concert、yakai、other），不帶則為全部
  static String lives([String? type]) =>
      type == null ? live : '$live?type=$type';

  static String otherLive(String liveId) =>
      '$live/${Uri.encodeComponent(liveId)}';

  /// 「資料室」；type 是分類標籤（releases、radio、tv…），不帶則為第一個
  static String archives([String? type]) =>
      type == null ? archive : '$archive?type=$type';

  static String archiveItem(String type, String itemId) =>
      '$archive/$type/${Uri.encodeComponent(itemId)}';

  static String concert(String concertId) =>
      '$concerts/${Uri.encodeComponent(concertId)}';

  static String yakai(String yakaiId) =>
      '$yakais/${Uri.encodeComponent(yakaiId)}';

  static String release(String releaseId) =>
      '/releases/${Uri.encodeComponent(releaseId)}';

  static String song(String songId,
          {String? concertId, int? track, int? occurrence}) =>
      Uri(
        pathSegments: ['', 'songs', songId],
        queryParameters:
            concertId == null || (track == null && occurrence == null)
                ? null
                : {
                    'concert': concertId,
                    if (track != null) 'track': track.toString(),
                    if (occurrence != null) 'occurrence': occurrence.toString()
                  },
      ).toString();

  static String loginFor(Uri destination) => destination.path == home
      ? login
      : Uri(path: login, queryParameters: {
          'next': destination.toString(),
        }).toString();

  static String afterLogin(Uri loginUri) {
    final next = Uri.tryParse(loginUri.queryParameters['next'] ?? '');
    if (next == null ||
        next.hasScheme ||
        next.hasAuthority ||
        !next.path.startsWith('/') ||
        next.path.startsWith('//') ||
        next.path == login) {
      return home;
    }
    return next.toString();
  }
}
