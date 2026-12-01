import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project5_miyuki/widgets/BoundedNetworkImage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('large portrait decodes to bounded size and shares cache by URL/size', () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xff123456), ui.BlendMode.src);
    final picture = recorder.endRecording();
    final original = await picture.toImage(1000, 2000);
    final bytes = (await original.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    original.dispose();
    picture.dispose();
    var requests = 0;
    final client = MockClient((_) async {
      requests++;
      return http.Response.bytes(bytes, 200);
    });
    Future<ImageInfo> resolve() async {
      final ready = Completer<ImageInfo>();
      final stream = const BoundedNetworkImage('https://example.com/poster.png', 192)
          .resolve(ImageConfiguration.empty);
      late ImageStreamListener listener;
      listener = ImageStreamListener((image, _) {
        ready.complete(image);
        stream.removeListener(listener);
      }, onError: (Object error, StackTrace? stack) {
        ready.completeError(error, stack);
        stream.removeListener(listener);
      });
      stream.addListener(listener);
      return ready.future;
    }
    await http.runWithClient(() async {
      final first = await resolve();
      expect(first.image.width, 96);
      expect(first.image.height, 192);
      final second = await resolve();
      expect(second.image.height, 192);
      expect(requests, 1);
      first.dispose();
      second.dispose();
    }, () => client);
    PaintingBinding.instance.imageCache.clear();
    client.close();
  });
}
