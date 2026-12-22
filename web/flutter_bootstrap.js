{{flutter_js}}
{{flutter_build_config}}

// 中日文字型和程式同時開始下載；選哪一種字形要和 lib/main.dart 的 _loadWebFonts 一致。
const glyphs = navigator.language.startsWith('zh') ? 'tc' : 'jp';
for (const name of [glyphs, `${glyphs}_extra`]) {
  document.head.append(Object.assign(document.createElement('link'), {
    rel: 'preload', as: 'fetch', crossOrigin: 'anonymous', href: `assets/assets/fonts/${name}.otf`,
  }));
}

const config = {
  hostElement: document.getElementById('flutter-app'),
  canvasKitMaximumSurfaces: 2,
  // 電腦版 Chrome／Edge 用 WebAssembly 版（繪圖不占用主執行緒，捲動更順）；手機維持 JavaScript 版。
  wasmAllowList: { blink: !/Android/.test(navigator.userAgent) },
};
_flutter.loader.load({
  config,
  onEntrypointLoaded: async (engineInitializer) => {
    const runner = await engineInitializer.initializeEngine(config);
    await runner.runApp();
    document.getElementById('splash')?.remove();
  },
});
