import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:http/http.dart' as http;

/// Shares decoded thumbnails by URL and size through Flutter's bounded cache.
/// NetworkImage's Web decoder does not reliably honor cacheWidth.
class BoundedNetworkImage extends ImageProvider<BoundedNetworkImage> {
  const BoundedNetworkImage(this.url, this.maxDimension);

  final String url;
  final int maxDimension;

  @override
  Future<BoundedNetworkImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    BoundedNetworkImage key,
    ImageDecoderCallback decode,
  ) =>
      MultiFrameImageStreamCompleter(codec: _load(), scale: 1, debugLabel: url);

  Future<ui.Codec> _load() async {
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200) {
        throw NetworkImageLoadException(
          statusCode: response.statusCode,
          uri: Uri.parse(url),
        );
      }
      final buffer = await ui.ImmutableBuffer.fromUint8List(response.bodyBytes);
      // This API owns/disposes the buffer. No second encoded-byte cache.
      return await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (width, height) {
          final largest = width > height ? width : height;
          final ratio = largest > maxDimension ? maxDimension / largest : 1.0;
          return ui.TargetImageSize(
            width: (width * ratio).round().clamp(1, maxDimension),
            height: (height * ratio).round().clamp(1, maxDimension),
          );
        },
      );
    } catch (_) {
      PaintingBinding.instance.imageCache.evict(this);
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is BoundedNetworkImage &&
      other.url == url &&
      other.maxDimension == maxDimension;

  @override
  int get hashCode => Object.hash(url, maxDimension);
}
