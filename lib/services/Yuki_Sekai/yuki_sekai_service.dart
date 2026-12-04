import 'dart:math';
import 'package:flame/cache.dart';
import 'package:flame/camera.dart';
import 'package:flame/components.dart';
import 'package:flutter/services.dart';
import 'package:flame/experimental.dart';
import 'package:project5_miyuki/widgets/Yuki_Sekai/levels/levels/level_2007_0.dart';
import 'package:project5_miyuki/widgets/Yuki_Sekai/levels/levels/level_2024_0.dart';
import 'package:project5_miyuki/widgets/Yuki_Sekai/levels/levels/level_y2006.dart';
import 'package:project5_miyuki/widgets/Yuki_Sekai/players/player.dart';

import '../../materials/InitData.dart';

class YukiSekaiService {
  bool checkCollision(Player player, block) {
    final hitbox = player.hitbox;
    final playerX = player.position.x + hitbox.offsetX;
    final playerY = player.position.y + hitbox.offsetY;
    final playerWidth = hitbox.width;
    final playerHeight = hitbox.height;

    final blockX = block.x;
    final blockY = block.y;
    final blockWidth = block.width;
    final blockHeight = block.height;

    final fixedX = player.scale.x < 0
        ? playerX - (hitbox.offsetX * 2) - playerWidth
        : playerX;
    final fixedY = block.isPlatform ? playerY + playerHeight : playerY;

    return (fixedY < blockY + blockHeight &&
        playerY + playerHeight > blockY &&
        fixedX < blockX + blockWidth &&
        fixedX + playerWidth > blockX);
  }

  /// 進入 Yuki World 時只載入這張地圖的圖片與自己的服裝
  /// （不再用 loadAllImages 把網站與所有地圖、服裝的圖都載入記憶體）。
  static Future<void> loadWorldImages(
      Images images, String world, String costume) async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final worldDir = '${images.prefix}yuki_sekai/$world/';
    final worldImages = manifest
        .listAssets()
        .where((k) =>
            k.startsWith(worldDir) &&
            !k.contains('background_display') && // 列表頁縮圖，遊戲內用不到
            RegExp(r'\.(png|jpe?g|webp)$', caseSensitive: false).hasMatch(k))
        .map((k) => k.substring(images.prefix.length))
        .toList();
    await images.loadAll(worldImages);
    await loadCostume(images, costume);
  }

  /// 載入某套服裝的四張動畫圖；不存在時改載預設服裝。回傳實際可用的服裝名稱。
  static Future<String> loadCostume(Images images, String costume) async {
    try {
      await images.loadAll(costumeFiles(costume));
      return costume;
    } catch (_) {
      await images.loadAll(costumeFiles('y2006_pink_dress'));
      return 'y2006_pink_dress';
    }
  }

  static List<String> costumeFiles(String costume) => [
        for (final state in ['Idle', 'Run', 'Jump', 'Fall'])
          'yuki_sekai/Main Characters/$costume/$state (32x32).png'
      ];

  World generateLevel(String levelName, Player player) {
    if (levelName == '2007_0')
      return Level_2007_0(levelName: levelName, player: player);
    else if (levelName == '2024_0')
      return Level_2024_0(levelName: levelName, player: player);
    else
      return Level_y2006(levelName: levelName, player: player);
  }

  /// 手機直式時畫面放大的倍率：上下視野不變，左右視野縮小、改為跟著角色捲動
  static const double portraitZoom = 1.2;

  /// 鏡頭看到的世界範圍（寬×高）
  static Vector2 viewSize(String levelName, {bool zoomed = false}) {
    final base = levelName == 'y2006' ? Vector2(640, 300) : Vector2(800, 350);
    return zoomed ? Vector2(base.x / portraitZoom, base.y) : base;
  }

  /// 舞台（世界）寬度
  static double worldWidth(String levelName) =>
      levelName == 'y2006' ? 640 : 800;

  CameraComponent generateCamera(World world, String levelName, Player player,
      {bool zoomed = false}) {
    final view = viewSize(levelName, zoomed: zoomed);
    CameraComponent cam;
    if (levelName == '2024_0') {
      // 視野固定在整個舞台（不跟著角色上下移動）
      cam = CameraComponent.withFixedResolution(
          world: world, width: view.x, height: view.y);
      cam.viewfinder.anchor = Anchor.centerLeft;
      cam.viewfinder.position = Vector2(0, 310);
      cam.priority = 0;
    } else if (levelName == '2007_0') {
      cam = CameraComponent.withFixedResolution(
          world: world, width: view.x, height: view.y);
      cam.viewfinder.anchor = Anchor.centerLeft;
      cam.setBounds(Rectangle.fromLTRB(0, 0, 800, 300));
      cam.follow(player, verticalOnly: true);
      cam.priority = 0;
    } else {
      cam = CameraComponent.withFixedResolution(
          world: world, width: view.x, height: view.y);
      cam.viewfinder.anchor = Anchor.centerLeft;
      cam.follow(player, verticalOnly: true);
      cam.priority = 0;
    }
    return cam;
  }

  static List<int> getGarmentAnimationAmount(String costume) {
    //idle, running, jumping, falling
    switch (costume) {
      case 'y2006_pink_dress':
        return [11, 4, 1, 1];
      case 'y2006_black_dress':
        return [11, 4, 1, 1];
      case '2007_0_red_dress':
        return [8, 4, 1, 1];
      case '2024_0_color_dress':
        return [4, 6, 1, 1];
      default:
        return [11, 4, 1, 1];
    }
  }

  static double getGarmentAnimationStepTime(String costume, String state) {
    //idle, running, jumping, falling
    int index = 0;
    List<double> stepTime = [];
    switch (state) {
      case 'Idle':
        index = 0;
        break;
      case 'Run':
        index = 1;
        break;
      case 'Jump':
        index = 2;
        break;
      default:
        index = 3;
        break;
    }
    switch (costume) {
      case 'y2006_pink_dress':
        stepTime = [0.05, 0.1, 0.05, 0.05];
        break;
      case 'y2006_black_dress':
        stepTime = [0.05, 0.1, 0.05, 0.05];
        break;
      case '2007_0_red_dress':
        stepTime = [1.5, 0.2, 0.05, 0.05];
        break;
      case '2024_0_color_dress':
        stepTime = [0.2, 0.12, 0.05, 0.05];
        break;
      default:
        stepTime = [0.05, 0.1, 0.05, 0.05];
        break;
    }

    return stepTime[index];
  }

  static Vector2 getGarmentAnimationTextureSize(String costume) {
    //idle, running, jumping, falling
    switch (costume) {
      case 'y2006_pink_dress':
        return Vector2.all(64);
      default:
        return Vector2.all(64);
    }
  }
}

/// 視野比舞台窄時（手機直式），視野一直以角色為中心；
/// 視野左右碰到地圖邊界時停住，只剩角色移動。
class HorizontalCameraFollow extends Component {
  final CameraComponent cam;
  final Player player;
  final double viewWidth;
  final double worldWidth;

  HorizontalCameraFollow({
    required this.cam,
    required this.player,
    required this.viewWidth,
    required this.worldWidth,
  });

  @override
  void update(double dt) {
    super.update(dt);
    final w = player.size.x;
    final cx = player.position.x + (player.scale.x > 0 ? w / 2 : -w / 2);
    final left = (cx - viewWidth / 2)
        .clamp(0.0, max(0.0, worldWidth - viewWidth))
        .toDouble();
    // 注意：viewfinder.position 取得的是副本，需整個重新指定
    cam.viewfinder.position = Vector2(left, cam.viewfinder.position.y);
  }
}
