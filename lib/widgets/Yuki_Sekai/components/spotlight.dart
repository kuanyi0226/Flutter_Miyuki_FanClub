import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flame/extensions.dart';
import 'package:project5_miyuki/widgets/Yuki_Sekai/players/player.dart';
import 'dart:math';
import 'dart:ui' as ui;

/// 跟隨角色的追蹤燈（2006 地圖）。
/// - 每幀直接讀角色的位置與面向（轉身時不會閃動）。
/// - 光圈以平滑追蹤的方式跟上角色，像燈控手動跟光。
/// - 光柱為柔和的錐形漸層（愈往下愈亮、邊緣柔化）；地板光圈由 [SpotlightPool] 畫在角色後面。
class FollowingSpotlight extends PositionComponent {
  final Player player;
  final Vector2 source;
  final Color lightColor;
  bool enable = true;

  /// 目前光束落點（角色腳下中央），平滑追蹤
  Vector2? target;

  FollowingSpotlight({
    required this.player,
    required this.source,
    required this.lightColor,
  });

  /// 角色腳下中央（依面向修正翻轉後的座標）
  Vector2 get _playerFeet {
    final w = player.size.x;
    final centerX = player.position.x + (player.scale.x > 0 ? w / 2 : -w / 2);
    return Vector2(centerX, player.position.y + player.size.y - 2);
  }

  @override
  void update(double dt) {
    super.update(dt);
    final goal = _playerFeet;
    final t = target;
    if (t == null || (goal - t).length > 200) {
      target = goal;
    } else {
      t.add((goal - t) * min(1.0, dt * 9));
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final t = target;
    if (!enable || t == null) return;
    final src = Offset(source.x, source.y);
    final dst = Offset(t.x, t.y);
    final dir = dst - src;
    final normal = Offset(-dir.dy, dir.dx) / dir.distance;
    Path cone(double top, double bottom) => Path()
      ..moveTo(src.dx + normal.dx * top / 2, src.dy + normal.dy * top / 2)
      ..lineTo(dst.dx + normal.dx * bottom / 2, dst.dy + normal.dy * bottom / 2)
      ..lineTo(dst.dx - normal.dx * bottom / 2, dst.dy - normal.dy * bottom / 2)
      ..lineTo(src.dx - normal.dx * top / 2, src.dy - normal.dy * top / 2)
      ..close();
    Paint paint(double a, double b, double blur) => Paint()
      ..blendMode = BlendMode.plus
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur)
      ..shader = ui.Gradient.linear(src, dst, [
        lightColor.withOpacity(a),
        lightColor.withOpacity(b),
      ]);
    // 外層柔光＋內層光束，近光源處淡、靠近角色處較亮
    canvas.drawPath(cone(16, 150), paint(0.01, 0.03, 14));
    canvas.drawPath(cone(8, 86), paint(0.02, 0.06, 4));
    canvas.drawPath(
        cone(3, 36),
        paint(0.02, 0.06, 2)
          ..shader = ui.Gradient.linear(src, dst, [
            Colors.white.withOpacity(0.01),
            Colors.white.withOpacity(0.03),
          ]));
  }
}

/// 追蹤燈照在地板上的光圈：畫在角色後面，角色身上不會蓋到亮斑。
class SpotlightPool extends PositionComponent {
  final FollowingSpotlight light;
  SpotlightPool(this.light);

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final t = light.target;
    if (!light.enable || t == null) return;
    const rx = 58.0, ry = 9.0;
    canvas.save();
    canvas.translate(t.x, t.y);
    canvas.scale(1, ry / rx);
    canvas.drawCircle(
        Offset.zero,
        rx,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(Offset.zero, rx, [
            Colors.white.withOpacity(0.30),
            light.lightColor.withOpacity(0.18),
            light.lightColor.withOpacity(0),
          ], [
            0,
            0.45,
            1
          ]));
    canvas.restore();
  }
}

class FixedSpotlight extends PositionComponent {
  late Paint _shadowPaint;
  late Paint _lightPaint;
  late Vector2 _source;
  late Vector2 _target;
  bool enable = true;
  late double _ovalWidth;
  late double _ovalHeight;

  FixedSpotlight({
    required Vector2 source,
    required Vector2 target,
    required Color lightColor,
    double ovalHeight = 12.5,
    double ovalWidth = 100,
  }) {
    _shadowPaint = Paint()
      ..color = Color.fromARGB(255, 251, 251, 251).withOpacity(0.3)
      ..style = PaintingStyle.fill;
    _lightPaint = Paint()
      ..color = lightColor
      ..style = PaintingStyle.fill;
    this._source = source;
    this._target = target;
    this._ovalHeight = ovalHeight;
    this._ovalWidth = ovalWidth;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    if (enable) {
      // Draw the cone-shaped spotlight first
      final path = Path();
      path.moveTo(_source.x, _source.y);

      path.lineTo(_target.x - _ovalWidth / 2, _target.y);
      path.lineTo(_target.x + _ovalWidth / 2, _target.y);
      path.close();

      canvas.drawPath(path, _lightPaint);

      // Draw the shadow (an ellipse) at the bottom of the character on top of the light
      final shadowRect;
      shadowRect = Rect.fromCenter(
        center: Offset(_target.x, _target.y),
        width: _ovalWidth,
        height: _ovalHeight,
      );

      canvas.drawOval(shadowRect, _shadowPaint);
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
  }
}

// import 'package:flutter/material.dart';
// import 'dart:math';

// class SpotLight extends StatefulWidget {
//   @override
//   _SpotLightState createState() => _SpotLightState();
// }

// class _SpotLightState extends State<SpotLight>
//     with SingleTickerProviderStateMixin {
//   late AnimationController _controller;

//   @override
//   void initState() {
//     super.initState();
//     _controller = AnimationController(
//       duration: Duration(seconds: 10),
//       vsync: this,
//     )..repeat(reverse: true);
//   }

//   @override
//   void dispose() {
//     _controller.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Center(
//       child: AnimatedBuilder(
//         animation: _controller,
//         builder: (context, child) {
//           return Transform(
//             alignment: Alignment.topCenter,
//             transform: Matrix4.identity()
//               ..translate(0.0, 50.0)
//               ..rotateY((_controller.value * 2 * pi / 3) - pi / 3)
//               //..rotateZ((_controller.value * 2 * pi / 3) - pi / 3)
//               ..translate(0.0, -100.0),
//             child: child,
//           );
//         },
//         child: CustomPaint(
//           size: Size(400, 600),
//           painter: CornShapePainter(),
//         ),
//       ),
//     );
//   }
// }

// class CornShapePainter extends CustomPainter {
//   @override
//   void paint(Canvas canvas, Size size) {
//     Paint paint = Paint()
//       ..shader = RadialGradient(
//         center: Alignment(0.0, -0.4),
//         radius: 1.0,
//         colors: [
//           Color.fromARGB(245, 35, 127, 240).withOpacity(0.7),
//           Colors.transparent
//         ],
//         stops: [0.0, 1.0],
//       ).createShader(Rect.fromCircle(
//           center: Offset(size.width / 2, size.height * 0.1),
//           radius: size.height * 0.6));

//     Path path = Path();
//     double width = size.width;
//     double height = size.height;

//     // Define the corn shape
//     path.moveTo(width * 0.5, height * 0.0); // Top center
//     path.lineTo(width * 0.7, height * 0.8); // Bottom right

//     path.arcToPoint(Offset(width * 0.3, height * 0.8),
//         radius: Radius.circular(height * 0.6), clockwise: true); // Bottom arc
//     path.addOval(Rect.largest);
//     path.lineTo(width * 0.5, height * 0.1); // Top center again

//     // Draw the path with gradient
//     canvas.drawPath(path, paint);
//   }

//   @override
//   bool shouldRepaint(CustomPainter oldDelegate) {
//     return false;
//   }
// }
