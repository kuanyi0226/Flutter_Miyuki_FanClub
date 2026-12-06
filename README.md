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

使用 Flutter 3.44.0 與 Python 3 執行 `python3 tool/build_web.py`。建置會從
`assets/concerts/*.json` 自動更新 `build/web` 裡的公開列表、詳情、sitemap 與 robots.txt。
JSON 檔名 `YYYY_index.json` 決定網址，`title` 決定標題，`intro` 留空時不顯示介紹段落。

建置後可用 `firebase emulators:start --only hosting` 在本機驗收。確認後發佈請使用
`firebase deploy --only hosting`（更新 `firebase.json` 內的兩個 Hosting 站點）。
