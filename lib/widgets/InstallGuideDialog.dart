import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';

import '../materials/colors.dart';
import '../materials/web_theme.dart';
import '../screens/web_home_viewport.dart'
    if (dart.library.js_interop) '../screens/web_home_viewport_web.dart';

/// 選單「Download App」：能直接安裝就跳出系統安裝視窗，否則顯示圖文教學。
void installWebApp(BuildContext context) {
  final device = requestWebInstall();
  if (device == 'prompted') return;
  showDialog(context: context, builder: (_) => _InstallGuide(device));
}

class _InstallStep {
  const _InstallStep(this.zh, this.ja, this.en, [this.image]);
  final String zh, ja, en;
  final String? image; // Storage resources/images/install/{zh,ja,en}/ 的實際操作截圖
}

const _safariSteps = [
  _InstallStep(
      '按右下角的「⋯」', '右下の「⋯」をタップ', 'Tap “⋯” at the bottom right', 'safari1.jpg'),
  _InstallStep('按「分享」', '「共有」をタップ', 'Tap “Share”', 'safari2.jpg'),
  _InstallStep('按右下角的「更多」', '右下の「その他」をタップ', 'Tap “More” at the bottom right',
      'safari3.jpg'),
  _InstallStep(
      '按「加入主畫面」', '「ホーム画面に追加」をタップ', 'Tap “Add to Home Screen”', 'safari4.jpg'),
  _InstallStep(
      '按右上角的「加入」', '右上の「追加」をタップ', 'Tap “Add” at the top right', 'safari5.jpg'),
  _InstallStep('完成！以後按主畫面的「Yuki Club」圖示打開', '完了！ホーム画面の「Yuki Club」から開けます',
      'Done! Open “Yuki Club” from your Home Screen', 'safari6.jpg'),
];

const _chromeSteps = [
  _InstallStep('按網址列右邊的「分享」圖示', 'アドレスバー右の「共有」アイコンをタップ',
      'Tap the Share icon next to the address bar'),
  _InstallStep('往下找，按「加入主畫面」', '下にスクロールして「ホーム画面に追加」をタップ',
      'Scroll down, tap “Add to Home Screen”'),
  _InstallStep('按右上角的「加入」', '右上の「追加」をタップ', 'Tap “Add” at the top right'),
  _InstallStep('完成！以後按主畫面的圖示打開', '完了！ホーム画面のアイコンから開けます',
      'Done! Open it from your Home Screen'),
];

const _androidSteps = [
  _InstallStep('用 Chrome 開啟本網站，按右上角「⋮」', 'Chrome でこのサイトを開き、右上の「⋮」をタップ',
      'Open this site in Chrome and tap “⋮” at the top right'),
  _InstallStep('按「安裝應用程式」或「加到主畫面」', '「アプリをインストール」または「ホーム画面に追加」をタップ',
      'Tap “Install app” or “Add to Home screen”'),
];

const _desktopSteps = [
  _InstallStep('Chrome／Edge：按網址列右邊的安裝圖示', 'Chrome／Edge：アドレスバー右のインストールアイコンをクリック',
      'Chrome / Edge: click the install icon in the address bar'),
  _InstallStep('Mac 的 Safari：選單「檔案」→「加入 Dock」',
      'Mac の Safari：「ファイル」→「Dock に追加」', 'Safari on Mac: File → Add to Dock'),
];

/// 開啟教學時才向 Storage 取圖；同一次使用期間只查一次網址，圖片本身由瀏覽器快取（上傳時設定一年）。
final _imageUrls = <String, Future<String>>{};

Widget _screenshot(String path) => FutureBuilder<String>(
      future: _imageUrls.putIfAbsent(
          path,
          () => FirebaseStorage.instance
              .ref('resources/images/install/$path')
              .getDownloadURL()),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          _imageUrls.remove(path); // 下次開啟時重試
          return const Icon(Icons.broken_image, size: 48);
        }
        if (!snapshot.hasData) {
          return const SizedBox(
              height: 160, child: Center(child: CircularProgressIndicator()));
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          // 用 <img> 元素顯示，不需要另外設定 Storage 的 CORS。
          child: Image.network(snapshot.data!,
              webHtmlElementStrategy: WebHtmlElementStrategy.prefer),
        );
      },
    );

class _InstallGuide extends StatelessWidget {
  const _InstallGuide(this.device);
  final String device;

  @override
  Widget build(BuildContext context) {
    final language = AppLocalizations.of(context)!.language;
    String say(String zh, String ja, String en) => language == '日本語'
        ? ja
        : language == 'English'
            ? en
            : zh;
    final code = say('zh', 'ja', 'en');

    Widget steps(List<_InstallStep> list) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (var i = 0; i < list.length; i++) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: theme_pink,
                    child: Text('${i + 1}',
                        style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.black)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(say(list[i].zh, list[i].ja, list[i].en),
                        style: const TextStyle(fontSize: 20, height: 1.4)),
                  ),
                ],
              ),
              if (list[i].image != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  // 最後一步是主畫面圖示，不需要放大到全寬
                  child: list[i].image == 'safari6.jpg'
                      ? Center(
                          child: SizedBox(
                              width: 140,
                              child: _screenshot('$code/${list[i].image}')))
                      : _screenshot('$code/${list[i].image}'),
                ),
              const SizedBox(height: 28),
            ],
            Text(
              say(
                  '如果是在 LINE、Instagram 等 App 裡打開，請先改用 Safari 或 Chrome 開啟。',
                  'LINE や Instagram などのアプリ内で開いた場合は、Safari か Chrome で開き直してください。',
                  'If you opened this inside LINE, Instagram, etc., reopen it in Safari or Chrome.'),
              style: const TextStyle(fontSize: 16),
            ),
          ],
        );

    final title = Text(
      say('安裝到手機', 'アプリを追加する', 'Install the App'),
      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
    );
    final close = IconButton(
      iconSize: 32,
      tooltip: MaterialLocalizations.of(context).closeButtonLabel,
      icon: const Icon(Icons.close),
      onPressed: () => Navigator.of(context).pop(),
    );

    Widget body;
    if (device == 'installed') {
      body = Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
            say('已經安裝好了，您正在使用 App。', 'すでに追加されています。',
                'Already installed. You are using the app now.'),
            style: const TextStyle(fontSize: 20)),
      );
    } else if (device.startsWith('ios')) {
      body = Expanded(
        child: DefaultTabController(
          length: 2,
          initialIndex: device == 'ios-chrome' ? 1 : 0,
          child: Column(children: [
            const TabBar(
              labelStyle: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  fontFamilyFallback: yukiWebFonts),
              tabs: [Tab(text: 'Safari'), Tab(text: 'Chrome')],
            ),
            Expanded(
              child: TabBarView(
                  children: [steps(_safariSteps), steps(_chromeSteps)]),
            ),
          ]),
        ),
      );
    } else {
      body = Expanded(
          child: steps(device == 'android' ? _androidSteps : _desktopSteps));
    }

    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(children: [Expanded(child: title), close]),
            ),
            body,
          ],
        ),
      ),
    );
  }
}
