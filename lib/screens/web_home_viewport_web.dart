import 'dart:js' as js;
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';

void setWebPublicConcert(String? path, String status) {
  if (js.context.hasProperty('setYukiPublicConcert')) {
    js.context.callMethod('setYukiPublicConcert', [path, status]);
  }
}

// 沿用首次 HTTP 回應的頁名，Flutter 啟動時不覆蓋公開演唱會的標題。
String webPageTitle(String fallback) {
  final document = globalContext['document'] as JSObject?;
  return (document?['title'] as JSString?)?.toDart ?? fallback;
}

/// 搜尋引擎爬蟲才需要把畫面文字輸出成 DOM（語意層）。一般訪客不可開啟：引擎會把每次觸控
/// 扣住 200ms 才交給 Flutter（ClickDebouncer），且一旦開啟整個分頁都關不掉，滑動和按鈕全站都會卡。
bool get isWebCrawler {
  final navigator = globalContext['navigator'] as JSObject?;
  final userAgent = (navigator?['userAgent'] as JSString?)?.toDart ?? '';
  return RegExp(
    r'Googlebot|Google-InspectionTool|GoogleOther|bingbot|Applebot|DuckDuckBot|YandexBot|Baiduspider|Slurp',
    caseSensitive: false,
  ).hasMatch(userAgent);
}

void setWebHomeViewport(bool active) {
  if (js.context.hasProperty('setYukiHomeLayout')) {
    js.context.callMethod('setYukiHomeLayout', [active]);
  }
}

/// 安裝 PWA：回傳 'prompted'（已跳出系統安裝視窗）、'installed'，
/// 或需要顯示教學的裝置類型 'ios-safari'、'ios-chrome'、'android'、'desktop'。
String requestWebInstall() => js.context.hasProperty('yukiInstall')
    ? js.context.callMethod('yukiInstall') as String
    : 'desktop';

/// 網頁版鍵盤高度（邏輯像素）。Flutter 嵌在 #flutter-app 時引擎把鍵盤高度算成 0，
/// 且輸入中會忽略外框縮放，所以改由 index.html 量 visualViewport 後通知這裡。
final webKeyboardInset = ValueNotifier<double>(0);
void listenWebKeyboardInset() {
  globalContext['yukiKeyboardInset'] =
      ((JSNumber inset) => webKeyboardInset.value = inset.toDartDouble).toJS;
}
