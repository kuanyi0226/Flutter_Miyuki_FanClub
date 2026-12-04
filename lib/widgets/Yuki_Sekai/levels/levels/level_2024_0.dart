import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame_tiled/flame_tiled.dart';
import 'package:flutter/foundation.dart';
import 'package:project5_miyuki/materials/InitData.dart';
import 'package:project5_miyuki/widgets/Yuki_Sekai/players/player.dart';
import 'package:project5_miyuki/widgets/Yuki_Sekai/components/collision_block.dart';
import 'package:project5_miyuki/widgets/Yuki_Sekai/players/other_player.dart';

/// 2024 歌会 VOL.1「夜会組曲」：五幕佈景每 30 秒輪換，所有玩家依時鐘同步。
/// 1 幻景酒店、2 緣切寺、3 竹林、4 銀河鐵道、5 小東京旅店
class Level_2024_0 extends World {
  static const double sceneSeconds = 30; // 每一幕完整呈現的時間（不含過渡）
  static const int sceneCount = 5;
  static const double moveSeconds = 5; // 佈景進場／退場時間（等速）
  static const double _dimSeconds = 3; // 佈景離場前的暗場時間
  // 第一～三幕：進場 5 秒＋30 秒＋暗場 3 秒，之後才退場
  static const double _showEnd = moveSeconds + sceneSeconds + _dimSeconds;
  static const double _fadeSeconds = 2; // 燈光淡入淡出
  static const double _trainLightSeconds = 8; // 銀河鐵道火車燈光球持續時間
  static const double _tokyoOutSeconds = 4; // 小東京結尾燈光慢慢暗掉的時間
  static const double _tokyoFreezeHold = 1; // 光束定格、完全停住後才開始變暗
  static const double _curtainHold = 1; // 布幕合上後停留的秒數
  static const double _tokyoBeamStart = 5.0; // 小東京彩色光柱出現（招牌剛好降到定位）
  static const double _tokyoBeamRamp = 0.03; // 直接出現，不漸亮
  // 寺廟（x 230–570）完全露出時：布幕單側需打開 170／400
  static const double _templeRevealed = _curtainHold + 170 / 400 * moveSeconds;
  // 布幕內緣移到離兩側約 1/3 處（x≈267／533）：單側打開 133／400
  // 竹林的布幕只開到柵欄內緣（x 284／516）：單側打開 116／400
  static const double _bambooCurtain = 116 / 400;
  static const double _bambooCurtainStop =
      _curtainHold + _bambooCurtain * moveSeconds;

  /// 每一幕的總長度＝進場過渡＋30 秒＋退場過渡。
  static double _sceneLength(int scene) => switch (scene) {
        // 佈景進場 → 30 秒 → 暗場 → 佈景退場
        0 || 1 => _showEnd + moveSeconds,
        // 竹林：暗場後不移走，布幕合上就結束（留半秒全暗）
        2 => _showEnd + _bambooCurtain * moveSeconds + 0.5,
        // 銀河鐵道：淡入 → 30 秒 → 火車燈光球 8 秒 → 淡出
        3 => _fadeSeconds + sceneSeconds + _trainLightSeconds + _fadeSeconds,
        // 小東京：招牌降下 → 30 秒 → 光柱定格、燈光暗到一半 → 招牌升起
        _ => moveSeconds +
            sceneSeconds +
            _tokyoFreezeHold +
            _tokyoOutSeconds / 2 +
            moveSeconds,
      };
  static final double _cycleLength =
      List.generate(sceneCount, _sceneLength).reduce((a, b) => a + b);

  late TiledComponent level;
  final String levelName;
  final Player player;
  late final YakaiSuiteLights lights;
  final StageCurtain _curtain = StageCurtain()..priority = -2;
  final StageDim _dim = StageDim()..priority = 8; // 在角色之上，換場暗場時角色也一起變暗
  List<CollisionBlock> collisionBlocks = [];
  List<String> otherplayers = []; //uid
  late SpriteComponent _background;
  late final SpriteComponent _doors, _bamboo, _sign;
  late final RedTemple _temple;

  Level_2024_0({required this.levelName, required this.player});

  @override
  FutureOr<void> onLoad() async {
    otherplayers.clear();
    final dir = 'yuki_sekai/$levelName';
    _background = SpriteComponent.fromImage(
        await Flame.images.load('$dir/background.png'));
    // 佈景在背景圖之下，從柵欄縫隙與中央留空處露出
    _doors = await _prop('$dir/scene1_doors.png');
    // 門的原圖偏白，壓暗並偏橘
    _doors.paint.colorFilter =
        const ColorFilter.mode(Color(0xFFE08A45), BlendMode.modulate);
    _temple = RedTemple(await Flame.images.load('$dir/scene2_temple.png'))
      ..priority = -4
      ..position = Vector2(2000, 0);
    // 寺廟本身壓暗一點
    _temple.paint.colorFilter =
        const ColorFilter.mode(Color(0xFFB4B4B4), BlendMode.modulate);
    // 竹林高度約為視野的一半再高一點（原圖 226x260 縮為 170x195）
    _bamboo = await _prop('$dir/scene3_bamboo.png')
      ..size = Vector2(170, 195);
    // 招牌吊在布幕前方（不被布幕擋住）
    _sign = await _prop('$dir/scene5_sign.png')
      ..priority = -1;

    level = await TiledComponent.load(
      '$levelName.tmx',
      Vector2.all(16),
      // The legacy HTML renderer cannot draw a sprite atlas.
      useAtlas: !kIsWeb || const bool.fromEnvironment('FLUTTER_WEB_USE_SKIA'),
    );

    add(level);
    add(_background);
    // 柵欄在佈景之前、背景（地板與階梯）之後，佈景經過時從縫隙露出
    add(SlatWalls()..priority = -3);
    // 幻景酒店開場的黑色布幕（在柵欄前、階梯後）
    add(_curtain);
    addAll([_doors, _temple, _bamboo, _sign]);
    final spawnPointsLayer = level.tileMap.getLayer<ObjectGroup>('SpawnPoints');

    if (spawnPointsLayer != null) {
      for (final spawnPoint in spawnPointsLayer.objects) {
        switch (spawnPoint.class_) {
          case 'Player':
            player.position = Vector2(spawnPoint.x, spawnPoint.y);
            // 與其他玩家同層、在燈光暗層之下：場景變暗時所有角色一起變暗
            player.priority = 5;
            add(player);
            break;
          default:
        }
      }
    }

    final collisionsLayer = level.tileMap.getLayer<ObjectGroup>('Collisions');
    if (collisionsLayer != null) {
      for (final collision in collisionsLayer.objects) {
        final block = CollisionBlock(
            position: Vector2(collision.x, collision.y),
            size: Vector2(collision.width, collision.height),
            isPlatform: collision.class_ == 'Platform');
        collisionBlocks.add(block);
        add(block);
      }
    }
    player.collisionBlocks = collisionBlocks;

    lights = YakaiSuiteLights()
      ..priority = 6
      ..temple = _temple
      ..background = _background
      ..sign = _sign;
    // 地板上的光在角色（5）後面，其餘燈光與暗層在角色前面
    _dim.lights = lights;
    addAll([lights, FloorLights(lights)..priority = 4, _dim]);
    _updateScene();

    return super.onLoad();
  }

  Future<SpriteComponent> _prop(String path) async =>
      SpriteComponent.fromImage(await Flame.images.load(path))
        ..priority = -4
        ..position = Vector2(2000, 0);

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
          new_player.priority = 5;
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
    _updateScene();
    super.update(dt);
  }

  /// 依時鐘決定目前第幾幕與幕內秒數，所有玩家看到同一幕。
  void _updateScene() {
    final now = DateTime.now().millisecondsSinceEpoch / 1000.0;
    var local = now % _cycleLength;
    var scene = 0;
    while (scene < sceneCount - 1 && local >= _sceneLength(scene)) {
      local -= _sceneLength(scene);
      scene++;
    }
    final length = _sceneLength(scene);
    // 第一～三幕：燈光與整個場景先慢慢變暗，暗場後佈景才移走。
    // 小東京：開場全暗；招牌降到一半時彩色光柱瞬間全亮，
    // 招牌就定位兩秒後鋪光與暖光才慢慢亮起。
    final out = switch (scene) {
      0 || 1 || 2 => _smooth((_showEnd - local) / _dimSeconds),
      // 小東京：30 秒結束時光柱定格，燈串與所有燈光慢慢暗掉，暗到一半時招牌升起
      4 => 1 -
          _smooth((local - moveSeconds - sceneSeconds - _tokyoFreezeHold) /
              _tokyoOutSeconds),
      _ => _smooth((length - local) / _fadeSeconds),
    };
    final fade = switch (scene) {
      // 緣切寺：布幕打開到能看見整座寺廟時，燈光與地板斑紋才慢慢亮起
      // 緣切寺：比整座寺廟露出提早一秒開始點燈
      1 => _smooth((local - (_templeRevealed - 1)) / 3) * out,
      // 竹林：布幕停止（開到柵欄內緣）後，背光以外的燈光才開始亮起
      2 => _smooth((local - _bambooCurtainStop) / 3) * out,
      4 => _smooth((local - moveSeconds - 2) / 3) * out,
      _ => _smooth(local / _fadeSeconds) * out,
    };
    // 竹林背光：布幕一開始打開就慢慢變亮
    final backFade =
        scene == 2 ? _smooth((local - _curtainHold) / 3) * out : fade;
    final tokyoBeams = scene == 4
        ? _smooth((local - _tokyoBeamStart) / _tokyoBeamRamp) * out
        : 0.0;

    for (final prop in [_doors, _temple, _bamboo, _sign]) {
      prop.position.x = 2000;
    }
    switch (scene) {
      case 0:
        _slide(_doors, 0, 120, local, length, slideIn: false);
        break;
      case 1:
        _slide(_temple, 230, 221, local, length, slideIn: false);
        // 30 秒的最後十秒，寺廟由下往上逐漸染成紅色（夜会中緣切寺最後被燒毀），
        // 暗場時紅色隨燈光完全褪去，佈景退場時已恢復原色。
        // 火紅色屬於燈光效果，關閉燈光時不變紅
        _temple
          ..red = InitData.turnOnEffect
              ? _smooth((local - (moveSeconds + sceneSeconds - 10)) / 10)
              : 0
          ..redOpacity = fade;
        break;
      case 2:
        // 竹林不移入也不移出：由布幕打開露出、結束時布幕合上遮住
        _bamboo.position.setValues(315, 250);
        break;
      case 4:
        _drop(_sign, 308, YakaiSuiteLights.signY, local, length);
        break;
    }

    // 黑色布幕：幻景酒店開場從中央切開、兩塊等速往兩側打開（約 5 秒完全露出柵欄）；
    // 竹林暗場後再等速合上，銀河鐵道與小東京都在布幕前演出
    final curtainOpen = switch (scene) {
      // 幻景酒店：開場打開；結束時門開始移動的同時布幕合上
      0 => min(_linear(local / moveSeconds),
          1 - _linear((local - (length - moveSeconds)) / moveSeconds)),
      // 緣切寺：合上後停一秒再打開，露出已就定位的寺廟；
      // 結束時寺廟開始移動的同時布幕合上
      1 => min(_linear((local - _curtainHold) / moveSeconds),
          1 - _linear((local - (length - moveSeconds)) / moveSeconds)),
      // 竹林：同樣等速打開，但只開到柵欄內緣（兩側柵欄仍被遮住）；
      // 結束時竹林開始移動的同時等速合上
      2 => (min((local - _curtainHold) / moveSeconds,
              _bambooCurtain - (local - _showEnd) / moveSeconds))
          .clamp(0.0, _bambooCurtain),
      _ => 0.0,
    };
    _curtain.open = curtainOpen;

    final prop = [_doors, _temple, _bamboo, null, _sign][scene];
    lights
      ..enable = InitData.turnOnEffect
      ..propPosition = prop?.position ?? Vector2.zero()
      ..scene = scene
      ..round = (now ~/ _cycleLength).toInt()
      ..time = now
      ..fade = fade
      ..backFade = backFade
      ..beamFade = tokyoBeams
      ..bulbFade = scene == 4 ? out : 0
      // 小東京 30 秒結束時彩色光柱突然定格
      ..beamTime = min(local, moveSeconds + sceneSeconds) - _tokyoBeamStart
      ..sceneTime = local
      ..curtainOpen = curtainOpen;
    _dim
      ..enable = InitData.turnOnEffect
      ..fade = switch (scene) { 4 => tokyoBeams, 2 => backFade, _ => fade };
  }

  /// 從右側柵欄後方移到中央，結束前往左移入左側柵欄後方。
  void _slide(
      SpriteComponent prop, double x, double y, double local, double length,
      {bool slideIn = true}) {
    final enter = slideIn ? _linear(local / moveSeconds) : 1.0;
    final exit = _linear((local - (length - moveSeconds)) / moveSeconds);
    final startX = 800.0;
    final endX = -prop.size.x;
    prop.position
      ..x = startX + (x - startX) * enter + (endX - x) * exit
      ..y = y;
  }

  /// 從天而降，結束前升回上方。
  void _drop(
      SpriteComponent prop, double x, double y, double local, double length) {
    final top = -prop.size.y - 20;
    final enter = _linear(local / moveSeconds);
    final exit = _linear((local - (length - moveSeconds)) / moveSeconds);
    prop.position
      ..x = x
      ..y = top + (y - top) * (enter - exit);
  }

  static double _smooth(double t) {
    final v = t.clamp(0.0, 1.0);
    return v * v * (3 - 2 * v);
  }

  static double _linear(double t) => t.clamp(0.0, 1.0);
}

/// 緣切寺佈景：[red] 0→1 時，亮紅色由底部平滑往上蔓延，最後整座變紅。
/// 只染寺廟本身的像素（不畫火光、不閃爍）。
class RedTemple extends SpriteComponent {
  RedTemple(Image image) : super.fromImage(image);

  double red = 0; // 由下往上蔓延的進度
  double redOpacity = 1; // 整體濃淡（暗場時整座一起褪去）

  static const _edge = 70.0; // 漸層交界的高度

  // 依原圖明暗對應成紅色調：暗處深紅、中間調正紅、亮處偏橘，
  // 木紋與窗格線條保留（像被紅光從內照亮，而不是塗上同一種紅）
  static const _redLit = ColorFilter.matrix([
    0.814, 1.597, 0.310, 0, -51, //
    0.287, 0.563, 0.110, 0, -41, //
    0.143, 0.282, 0.054, 0, -16, //
    0, 0, 0, 1, 0,
  ]);

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (red > 0 && redOpacity > 0) paintRed(canvas);
  }

  /// 畫出紅色版本（已依蔓延進度與寺廟透明度裁切），座標以寺廟左上為原點。
  void paintRed(Canvas canvas) {
    final rect = Offset.zero & size.toSize();
    // 紅色前緣：red=0 在底部，red=1 時整個漸層移出頂端
    final front = size.y - red * (size.y + _edge);
    canvas.saveLayer(
        rect, Paint()..color = Color.fromRGBO(0, 0, 0, redOpacity));
    sprite?.render(canvas,
        size: size, overridePaint: Paint()..colorFilter = _redLit);
    // 下半部中央較亮、偏橘，上方較暗，避免整片同一種紅
    final glowCenter = Offset(size.x * 0.5, size.y * 0.75);
    canvas.drawRect(
        rect,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = Gradient.radial(glowCenter, size.x * 0.42, [
            const Color(0x55FF4418),
            const Color(0x00FF4418),
          ]));
    canvas.drawRect(
        rect,
        Paint()
          ..blendMode = BlendMode.modulate
          ..shader =
              Gradient.linear(Offset.zero, Offset(size.x * 0.8, size.y), [
            const Color(0xFF705858),
            const Color(0xFFFFFFFF),
          ]));
    // 以寺廟原本的透明度裁切，透明處不留顏色
    sprite?.render(canvas,
        size: size, overridePaint: Paint()..blendMode = BlendMode.dstIn);
    // 由下往上蔓延的漸層
    canvas.drawRect(
        rect,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = Gradient.linear(Offset(0, front), Offset(0, front + _edge),
              [const Color(0x00000000), const Color(0xFFFFFFFF)]));
    canvas.restore();
  }
}

/// 夜会組曲的燈光：暗場＋各幕不同的燈具，全部以 Canvas 繪製並淡入淡出。
class YakaiSuiteLights extends PositionComponent {
  bool enable = true;
  int scene = 0;
  double time = 0;
  int round = 0; // 第幾輪（用來讓每輪的搖頭燈起始方向隨機但各玩家一致）
  double fade = 1;
  double beamFade = 0; // 小東京彩色光柱（與其他燈分開亮起）
  double backFade = 1; // 竹林背光（比其他燈先亮）
  double bulbFade = 0; // 小東京聖誕燈串（開場就亮）
  double beamTime = 0; // 彩色光柱亮起後經過的秒數
  double sceneTime = 0; // 幕內秒數（含進場過渡）
  double curtainOpen = 1; // 黑色布幕打開程度（0＝全關，1＝完全打開）
  Vector2 propPosition = Vector2.zero(); // 目前佈景的位置（光暈跟著佈景移動）

  // 第一幕八扇門在 scene1_doors.png 內的左上角（寬 36、高 86）
  static const List<Offset> _doorOffsets = [
    Offset(138, 17),
    Offset(218, 42),
    Offset(275, 25),
    Offset(342, 69),
    Offset(425, 59),
    Offset(478, 21),
    Offset(549, 17),
    Offset(627, 30),
  ];

  // 四盞藍燈等高（比門的頂端高一點）：兩側約第 8 根柵欄的位置，
  // 另兩盞在中央留空區的左右邊界
  static const double _backLightY = 118;
  static final List<Offset> _backLights = [
    Offset(SlatWalls.bars[7].center.dx, _backLightY),
    const Offset(280, _backLightY),
    const Offset(520, _backLightY),
    Offset(SlatWalls.bars[SlatWalls.bars.length - 8].center.dx, _backLightY),
  ];
  // 所有透光處（柵欄縫隙＋中央留空），用來讓佈景的發光不蓋到柵欄
  static final Path _allOpeningsPath = () {
    final p = Path();
    for (final o in SlatWalls.openings) {
      p.addRect(Rect.fromLTRB(o[0], 0, o[1], SlatWalls.bottom));
    }
    return p;
  }();
  static final Path _openingsPath = () {
    final p = Path();
    for (final o in SlatWalls.openings) {
      if (o[1] - o[0] > 50) continue; // 中央留空不算（光暈不擴散到門上）
      p.addRect(Rect.fromLTRB(o[0], 0, o[1], SlatWalls.bottom));
    }
    return p;
  }();

  static const Offset _stagePool = Offset(400, 450); // 白色演唱台頂面中心
  static const double signY = -114; // 招牌降下後的 y
  static const double _floorY = 452;
  static const double _rigY = 142; // 燈具所在高度（畫面上緣附近）
  static const double _tokyoRigY = 122; // 小東京燈具較高

  final Paint _dark = Paint()..color = const Color(0x8C05060A);
  RedTemple? temple;
  SpriteComponent? background; // 階梯與地板（佈景的發光不能蓋到前面的階梯）
  SpriteComponent? sign; // 小東京招牌（鋪光在招牌後面，不染到招牌）
  final List<_Star> _stars = _Star.generate(240);
  final List<_Blot> _blots = _Blot.generate(); // 緣切寺地板的藍白斑紋
  final List<_Orb> _orbs = _Orb.generate();

  /// true 時只畫照在地板上的光（由 [FloorLights] 在角色後面那一層呼叫）
  bool floorPass = false;

  bool get _hasLight =>
      fade > 0 || (scene == 4 && beamFade > 0) || (scene == 2 && backFade > 0);

  /// 地板上的光（光圈、光斑、光球、柵欄影子）畫在角色後面，角色走過去身上不會有亮斑。
  /// 這一層在暗層之下，所以依暗層濃度補回亮度，看起來和原本一樣。
  void renderFloor(Canvas canvas) {
    if (!enable || !_hasLight) return;
    final dark = scene == 4 ? 0.55 - 0.25 * fade : 0.55;
    final gain = 1 / (1 - dark);
    canvas.saveLayer(
        const Rect.fromLTWH(0, 0, 800, 533),
        Paint()
          ..blendMode = BlendMode.plus
          ..colorFilter = ColorFilter.matrix(<double>[
            1, 0, 0, 0, 0, //
            0, 1, 0, 0, 0, //
            0, 0, 1, 0, 0, //
            0, 0, 0, gain, 0,
          ]));
    floorPass = true;
    _drawScene(canvas);
    floorPass = false;
    canvas.restore();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (!enable) return;
    // 小東京整體較明亮
    canvas.drawRect(
        const Rect.fromLTWH(0, 0, 800, 533),
        scene == 4
            ? (Paint()..color = Color.fromRGBO(5, 6, 10, 0.55 - 0.25 * fade))
            : _dark);
    if (!_hasLight) return;
    _drawScene(canvas);
  }

  void _drawScene(Canvas canvas) {
    switch (scene) {
      case 0:
        _mirageHotel(canvas);
        break;
      case 1:
        _enkiriDera(canvas);
        break;
      case 2:
        _bambooGrove(canvas);
        break;
      case 3:
        _galaxyTrain(canvas);
        break;
      case 4:
        _littleTokyo(canvas);
        break;
    }
  }

  // 第一幕：整體藍光，中央一束錐形白光
  void _mirageHotel(Canvas canvas) {
    // 除整體鋪光外，只有四道柵欄後方的燈：以錐形往客席斜下方照，
    // 柵欄擋住的部分只在地板上形成一條條影子。
    // 布幕打開到哪裡，就露出哪裡的燈：燈具與空中光柱只在布幕開口內，
    // 落在前方地板的光依燈具露出的程度出現。
    final half = 400 * curtainOpen;
    final opening = Path()
      ..addRect(Rect.fromLTRB(400 - half, 0, 400 + half, SlatWalls.bottom))
      ..addRect(const Rect.fromLTRB(0, SlatWalls.bottom, 800, 533));
    final f = fade;
    void lights(
        double washK, double k, Color washTop, Color washBottom, Color? lamp) {
      if (washK > 0 && !floorPass) {
        fade = f * washK;
        _wash(canvas, const Rect.fromLTWH(0, 0, 800, 533), washTop, 0.16,
            washBottom, 0.08);
      }
      if (lamp != null && k > 0) {
        for (final s in _backLights) {
          final exposed = _smoothStep((half - (s.dx - 400).abs() + 18) / 36);
          if (exposed <= 0) continue;
          canvas.save();
          canvas.clipPath(opening);
          fade = f * k * exposed;
          _slatBacklight(canvas, s, lamp);
          fade = f * k;
          canvas.restore();
        }
      }
      fade = f;
    }

    // 30 秒的最後 13 秒開始（3 秒內完成）：四道藍光慢慢消失，同時中央地板的紅光慢慢浮現；
    // 藍色鋪光慢慢轉成紅色鋪光（紅色鋪光稍晚開始，交疊時兩者都很淡，避免混出紫色）
    final e = sceneTime - (5 + 30 - 13);
    final blueK = 1 - _smoothStep(e / 3);
    final redK = _smoothStep(e / 3);
    final blueWashK = 1 - _smoothStep(e / 2);
    final redWashK = _smoothStep((e - 1) / 2);
    lights(blueWashK, blueK, const Color(0xFF1F3CFF), const Color(0xFF0A1250),
        const Color(0xFF2448FF));
    lights(redWashK, 0, const Color(0xFFFF2418), const Color(0xFF500806), null);
    if (redK > 0 && floorPass) {
      // 中央地板的紅光：比白色演唱區域大，只照在前方地板上（不浮空）
      canvas.save();
      canvas.clipRect(const Rect.fromLTRB(0, 450, 800, 533));
      canvas.translate(400, 466);
      canvas.scale(1, 22 / 160);
      canvas.drawCircle(
          Offset.zero,
          160,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = Gradient.radial(Offset.zero, 160, [
              const Color(0xFFFF2A1E).withOpacity(0.60 * redK * fade),
              const Color(0xFFFF2A1E).withOpacity(0.38 * redK * fade),
              const Color(0x00FF2A1E),
            ], [
              0,
              0.6,
              1
            ]));
      canvas.restore();
    }
    // 中央光束（與銀河鐵道同款），地板光圈貼合白色演唱台
    if (floorPass) {
      _pool(canvas, _stagePool, 104, 18, const Color(0xFFFFFFFF), 0.65);
      return;
    }
    _centerBeam(canvas, 1);
    // 門本身發出的橘黃色光（柵欄後方的門較暗，只從縫隙透出；布幕後方不發光）
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(400 - half, 0, 400 + half, 533));
    for (final d in _doorOffsets) {
      final r =
          Rect.fromLTWH(propPosition.x + d.dx, propPosition.y + d.dy, 36, 86);
      final behindSlats = r.center.dx < 284 || r.center.dx > 516;
      final a = behindSlats ? 0.10 : 0.18;
      canvas.drawRect(
          r.inflate(6),
          Paint()
            ..blendMode = BlendMode.plus
            ..color = const Color(0xFFFF7418).withOpacity(a * fade)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
      canvas.drawRect(
          r.deflate(3),
          Paint()
            ..blendMode = BlendMode.plus
            ..color = const Color(0xFFFF8A2A).withOpacity(a * 0.6 * fade)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    }
    canvas.restore();
  }

  // 第二幕：多束細細的藍光與黯淡白光由上往下，地板藍色斑駁光影
  void _enkiriDera(Canvas canvas) {
    if (floorPass) {
      _enkiriFloor(canvas);
      return;
    }
    // 淡淡的整體深藍色鋪光
    _wash(canvas, const Rect.fromLTWH(0, 0, 800, 533), const Color(0xFF0B1C9A),
        0.26, const Color(0xFF071460), 0.18);
    final red = temple?.red ?? 0;
    // 細光柱與燈具在布幕後方的部分不出現（地板斑紋在布幕前方）
    final half = 400 * curtainOpen;
    canvas.save();
    canvas.clipPath(Path()
      ..addRect(Rect.fromLTRB(400 - half, 0, 400 + half, SlatWalls.bottom))
      ..addRect(const Rect.fromLTRB(0, SlatWalls.bottom, 800, 533)));
    for (int i = 0; i < 15; i++) {
      final x = 50.0 + i * 50;
      final blue = i.isEven;
      _beam(canvas, Offset(x, _rigY), Offset(x + (blue ? 0 : 6), 390),
          topWidth: 3,
          bottomWidth: blue ? 22 : 30,
          color: blue ? const Color(0xFF2E5BFF) : const Color(0xFFBFD2E6),
          alpha: (blue ? 0.55 : 0.20) * (1 - 0.6 * red),
          endAlpha: 0);
      _fixture(canvas, Offset(x, _rigY),
          blue ? const Color(0xFF6E8CFF) : const Color(0xFFDDE6F0), 1.6, 0.8);
    }
    canvas.restore();
    // 照在寺廟上的微弱白光
    _pool(canvas, const Offset(400, 330), 240, 200, const Color(0xFFBFD0E8),
        0.10 * (1 - red));
    // 寺廟變紅後發出紅光（只從柵欄縫隙與中央透出），隨燈光一起暗下
    final t = temple;
    if (t != null && red > 0) {
      canvas.save();
      canvas.clipPath(_allOpeningsPath);
      canvas.saveLayer(
          const Rect.fromLTWH(0, 0, 800, 533),
          Paint()
            ..blendMode = BlendMode.plus
            ..color = Color.fromRGBO(0, 0, 0, 0.25 * fade));
      canvas.save();
      canvas.translate(t.position.x, t.position.y);
      t.paintRed(canvas);
      canvas.restore();
      // 扣掉擋在寺廟前面的階梯與地板
      background?.sprite?.render(canvas,
          size: background!.size,
          overridePaint: Paint()..blendMode = BlendMode.dstOut);
      canvas.restore();
      canvas.restore();
    }
  }

  /// 緣切寺地板的藍白斑紋
  // 斑紋位置固定，只在第一次畫成圖片（2 倍解析度），之後每幀直接貼上，
  // 省去每幀數百次模糊運算；外觀與逐一繪製相同
  Image? _blotImage;
  static const Rect _blotArea = Rect.fromLTWH(-20, 436, 840, 60);

  Image _buildBlotImage() {
    final recorder = PictureRecorder();
    final c = Canvas(recorder);
    c.scale(2);
    c.translate(-_blotArea.left, -_blotArea.top);
    final blue = Paint()
      ..blendMode = BlendMode.plus
      ..color = const Color(0xFF3A5CFF).withOpacity(0.15)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    final white = Paint()
      ..blendMode = BlendMode.plus
      ..color = const Color(0xFFDCE6F5).withOpacity(0.10)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    for (final b in _blots) {
      c.drawOval(Rect.fromCenter(center: b.center, width: b.w, height: b.h),
          b.white ? white : blue);
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
        (_blotArea.width * 2).toInt(), (_blotArea.height * 2).toInt());
    picture.dispose();
    return image;
  }

  void _enkiriFloor(Canvas canvas) {
    final img = _blotImage ??= _buildBlotImage();
    canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        _blotArea,
        Paint()
          ..blendMode = BlendMode.plus
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(255, 255, 255, fade));
  }

  @override
  void onRemove() {
    _blotImage?.dispose();
    _blotImage = null;
    super.onRemove();
  }

  // 第三幕：中央三束黃橘色光從上往下
  void _bambooGrove(Canvas canvas) {
    if (floorPass) {
      _pool(canvas, const Offset(400, _floorY - 2), 210, 18,
          const Color(0xFFFFC27A), 0.45);
      return;
    }
    // 竹林後方淡淡的背光（比其他燈先亮）
    final f = fade;
    fade = backFade;
    _wash(canvas, const Rect.fromLTWH(315, 195, 170, 251),
        const Color(0xFF9FB4C8), 0.10, const Color(0xFF203040), 0.06);
    fade = f;
    const xs = [384.0, 400.0, 416.0];
    for (int i = 0; i < 3; i++) {
      final src = Offset(xs[i], _rigY + 4);
      _beam(canvas, src, Offset(400 + (i - 1) * 46, _floorY),
          topWidth: 6,
          bottomWidth: 120,
          color: const Color(0xFFFFB55A),
          alpha: 0.30,
          endAlpha: 0.12);
      _fixture(canvas, src, const Color(0xFFFFF1C8), 3.2, 1);
    }
  }

  // 第四幕：中央錐形藍白光，全場點綴綠色與黃色的星光
  void _galaxyTrain(Canvas canvas) {
    // 30 秒的最後十秒：中央光束消失、地板浮現白色光球，
    // 光球之後直直往客席移動並消失，星光同時慢慢淡去
    final e = sceneTime - (2 + 30 - 10);
    final beamK = 1 - _smoothStep(e / 1.0);
    // 星光：中央光柱點亮（2 秒）後再過兩秒才慢慢出現；最後隨光球移動淡去
    final starK =
        _smoothStep((sceneTime - 4) / 3) * (1 - _smoothStep((e - 4) / 6));
    if (floorPass) {
      if (e > 0) _floorOrbs(canvas, e);
      _pool(canvas, _stagePool, 104, 18, const Color(0xFFC8D8FF), 0.6 * beamK);
      return;
    }
    final star = Paint()..blendMode = BlendMode.plus;
    for (final s in _stars) {
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * sin(time * s.speed + s.phase));
      final y = 135 + s.y % 310;
      star.color = s.color.withOpacity(twinkle * fade * starK);
      canvas.drawCircle(Offset(s.x, y), s.r, star);
    }
    // 光球照向客席後，正中央上方出現冒著強光的圓形大光球（銀河鐵道的火車燈），
    // 持續 8 秒後隨整幕淡出暗掉
    if (e > 10) _trainLight(canvas, _smoothStep((e - 10) / 2) * fade);
    _centerBeam(canvas, beamK);
  }

  /// 中央錐形光：外圍深藍、中心白，由外往內多層漸變並大幅柔化，看不出交界
  /// （幻景酒店與銀河鐵道共用）
  void _centerBeam(Canvas canvas, double k) {
    if (k <= 0) return;
    const src = Offset(400, 0), dst = Offset(400, _floorY);
    const blue = Color(0xFF1A3AE0), white = Color(0xFFF2F6FF);
    const layers = 7;
    for (int i = 0; i < layers; i++) {
      final t = i / (layers - 1); // 0＝最外層，1＝中心
      final top = 13 - 8 * t, bottom = 104 - 66 * t;
      final c = Color.lerp(blue, white, t * t)!;
      final a = (0.16 + 0.04 * t) * 0.75;
      canvas.drawPath(
          Path()
            ..moveTo(src.dx - top / 2, src.dy)
            ..lineTo(dst.dx - bottom / 2, dst.dy)
            ..lineTo(dst.dx + bottom / 2, dst.dy)
            ..lineTo(src.dx + top / 2, src.dy)
            ..close(),
          Paint()
            ..blendMode = BlendMode.plus
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 + bottom * 0.10)
            ..shader = Gradient.linear(src, dst, [
              c.withOpacity(a * fade * k),
              c.withOpacity(a * 0.6 * fade * k),
            ]));
    }
  }

  /// 地板上的白色光球（透視關係畫成橢圓），浮現後直直往客席（畫面下方）移動，
  /// 越靠近客席越大，離開舞台前淡出。
  void _floorOrbs(Canvas canvas, double e) {
    final appear = _smoothStep(e / 1.5);
    final glow = Paint()..blendMode = BlendMode.plus;
    for (final o in _orbs) {
      final m = _smoothStep((e - 4 - o.delay) / 5.5);
      final y = o.y + m * (510 - o.y);
      final scale = 1 + (y - 452) / 18; // 越靠近客席越大
      final leave = 1 - _smoothStep((y - 476) / 14);
      final a = appear * leave * fade;
      if (a <= 0) continue;
      final w = o.size * scale, h = o.size * 0.32 * scale;
      final c = Offset(o.x, y);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(1, h / w);
      glow.shader = Gradient.radial(Offset.zero, w * 1.8, [
        const Color(0xFFFFFFFF).withOpacity(0.9 * a),
        const Color(0xFFE8F0FF).withOpacity(0.35 * a),
        const Color(0x00E8F0FF),
      ], [
        0,
        0.3,
        1
      ]);
      canvas.drawCircle(Offset.zero, w * 1.8, glow);
      canvas.restore();
    }
  }

  /// 火車燈：依演出截圖的亮度分布——中心一圈平坦的淡黃綠白光，
  /// 往外平滑衰減成橄欖色的暈光；下方有往客席散開的細微光芒（霧中的光束），
  /// 上緣帶一點綠色的鏡頭光暈。
  void _trainLight(Canvas canvas, double k) {
    if (k <= 0) return;
    const c = Offset(400, 179);
    // 強光一陣一陣湧出：基本亮度不變，只在其上週期性增強（不會變暗）
    final surge = pow(0.5 + 0.5 * sin(sceneTime * 2 * pi / 1.8), 3).toDouble();
    // 往下散開的細微光芒
    final rnd = Random(9);
    final ray = Paint()
      ..blendMode = BlendMode.plus
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    for (int i = 0; i < 30; i++) {
      final a = (rnd.nextDouble() * 2 - 1) * 1.15; // 以正下方為中心左右散開
      final len = 220 + rnd.nextDouble() * 140;
      final w = 0.025 + rnd.nextDouble() * 0.05;
      final end1 = c + Offset(sin(a - w), cos(a - w)) * len;
      final end2 = c + Offset(sin(a + w), cos(a + w)) * len;
      ray.shader = Gradient.linear(c, c + Offset(sin(a), cos(a)) * len, [
        const Color(0xFFB4C0C8).withOpacity(
            ((0.05 + rnd.nextDouble() * 0.05) * (1 + 0.7 * surge)).clamp(0, 1) *
                k),
        const Color(0x00B4C0C8),
      ]);
      canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy)
            ..lineTo(end1.dx, end1.dy)
            ..lineTo(end2.dx, end2.dy)
            ..close(),
          ray);
    }
    // 主體光暈：中心平坦、往外平滑衰減
    final glowR = 160 * (1 + 0.22 * surge);
    final g = 1 + 0.3 * surge;
    canvas.drawCircle(
        c,
        glowR,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = Gradient.radial(c, glowR, [
            const Color(0xFFEBF1D6).withOpacity(0.95 * k),
            const Color(0xFFEBF1D6).withOpacity(0.92 * k),
            const Color(0xFFE0E2CC).withOpacity((0.70 * g).clamp(0, 1) * k),
            const Color(0xFFC8C2A0).withOpacity(0.48 * g * k),
            const Color(0xFFA8A480).withOpacity(0.30 * g * k),
            const Color(0xFF7C8058).withOpacity(0.16 * g * k),
            const Color(0xFF4C5A40).withOpacity(0.07 * g * k),
            const Color(0x00304030),
          ], [
            0,
            0.06,
            0.12,
            0.2,
            0.3,
            0.46,
            0.7,
            1
          ]));
    // 上緣淡淡的綠色鏡頭光暈
    canvas.drawArc(
        Rect.fromCircle(center: c - const Offset(0, 5), radius: 17),
        pi * 1.12,
        pi * 0.76,
        false,
        Paint()
          ..blendMode = BlendMode.plus
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2)
          ..color = const Color(0xFF7CD060).withOpacity(0.18 * k));
  }

  static double _smoothStep(double t) {
    final v = t.clamp(0.0, 1.0);
    return v * v * (3 - 2 * v);
  }

  // 第五幕：頂端固定的七彩燈束不停擺動＋彩色燈串
  // 小東京彩色搖頭燈：上下兩排、高低位置不同（參考演出截圖）
  static const List<(Offset, Color)> _tokyoHeads = [
    // 上排（貼近畫面上緣 y=135）
    (Offset(55, 138), Color(0xFF3B6BFF)), (Offset(150, 136), Color(0xFF3BFF7A)),
    (Offset(232, 139), Color(0xFFB04BFF)),
    (Offset(318, 136), Color(0xFF4B8BFF)),
    (Offset(482, 136), Color(0xFFFF3BD2)),
    (Offset(566, 139), Color(0xFFFF4A3B)),
    (Offset(652, 136), Color(0xFF3BE3FF)),
    (Offset(748, 138), Color(0xFF6B5BFF)),
    // 下排（略低一點）
    (Offset(100, 148), Color(0xFFFF3BD2)),
    (Offset(192, 154), Color(0xFFFF4A3B)),
    (Offset(272, 146), Color(0xFF3BE3FF)),
    (Offset(528, 146), Color(0xFF3B6BFF)),
    (Offset(606, 154), Color(0xFF9B5BFF)),
    (Offset(694, 148), Color(0xFFFF8A2A)),
    (Offset(770, 152), Color(0xFF3BFF7A)),
  ];

  /// 招牌降到定位時全部直接出現（起始方向每輪隨機），定格 0.8 秒後才開始擺盪；
  /// 擺動時同時改變濃淡與粗細：轉向客席時較清楚，做出立體感。
  void _tokyoBeams(Canvas canvas) {
    if (beamFade <= 0) return;
    final rnd = Random(round);
    final swing = max(0.0, beamTime - Level_2024_0._tokyoBeamRamp - 0.8);
    for (final (src, color) in _tokyoHeads) {
      // 往下照，起始方向各自隨機（偏左／中／右）；每盞的擺動相位、方向、速度也各自隨機，
      // 不會整齊同步。擺幅依起始方向限制，整個過程不超過 45 度（π/4）。
      const maxAngle = pi / 4;
      final base = (rnd.nextDouble() * 2 - 1) * 0.55;
      final amp =
          (maxAngle - base.abs()) / 2 * (0.55 + rnd.nextDouble() * 0.45);
      final speed = (0.35 + rnd.nextDouble() * 0.8) * (rnd.nextBool() ? 1 : -1);
      final phase = rnd.nextDouble() * 2 * pi;
      final depthSpeed = 0.6 + rnd.nextDouble() * 0.6;
      final depthPhase = rnd.nextDouble() * 2 * pi;
      // 定格結束時從 base 接續（減去起始相位的值），避免角度跳動
      final angle = base + amp * (sin(speed * swing + phase) - sin(phase));
      // 0＝朝舞台內、1＝朝客席
      final depth = 0.5 + 0.5 * sin(depthSpeed * swing + depthPhase);
      final length = 420 - 70 * depth; // 朝客席時透視較短
      final end = src + Offset(sin(angle), cos(angle)) * length;
      _beam(canvas, src, end,
          topWidth: 4 + 2 * depth,
          bottomWidth: 36 + 22 * depth,
          color: color,
          alpha: 0.16 + 0.30 * depth,
          endAlpha: 0.02 + 0.06 * depth,
          strength: beamFade);
      _fixture(canvas, src, color, 2.4, 0.6 + 0.4 * depth, beamFade);
    }
  }

  /// 小東京聖誕燈串：開場就亮著、跟招牌一起降下；結尾隨燈光暗掉後再一起升上去。
  /// 畫在換場暗場之上（由 [StageDim] 呼叫），開場一片暗時燈串依然亮著。
  void paintTokyoBulbs(Canvas canvas) {
    if (!enable || scene != 4 || bulbFade <= 0) return;
    // 聖誕燈串：照演出截圖的佈置——左右各兩條垂墜（上方較平、下方垂得較深），
    // 再加一條從招牌左下方垂到招牌底下、往右上拉起的大弧線。燈泡以暖橘為主。
    const bulbColors = [
      Color(0xFFFFA040),
      Color(0xFFFF4A3B),
      Color(0xFFFFC060),
      Color(0xFF4BE07A),
      Color(0xFFFFA040),
      Color(0xFFFF5AC8),
      Color(0xFFFFD070),
      Color(0xFFFF7A2A),
    ];
    final bulb = Paint()..blendMode = BlendMode.plus;
    final halo = Paint()..blendMode = BlendMode.plus;
    void string(Offset a, Offset b, double sag, int phase) {
      final n = max(6, ((b - a).distance / 13).round());
      for (int k = 0; k <= n; k++) {
        final t = k / n;
        final p = Offset.lerp(a, b, t)! + Offset(0, sin(t * pi) * sag);
        final c = bulbColors[(k + phase) % bulbColors.length];
        final tw = 0.6 + 0.4 * sin(time * 3 + k * 1.3 + phase);
        halo.color = c.withOpacity(0.22 * tw * bulbFade);
        canvas.drawCircle(p, 2.8, halo);
        bulb.color = c.withOpacity(tw * bulbFade);
        canvas.drawCircle(p, 1.4, bulb);
      }
    }

    // 燈串與招牌一起等速降下／升起（座標為招牌就定位時的位置）
    final drop = Offset(0, propPosition.y - signY);
    string(const Offset(62, 172) + drop, const Offset(312, 182) + drop, 18, 0);
    string(const Offset(46, 192) + drop, const Offset(292, 176) + drop, 50, 3);
    string(const Offset(316, 212) + drop, const Offset(506, 190) + drop, 52, 5);
    string(const Offset(488, 182) + drop, const Offset(772, 176) + drop, 16, 2);
    string(const Offset(506, 190) + drop, const Offset(752, 168) + drop, 36, 6);
  }

  void _littleTokyo(Canvas canvas) {
    if (floorPass) return;
    // 淡淡的暖色鋪光（在招牌後面，不染到招牌），營造歡樂氣氛
    const screen = Rect.fromLTWH(0, 0, 800, 533);
    canvas.saveLayer(screen, Paint()..blendMode = BlendMode.plus);
    _wash(canvas, screen, const Color(0xFFFFB070), 0.07,
        const Color(0xFFFF9A50), 0.09);
    final sg = sign;
    if (sg != null) {
      canvas.save();
      canvas.translate(sg.position.x, sg.position.y);
      sg.sprite?.render(canvas,
          size: sg.size, overridePaint: Paint()..blendMode = BlendMode.dstOut);
      canvas.restore();
    }
    canvas.restore();
    // 招牌受正面光照亮
    _pool(canvas, Offset(400, propPosition.y + 318), 250, 110,
        const Color(0xFFFFD9A0), 0.42);
    // 上方成組的暖白色 PAR 燈
    for (final gx in [70.0, 250.0, 550.0, 730.0]) {
      for (int k = -1; k <= 1; k++) {
        final p = Offset(gx + k * 18, _tokyoRigY + 6);
        _beam(canvas, p, Offset(p.dx + k * 8, 330),
            topWidth: 4,
            bottomWidth: 22,
            color: const Color(0xFFFFE8B0),
            alpha: 0.22,
            endAlpha: 0);
        _fixture(canvas, p, const Color(0xFFFFF3D0), 3, 1);
      }
    }
    _tokyoBeams(canvas);
  }

  // ---------------------------------------------------------------- 繪圖工具
  /// 柵欄後方的藍燈：燈本身只從縫隙露出；錐形光柱往客席斜下方照
  /// （粗細約為中央白光的兩倍），被柵欄擋住的部分只在地板上形成影子線條。
  void _slatBacklight(Canvas canvas, Offset s, Color color) {
    final side = s.dx < 400 ? -1.0 : 1.0; // 往舞台兩翼稍微外斜
    final land = Offset(s.dx + side * 55, 478); // 光柱落在地板上的位置
    const topWidth = 20.0, bottomWidth = 150.0;
    final screen = const Rect.fromLTWH(0, 0, 800, 533);

    if (floorPass) {
      _slatFloor(canvas, s, color, land, bottomWidth);
      return;
    }
    // 燈具光暈（被柵欄遮住，只從柵欄縫隙透出）
    canvas.save();
    canvas.clipPath(_openingsPath);
    canvas.drawCircle(
        s,
        95,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = Gradient.radial(s, 95, [
            color.withOpacity(0.45 * fade),
            color.withOpacity(0.12 * fade),
            color.withOpacity(0),
          ], [
            0,
            0.45,
            1
          ]));
    canvas.restore();
    canvas.drawCircle(
        s,
        16,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = Gradient.radial(s, 16, [
            const Color(0xFF9FB4FF).withOpacity(0.55 * fade),
            const Color(0x009FB4FF),
          ]));

    // 光柱：靠近燈的那段在柵欄後方（只從縫隙看得到），穿出柵欄後才是完整的光柱
    final mid = s.dy + (land.dy - s.dy) * 0.45;
    void beamPart(bool behind) {
      canvas.saveLayer(screen, Paint());
      if (behind) canvas.clipPath(_allOpeningsPath);
      _beam(canvas, s, land,
          topWidth: topWidth,
          bottomWidth: bottomWidth,
          color: color,
          alpha: 0.40,
          endAlpha: 0.20);
      canvas.drawRect(
          screen,
          Paint()
            ..blendMode = BlendMode.dstIn
            ..shader = Gradient.linear(Offset(0, s.dy), Offset(0, mid), [
              Color(behind ? 0xFFFFFFFF : 0x00FFFFFF),
              Color(behind ? 0x00FFFFFF : 0xFFFFFFFF),
            ]));
      canvas.restore();
    }

    beamPart(true);
    beamPart(false);
  }

  /// 柵欄後方藍燈落在地板上的光斑與柵欄影子：只畫在舞台地板上，以光柱落點為中心
  void _slatFloor(
      Canvas canvas, Offset s, Color color, Offset land, double bottomWidth) {
    const slatY = SlatWalls.bottom;
    const floorTop = 452.0; // 舞台地板（階梯前方）
    const floorBottom = 533.0;
    final floor = Rect.fromLTRB(0, floorTop, 800, floorBottom);
    canvas.save();
    canvas.clipRect(floor);
    canvas.saveLayer(floor, Paint()..blendMode = BlendMode.plus);
    final lit = Paint()..color = color.withOpacity(0.70 * fade);
    // 縫隙投在地板上的亮紋：從柵欄底部往客席方向、以燈為中心放射斜出
    double slant(double x, double y) =>
        x + (x - s.dx) * (y - slatY) / (floorBottom - slatY) * 0.9;
    for (final o in SlatWalls.openings) {
      if (o[1] < land.dx - bottomWidth || o[0] > land.dx + bottomWidth) {
        continue;
      }
      canvas.drawPath(
          Path()
            ..moveTo(o[0], slatY)
            ..lineTo(o[1], slatY)
            ..lineTo(slant(o[1], floorBottom), floorBottom)
            ..lineTo(slant(o[0], floorBottom), floorBottom)
            ..close(),
          lit);
    }
    // 只留光柱照到的橢圓範圍，邊緣柔和
    final rx = bottomWidth * 0.75;
    const ry = 26.0;
    canvas.save();
    canvas.translate(land.dx, land.dy);
    canvas.scale(1, ry / rx);
    canvas.drawRect(
        Rect.fromCircle(center: Offset.zero, radius: 2000),
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = Gradient.radial(Offset.zero, rx, [
            const Color(0xFFFFFFFF),
            const Color(0x99FFFFFF),
            const Color(0x00FFFFFF),
          ], [
            0,
            0.55,
            1
          ]));
    canvas.restore();
    canvas.restore();
    canvas.restore();
  }

  void _beam(Canvas canvas, Offset src, Offset dst,
      {required double topWidth,
      required double bottomWidth,
      required Color color,
      required double alpha,
      required double endAlpha,
      double? strength}) {
    final k = strength ?? fade;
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
      ..shader = Gradient.linear(src, dst, [
        color.withOpacity(a * k),
        color.withOpacity(b * k),
      ]);
    // 外層柔光（較寬、較淡、模糊）＋內層光束，邊緣自然暈開
    canvas.drawPath(cone(topWidth * 1.6, bottomWidth * 1.4),
        paint(alpha * 0.35, endAlpha * 0.35, 3 + bottomWidth * 0.12));
    canvas.drawPath(
        cone(topWidth, bottomWidth), paint(alpha * 0.75, endAlpha * 0.75, 2.5));
  }

  void _pool(Canvas canvas, Offset center, double w, double h, Color color,
      double alpha) {
    final paint = Paint()
      ..blendMode = BlendMode.plus
      ..shader = Gradient.radial(center, w / 2, [
        color.withOpacity(alpha * fade),
        color.withOpacity(0),
      ]);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(1, h / w);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawCircle(center, w / 2, paint);
    canvas.restore();
  }

  void _wash(Canvas canvas, Rect rect, Color top, double topAlpha, Color bottom,
      double bottomAlpha) {
    final paint = Paint()
      ..blendMode = BlendMode.plus
      ..shader = Gradient.linear(rect.topCenter, rect.bottomCenter, [
        top.withOpacity(topAlpha * fade),
        bottom.withOpacity(bottomAlpha * fade),
      ]);
    canvas.drawRect(rect, paint);
  }

  void _fixture(Canvas canvas, Offset p, Color color, double r, double alpha,
      [double? strength]) {
    final k = strength ?? fade;
    final glow = Paint()
      ..blendMode = BlendMode.plus
      ..color = color.withOpacity(0.5 * alpha * k)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.drawCircle(p, r * 2, glow);
    canvas.drawCircle(p, r, Paint()..color = color.withOpacity(alpha * k));
  }
}

/// 左右兩側的黑色柵欄（直條＋縫隙），以 Canvas 繪製。
/// 黑色布幕：幻景酒店開場從正中央切開往兩側打開，竹林結束後再合上。
/// 布幕是佈景（不是燈光），關閉燈光效果時仍會開合。
class StageCurtain extends PositionComponent {
  double open = 1; // 0＝全關，1＝完全打開（移出畫面）

  static const double _bottom = SlatWalls.bottom;
  final Paint _cloth = Paint()..color = const Color(0xFF09090B);

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (open >= 1) return;
    final shift = 400 * open;
    for (final side in [-1.0, 1.0]) {
      // 左半塊 [−shift, 400−shift]，右半塊 [400+shift, 800+shift]
      // 兩塊在中央各多 1px 重疊，合上時中央不留縫隙
      final left = side < 0 ? -shift - 1 : 399 + shift;
      final rect = Rect.fromLTWH(left, 0, 402, _bottom);
      canvas.drawRect(rect, _cloth); // 純黑布幕，不畫皺褶條紋
    }
  }
}

/// 照在地板上的光，放在角色後面一層（實際繪製由 [YakaiSuiteLights.renderFloor] 負責）。
class FloorLights extends PositionComponent {
  final YakaiSuiteLights lights;
  FloorLights(this.lights);

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    lights.renderFloor(canvas);
  }
}

/// 換場暗場：燈光淡出時整個畫面（含角色）一起變暗，淡入時再亮回來。
/// 關閉燈光效果時不顯示。
class StageDim extends PositionComponent {
  bool enable = true;
  double fade = 1;
  YakaiSuiteLights? lights; // 小東京聖誕燈串畫在暗場之上

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (enable && fade < 1) {
      canvas.drawRect(const Rect.fromLTWH(0, 0, 800, 533),
          Paint()..color = Color.fromRGBO(5, 6, 10, 0.73 * (1 - fade)));
    }
    lights?.paintTokyoBulbs(canvas);
  }
}

class SlatWalls extends PositionComponent {
  static const double bottom = 446;
  static const List<List<double>> ranges = [
    [0, 284],
    [516, 800],
  ];

  /// 每根柵欄的位置（燈光也用來計算縫隙）
  static final List<Rect> bars = _makeBars();

  /// 柵欄之間可以透光的區間（含中央留空），[左, 右]
  static final List<List<double>> openings = () {
    final list = <List<double>>[];
    double x = 0;
    for (final b in bars) {
      if (b.left > x) list.add([x, b.left]);
      x = max(x, b.right);
    }
    if (x < 800) list.add([x, 800]);
    return list;
  }();

  static List<Rect> _makeBars() {
    final list = <Rect>[];
    final rnd = Random(7);
    for (final r in ranges) {
      double x = r[0];
      while (x < r[1]) {
        final w = 6 + rnd.nextDouble() * 3;
        list.add(Rect.fromLTWH(x, 0, min(w, r[1] - x), bottom));
        x += w + 3 + rnd.nextDouble() * 1.5;
      }
    }
    return list;
  }

  final Paint _bar = Paint()..color = const Color(0xFF151518);
  final Paint _barAlt = Paint()..color = const Color(0xFF1B1B1F);
  final Paint _edge = Paint()..color = const Color(0xFF2A2A30);

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    for (int i = 0; i < bars.length; i++) {
      final b = bars[i];
      canvas.drawRect(b, i.isEven ? _bar : _barAlt);
      canvas.drawRect(Rect.fromLTWH(b.left, 0, 1, bottom), _edge);
    }
  }
}

class _Star {
  final double x, y, r, speed, phase;
  final Color color;
  _Star(this.x, this.y, this.r, this.speed, this.phase, this.color);

  static List<_Star> generate(int n) {
    final rnd = Random(2024);
    return List.generate(n, (_) {
      final green = rnd.nextBool();
      return _Star(
        rnd.nextDouble() * 800,
        rnd.nextDouble() * 330,
        0.5 + rnd.nextDouble() * 0.9,
        1 + rnd.nextDouble() * 3,
        rnd.nextDouble() * pi * 2,
        green ? const Color(0xFF9DFFB4) : const Color(0xFFFFE680),
      );
    });
  }
}

class _Orb {
  final double x, y, size, delay;
  _Orb(this.x, this.y, this.size, this.delay);

  /// 小光點密集地散布在整排舞台地板上：完全隨機的位置，
  /// 但每點放下前檢查與其他點的距離（地板透視壓扁，縱向距離放大計算），不會重疊
  static List<_Orb> generate() {
    final rnd = Random(33);
    final list = <_Orb>[];
    const minDist = 18.0;
    for (int tries = 0; tries < 6000 && list.length < 160; tries++) {
      final x = 6 + rnd.nextDouble() * 788;
      final y = 453 + rnd.nextDouble() * 27;
      final ok = list.every((o) {
        final dx = o.x - x, dy = (o.y - y) * 3;
        return dx * dx + dy * dy >= minDist * minDist;
      });
      if (ok) {
        list.add(
            _Orb(x, y, 1.1 + rnd.nextDouble() * 0.8, rnd.nextDouble() * 1.4));
      }
    }
    return list;
  }
}

class _Blot {
  final Offset center;
  final double w, h;
  final bool white;
  _Blot(this.center, this.w, this.h, this.white);

  /// 整片地板鋪滿斑紋：不是藍斑就是白斑（約三分之一白）
  static List<_Blot> generate() {
    final rnd = Random(14);
    final list = <_Blot>[];
    for (double y = 452; y <= 484; y += 5) {
      for (double x = -6 + rnd.nextDouble() * 10; x < 810; x += 18) {
        list.add(_Blot(
            Offset(x + rnd.nextDouble() * 6, y + (rnd.nextDouble() * 2 - 1)),
            22 + rnd.nextDouble() * 12,
            5 + rnd.nextDouble() * 3,
            rnd.nextDouble() < 0.34));
      }
    }
    return list;
  }
}
