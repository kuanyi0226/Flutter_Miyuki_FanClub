import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

void setWebPublicConcert(String? path, String status) {}

String webPageTitle(String fallback) => fallback;

void setWebHomeViewport(bool active) {}

/// 安裝 PWA（只有網頁版有作用，見 web/index.html 的 yukiInstall）。
String requestWebInstall() => '';

/// 網頁版鍵盤高度（邏輯像素）；非 web 平台恆為 0。
final webKeyboardInset = ValueNotifier<double>(0);
void listenWebKeyboardInset() {}

/// 搜尋引擎爬蟲（只有網頁版有作用）。
bool get isWebCrawler => false;

/// 上傳檔案到 Storage（網頁版寫法不同）。
UploadTask uploadBytes(Reference ref, Uint8List bytes,
        [SettableMetadata? metadata]) =>
    ref.putData(bytes, metadata);
