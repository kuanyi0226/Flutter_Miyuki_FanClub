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
