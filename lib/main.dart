import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import './MyApp.dart';
import './firebase_options.dart';
import './widgets/ClubCachedImage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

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

  if (kIsWeb) _warmUpCjkFonts();
  runApp(const MyApp());
}

/// 網頁版的中日文字型是第一次遇到該字才從網路下載，下載完成前文字會顯示成方塊。
/// 啟動時先排版一段常用假名與漢字，讓字型在登入畫面時就開始下載。
void _warmUpCjkFonts() {
  const sample =
      'あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをんがぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽゃゅょっー'
      'アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲンガギグゲゴザジズゼゾダヂヅデドバビブベボパピプペポャュョッ'
      '中島美雪歌会夜旅演唱会歌詞曲作詞作曲時代生涯愛心人日本東京小店寺竹林銀河鉄道幻景酒店縁切寺光風月花雪星空夢恋涙'
      '我你他她的是在有不了人這個們來到說要就會時也出對生能而子那得於著下自之年過發後作裡用道行所然家種事成方多經麼去法學如都同現當沒動起看定天分還進好小部其些主樣理心她本前開但因只從想實'
      '中国国际说这个们时会对发经过还进学现开实东应长将问记题';
  final painter = TextPainter(
    text: const TextSpan(text: sample),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.dispose();
}
