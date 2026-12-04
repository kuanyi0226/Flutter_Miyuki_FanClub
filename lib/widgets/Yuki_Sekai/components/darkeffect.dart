import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'dart:ui' as ui;

class DarkEffect extends PositionComponent {
  late Paint _darkPaint;
  bool enable = true;

  /// 指定 [multiply] 時改用色彩相乘壓暗（保留對比、不會發灰，並帶色調）
  final Color? multiply;

  /// 搭配 [multiply]：這個高度以上不壓暗（例如頂部星空），往下 50px 內漸變到完整色調
  final double? skyBottom;

  /// 頂部星空的壓暗顏色（中性色，不帶暖色調）
  final Color sky;

  /// 燈光分佈：畫在暗層裡（加亮），被光照到的地方暗層變淡、露出原本的材質。
  final void Function(Canvas canvas)? lightMap;

  DarkEffect(
      {double opacity = 0.35,
      this.multiply,
      this.skyBottom,
      this.sky = Colors.white,
      this.lightMap}) {
    _darkPaint = Paint()
      ..color = Color.fromARGB(255, 25, 26, 31)
          .withOpacity(opacity) // Adjust opacity as needed
      ..style = PaintingStyle.fill;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    if (enable) {
      // Draw a semi-transparent black rectangle over the entire screen
      final rect = Rect.fromLTWH(0, 0, 1000, 1000);
      final m = multiply;
      final lights = lightMap;
      if (m != null && lights != null) {
        // 暗層＝環境光＋各處燈光，再與場景相乘：照到光的地方保留原本的牆面與木紋
        canvas.saveLayer(rect, Paint()..blendMode = BlendMode.multiply);
        canvas.drawRect(rect, _ambientPaint(m));
        lights(canvas);
        canvas.restore();
        return;
      }
      canvas.drawRect(
          rect,
          m == null
              ? _darkPaint
              : skyBottom == null
                  ? (Paint()
                    ..blendMode = BlendMode.multiply
                    ..color = m)
                  : (Paint()
                    ..blendMode = BlendMode.multiply
                    ..shader = ui.Gradient.linear(
                        Offset.zero,
                        Offset(0, skyBottom! + 50),
                        [sky, sky, m],
                        [0, skyBottom! / (skyBottom! + 50), 1])));
    }
  }

  Paint _ambientPaint(Color m) {
    final sb = skyBottom;
    if (sb == null) return Paint()..color = m;
    return Paint()
      ..shader = ui.Gradient.linear(Offset.zero, Offset(0, sb + 50),
          [sky, sky, m], [0, sb / (sb + 50), 1]);
  }

  @override
  void update(double dt) {
    super.update(dt);
  }
}
