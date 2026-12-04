import 'dart:math';
import 'dart:async';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame_tiled/flame_tiled.dart';
import 'package:flutter/foundation.dart';
import 'package:project5_miyuki/materials/InitData.dart';
import 'package:project5_miyuki/widgets/Yuki_Sekai/components/darkeffect.dart';
import 'package:project5_miyuki/widgets/Yuki_Sekai/players/player.dart';
import 'package:project5_miyuki/widgets/Yuki_Sekai/components/collision_block.dart';
import 'package:project5_miyuki/widgets/Yuki_Sekai/players/other_player.dart';

import '../../components/spotlight.dart';

class Level_y2006 extends World {
  late TiledComponent level;
  final String levelName;
  final Player player;
  late final FollowingSpotlight spotlight1;
  late final FollowingSpotlight spotlight2;
  late final DarkEffect darkEffect;
  final WarmPracticals warmLights = WarmPracticals();
  final TwinklingStars stars = TwinklingStars();
  final TrainLights trainLights = TrainLights();
  List<CollisionBlock> collisionBlocks = [];
  List<String> otherplayers = []; //uid
  late SpriteComponent _background;

  Level_y2006({required this.levelName, required this.player});

  @override
  FutureOr<void> onLoad() async {
    otherplayers.clear();
    final image =
        await Flame.images.load('yuki_sekai/$levelName/background.png');
    _background = SpriteComponent.fromImage(
      image,
    );

    level = await TiledComponent.load(
      '$levelName.tmx',
      Vector2.all(16),
      // The legacy HTML renderer cannot draw a sprite atlas.
      useAtlas: !kIsWeb || const bool.fromEnvironment('FLUTTER_WEB_USE_SKIA'),
    );

    add(level);
    add(_background);
    final spawnPointsLayer = level.tileMap.getLayer<ObjectGroup>('SpawnPoints');

    if (spawnPointsLayer != null) {
      for (final spawnPoint in spawnPointsLayer.objects) {
        switch (spawnPoint.class_) {
          case 'Player':
            player.position = Vector2(spawnPoint.x, spawnPoint.y);
            // 地板光圈（7）在角色後面
            player.priority = 8;
            add(player);
            break;
          default:
        }
      }
    }

    final collisionsLayer = level.tileMap.getLayer<ObjectGroup>('Collisions');
    if (collisionsLayer != null) {
      for (final collision in collisionsLayer.objects) {
        switch (collision.class_) {
          case 'Platform':
            final platform = CollisionBlock(
                position: Vector2(collision.x, collision.y),
                size: Vector2(collision.width, collision.height),
                isPlatform: true);
            collisionBlocks.add(platform);
            add(platform);
            break;
          default:
            final block = CollisionBlock(
                position: Vector2(collision.x, collision.y),
                size: Vector2(collision.width, collision.height),
                isPlatform: false);
            collisionBlocks.add(block);
            add(block);
            break;
        }
      }
    }
    player.collisionBlocks = collisionBlocks;

    //dark effect
    // 依演出畫面的色調：整體壓成暗褐色（背牆近黑），再由暖光打亮
    // 頂部星空維持原本的冷色，不套暖色調
    darkEffect = DarkEffect(
        multiply: const Color(0xFF3E2712),
        skyBottom: 285,
        sky: const Color(0xFF9C9CA8),
        lightMap: WarmPracticals.paintLightMap);
    add(darkEffect);
    darkEffect.priority = 6;

    //spotlights：光柱在角色前面，地板光圈在角色後面
    const lightColor = Color.fromARGB(255, 255, 228, 190); // 暖白色
    spotlight1 = FollowingSpotlight(
        player: player, source: Vector2(75, -50), lightColor: lightColor)
      ..priority = 100;
    spotlight2 = FollowingSpotlight(
        player: player, source: Vector2(625, -50), lightColor: lightColor)
      ..priority = 100;
    addAll([
      stars..priority = 7,
      trainLights..priority = 7,
      warmLights..priority = 7,
      spotlight1,
      spotlight2,
      SpotlightPool(spotlight1)..priority = 7,
      SpotlightPool(spotlight2)..priority = 7,
    ]);

    return super.onLoad();
  }

  @override
  void update(double dt) {
    if (InitData.playersInfo.isNotEmpty) {
      InitData.playersInfo.forEach((element) {
        if (!otherplayers.contains(element.uid)) {
          OtherPlayer new_player = OtherPlayer(
              uid: element.uid,
              position: Vector2(element.x, element.y),
              costume: element.costume,
              name: element.name);
          // 角色在暗層之上、地板光圈之上；開燈時帶一點暖色調
          new_player.priority = 8;
          otherplayers.add(new_player.uid);

          this.add(new_player);
          print('Added new player to Level: ${element.uid}');
        }
      });
    }
    //delete non-exist otherPlayer
    if (otherplayers.isNotEmpty) {
      for (int i = 0; i < otherplayers.length; i++) {
        bool stillInWorld = false;
        InitData.playersInfo.forEach((element) {
          if (element.uid == otherplayers[i]) stillInWorld = true;
        });
        if (!stillInWorld) {
          otherplayers.removeAt(i);
          print('otherPlayers.length = ${otherplayers.length}');
        }
      }
    }
    //turn on/off the effect
    if (InitData.turnOnEffect)
      turnOnEffect();
    else
      turnOffEffect();
    super.update(dt);
  }

  static const _characterTint =
      ColorFilter.mode(Color(0xFFE6C8A5), BlendMode.modulate);

  void _tintCharacters(ColorFilter? filter) {
    player.paint.colorFilter = filter;
    for (final p in children.whereType<OtherPlayer>()) {
      p.paint.colorFilter = filter;
    }
  }

  void turnOnEffect() {
    spotlight1.enable = true;
    spotlight2.enable = true;
    darkEffect.enable = true;
    warmLights.enable = true;
    stars.enable = true;
    trainLights.enable = true;
    _tintCharacters(_characterTint);
  }

  void turnOffEffect() {
    spotlight1.enable = false;
    spotlight2.enable = false;
    darkEffect.enable = false;
    warmLights.enable = false;
    stars.enable = false;
    trainLights.enable = false;
    _tintCharacters(null);
  }
}

/// 2006 舞台的暖色燈光（開燈模式才顯示），參考演出畫面：背景整體暗、中央保持暗，
/// 門板與兩側黃色牆面被暖光照亮。
/// 燈光畫在暗層的「燈光分佈」裡（[paintLightMap]）：照到光的地方暗層變淡，
/// 露出原本的牆面、木紋與樓梯線條，光的邊緣自然衰減。座標由 y2006 背景圖量測。
class WarmPracticals extends PositionComponent {
  bool enable = true;

  // 六扇門的範圍
  static const _doors = [
    Rect.fromLTRB(124, 488, 162, 560),
    Rect.fromLTRB(191, 488, 229, 560),
    Rect.fromLTRB(338, 536, 376, 607),
    Rect.fromLTRB(472, 536, 510, 607),
    Rect.fromLTRB(141, 633, 179, 704),
    Rect.fromLTRB(403, 665, 441, 736),
  ];

  // 兩側黃色牆面的外形（頂邊斜切、底部斜切），對齊背景圖
  static final _walls = [
    Path()
      ..addPolygon(const [
        Offset(0, 340),
        Offset(64, 285),
        Offset(64, 740),
        Offset(15, 785),
        Offset(0, 785),
      ], true),
    Path()
      ..addPolygon(const [
        Offset(640, 340),
        Offset(576, 285),
        Offset(576, 740),
        Offset(625, 785),
        Offset(640, 785),
      ], true),
  ];

  /// 燈光分佈（以相乘方式照亮場景；顏色代表該處的光量與光色）
  static void paintLightMap(Canvas canvas) {
    final add = Paint()..blendMode = BlendMode.plus;

    // 黃色牆面：外側最亮、往舞台內側稍暗；頂端在陰影裡、往下漸亮，底部略暗
    for (int i = 0; i < _walls.length; i++) {
      final wall = _walls[i];
      final outer = i == 0 ? 0.0 : 640.0;
      final inner = i == 0 ? 64.0 : 576.0;
      // 牆邊少量溢光，讓亮部與周圍自然銜接
      canvas.drawPath(
          wall,
          Paint()
            ..blendMode = BlendMode.plus
            ..color = const Color(0xFF3A2410)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
      canvas.save();
      canvas.clipPath(wall);
      canvas.saveLayer(const Rect.fromLTWH(0, 280, 640, 510), add);
      canvas.drawRect(
          const Rect.fromLTWH(0, 280, 640, 510),
          Paint()
            ..shader = Gradient.linear(Offset(outer, 0), Offset(inner, 0), [
              const Color(0xFFFFC874),
              const Color(0xFFD8985A),
            ]));
      canvas.drawRect(
          const Rect.fromLTWH(0, 280, 640, 510),
          Paint()
            ..blendMode = BlendMode.dstIn
            ..shader =
                Gradient.linear(const Offset(0, 290), const Offset(0, 785), [
              const Color(0x22FFFFFF),
              const Color(0xFFFFFFFF),
              const Color(0xFFFFFFFF),
              const Color(0xAAFFFFFF),
            ], [
              0,
              0.22,
              0.78,
              1
            ]));
      canvas.restore();
      canvas.restore();
    }

    // 門：上方打下的暖光，門板中上方最亮、往下與往外自然衰減，少量灑到門邊的牆
    for (final d in _doors) {
      final c = Offset(d.center.dx, d.top + d.height * 0.42);
      final rx = d.width * 0.95, ry = d.height * 0.78;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(1, ry / rx);
      canvas.drawCircle(
          Offset.zero,
          rx,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = Gradient.radial(Offset.zero, rx, [
              const Color(0xFFF09A64),
              const Color(0xAAC0703E),
              const Color(0x00000000),
            ], [
              0,
              0.62,
              1
            ]));
      canvas.restore();
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (!enable) return;
    // 門的微弱光暈（門本身的照明已畫在暗層的燈光分佈裡）
    final glow = Paint()
      ..blendMode = BlendMode.plus
      ..color = const Color(0xFFD8642C).withOpacity(0.10)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    for (final d in _doors) {
      canvas.drawRect(d, glow);
    }
  }
}

/// 頂部星空的閃爍星光（開燈模式才顯示）
class TwinklingStars extends PositionComponent {
  bool enable = true;
  double _t = 0;
  late final List<(Offset, double, double, double, Color)> _stars = () {
    final rnd = Random(2006);
    const colors = [Color(0xFFFFFFFF), Color(0xFFD8E6FF), Color(0xFFFFF0C8)];
    return List.generate(110, (_) {
      return (
        Offset(rnd.nextDouble() * 640, rnd.nextDouble() * 280),
        0.6 + rnd.nextDouble() * 1.1, // 半徑
        1.2 + rnd.nextDouble() * 2.6, // 閃爍速度
        rnd.nextDouble() * 2 * pi, // 相位
        colors[rnd.nextInt(colors.length)],
      );
    });
  }();

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (!enable) return;
    final glow = Paint()
      ..blendMode = BlendMode.plus
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6);
    final core = Paint()..blendMode = BlendMode.plus;
    for (final (p, r, speed, phase, color) in _stars) {
      final tw = pow(0.5 + 0.5 * sin(_t * speed + phase), 2).toDouble();
      if (tw < 0.05) continue;
      glow.color = color.withOpacity(0.45 * tw);
      canvas.drawCircle(p, r * 2.2, glow);
      core.color = color.withOpacity(0.9 * tw);
      canvas.drawCircle(p, r * 0.6, core);
      // 最亮時帶一點十字光芒
      if (r > 1.3 && tw > 0.6) {
        final l = r * 4 * tw;
        final ray = Paint()
          ..blendMode = BlendMode.plus
          ..strokeWidth = 0.6
          ..color = color.withOpacity(0.5 * tw);
        canvas.drawLine(p - Offset(l, 0), p + Offset(l, 0), ray);
        canvas.drawLine(p - Offset(0, l), p + Offset(0, l), ray);
      }
    }
  }
}

/// 星空中銀河列車的窗戶與車燈亮起橘色燈光（開燈模式才顯示）。
/// 每扇窗依背景圖實際的四個角（左上、右上、右下、左下）繪製，形狀與窗框對齊。
class TrainLights extends PositionComponent {
  bool enable = true;
  double _t = 0;

  static const _orange = Color(0xFFFF9A30);
  static const List<List<Offset>> _windows = [
    [Offset(188, 207), Offset(198, 207), Offset(198, 234), Offset(187, 233)],
    [Offset(206, 208), Offset(218, 207), Offset(218, 234), Offset(205, 234)],
    [Offset(228, 208), Offset(235, 208), Offset(237, 233), Offset(226, 234)],
    [Offset(263, 201), Offset(273, 197), Offset(274, 223), Offset(260, 228)],
    [Offset(285, 190), Offset(294, 187), Offset(296, 209), Offset(284, 215)],
    [Offset(305, 181), Offset(313, 177), Offset(314, 197), Offset(304, 202)],
    [Offset(358, 166), Offset(386, 162), Offset(387, 174), Offset(357, 177)],
    [Offset(411, 157), Offset(438, 152), Offset(439, 163), Offset(409, 169)],
    [Offset(468, 145), Offset(492, 142), Offset(492, 153), Offset(466, 158)],
    [Offset(537, 133), Offset(561, 129), Offset(564, 139), Offset(538, 144)],
    [Offset(583, 125), Offset(609, 122), Offset(611, 131), Offset(580, 134)],
    [Offset(632, 117), Offset(640, 115), Offset(640, 129), Offset(630, 127)],
  ];
  static const _headlights = [Offset(183, 252), Offset(240, 252)];

  late final List<Path> _paths = [
    for (final w in _windows) Path()..addPolygon(w, true)
  ];

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (!enable) return;
    for (int i = 0; i < _paths.length; i++) {
      final k = 0.92 + 0.08 * sin(_t * 1.7 + i * 1.3);
      // 窗外一圈很淡的光，窗內依窗框形狀填滿暖光
      canvas.drawPath(
          _paths[i],
          Paint()
            ..blendMode = BlendMode.plus
            ..color = _orange.withOpacity(0.25 * k)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
      canvas.drawPath(
          _paths[i],
          Paint()
            ..blendMode = BlendMode.plus
            ..color = const Color(0xFFFFB050).withOpacity(0.55 * k));
    }
    for (final h in _headlights) {
      canvas.drawCircle(
          h,
          26,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = Gradient.radial(h, 26, [
              const Color(0xFFFFC870).withOpacity(0.55),
              _orange.withOpacity(0.18),
              _orange.withOpacity(0),
            ], [
              0,
              0.35,
              1
            ]));
      canvas.drawCircle(
          h,
          3.2,
          Paint()
            ..blendMode = BlendMode.plus
            ..color = const Color(0xFFFFF2D8));
    }
  }
}
