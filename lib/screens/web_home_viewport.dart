import 'package:flutter/foundation.dart';

void setWebHomeViewport(bool active) {}

/// 網頁版鍵盤高度（邏輯像素）；非 web 平台恆為 0。
final webKeyboardInset = ValueNotifier<double>(0);
void listenWebKeyboardInset() {}
