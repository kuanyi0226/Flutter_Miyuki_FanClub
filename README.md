# project5_miyuki

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Web 建置與發佈

使用 Flutter 3.44.0 與 Python 3 執行 `python3 tool/build_web.py`。建置會產生未登入訪客與
搜尋引擎看的公開頁（首頁、演唱會、夜会、歌曲、作品、資料室，網址都與 App 共用，不可新增 App 沒有的路徑）、sitemap 與 robots.txt；已登入的會員在
同一個網址會直接進 Flutter App（`build/web/app.html`）。版面在 `tool/public_page.html` 與
`web/public-page.css`，首頁文案在 `tool/build_web.py` 的 `HOME_HERO`、`HOME_ABOUT`。

- 演唱會：`assets/concerts/*.json`，檔名 `YYYY_index.json` 決定網址，`title` 決定標題。
- 夜会：`lib/class/MyDecoder.dart` 的名稱與歌單，日程與公演資訊在 `assets/yakais/*.json`（與 App 相同）。
- 作品與歌曲：`assets/releases.json`，只公開有官方來源的條目；只有粉絲網站來源的不公開。
- 資料室：`assets/archive/`，公開頁不放圖片（登入後才顯示）。
- `miyuki_kb/` 是 Yuki 專用的知識庫，不可放進公開頁。

建置後可用 `firebase emulators:start --only hosting` 在本機驗收。確認後發佈請使用
`firebase deploy --only hosting`（更新 `firebase.json` 內的兩個 Hosting 站點）。
