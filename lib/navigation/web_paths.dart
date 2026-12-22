class WebPaths {
  static const home = '/';
  static const login = '/login';
  static const concerts = '/concerts';
  static const concertPattern = '/concerts/:concertId';
  static const yakais = '/yakais';
  static const yakaiPattern = '/yakais/:yakaiId';
  static const releasePattern = '/releases/:releaseId';
  static const songPattern = '/songs/:songId';
  static const chat = '/chat';
  static const world = '/yuki-world';
  static final concertIdPattern = RegExp(r'^\d{4}_\d+$');

  static bool isConcert(String path) =>
      path == concerts ||
      (path.startsWith('$concerts/') &&
          concertIdPattern.hasMatch(path.substring(concerts.length + 1)));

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
