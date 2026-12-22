import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import './MyApp.dart';
import './firebase_options.dart';
import './materials/web_theme.dart';
import './widgets/ClubCachedImage.dart';

Future<void> main() async {
  if (kIsWeb) YukiWebBinding();
  WidgetsFlutterBinding.ensureInitialized();
  final webFonts = kIsWeb ? _loadWebFonts() : null;

  if (kIsWeb) {
    usePathUrlStrategy();
    final imageCache = PaintingBinding.instance.imageCache;
    // 手機瀏覽器記憶體少，維持小快取；電腦版放得下整頁海報，來回捲動才不必重新下載解碼
    final mobile = defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android;
    imageCache.maximumSize = mobile ? 48 : 200;
    imageCache.maximumSizeBytes = (mobile ? 8 : 64) * 1024 * 1024;
  }

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (!kIsWeb) {
    MobileAds.instance.initialize();
    await ClubCachedImage.initializeCache();
  }

  // 啟動就建立 Analytics，沒點進歌曲頁的訪客才算得到。
  // 不等待結果，被廣告阻擋器擋掉也不影響啟動。
  FirebaseAnalytics.instance.logAppOpen().catchError((_) {});

  await webFonts;
  runApp(const MyApp());
}

/// 開站時載入整套中日文字型（Noto Sans 的常用字，不含的罕見字與表情符號仍由 Flutter 自動下載）。
/// 中文瀏覽器用台灣字形，其他用日本字形；extra 補另一種字形才有的字和 VIP 名字前的 ❆。
/// flutter_bootstrap.js 會提早開始下載同樣的檔案。
Future<void> _loadWebFonts() async {
  final glyphs =
      PlatformDispatcher.instance.locale.languageCode == 'zh' ? 'tc' : 'jp';
  try {
    await Future.wait([
      for (final (family, file) in [
        (yukiWebFonts[1], glyphs),
        (yukiWebFonts[2], '${glyphs}_extra'),
      ])
        (FontLoader(family)
              ..addFont(rootBundle.load('assets/fonts/$file.otf')))
            .load(),
    ]).timeout(const Duration(seconds: 10));
  } catch (_) {
    // 網路太慢或失敗時照常開站，先用 Flutter 自動下載的備用字型
  }
}
