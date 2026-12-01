{{flutter_js}}
{{flutter_build_config}}

const config = {
  hostElement: document.getElementById('flutter-app'),
  canvasKitMaximumSurfaces: 2,
};
_flutter.loader.load({
  config,
  onEntrypointLoaded: async (engineInitializer) => {
    const runner = await engineInitializer.initializeEngine(config);
    await runner.runApp();
    document.getElementById('splash')?.remove();
  },
});
