import 'package:flutter/material.dart';

class L10n {
  static final all = [
    const Locale('en'),
    const Locale('zh', 'TW'), // 只寫 zh 的話，Flutter 內建的提示文字會變成簡體
    const Locale('ja')
  ];

  /// 使用者在設定頁選的語言；null 代表自動偵測
  static final selected = ValueNotifier<Locale?>(null);

  static void select(String? code) => selected.value =
      all.where((locale) => locale.languageCode == code).firstOrNull;
}

//how to use: AppLocalizations.of(context)!.???
//import 'package:project5_miyuki/l10n/app_localizations.dart';
