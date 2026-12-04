import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:project5_miyuki/class/Yuki_Sekai/PlayerInfo.dart';
import 'package:project5_miyuki/materials/InitData.dart';
import 'package:project5_miyuki/services/Yuki_Sekai/YukiSekai.dart';
import 'package:project5_miyuki/services/Yuki_Sekai/yuki_sekai_service.dart';

class YukiSekaiPage extends StatefulWidget {
  late final String title;
  final YukiSekai? game; // 測試時可傳入不連線的遊戲；正式使用時為 null
  YukiSekaiPage({required this.title, this.game});

  @override
  State<YukiSekaiPage> createState() => _YukiSekaiPageState(title: title);
}

class _YukiSekaiPageState extends State<YukiSekaiPage> {
  late final String title;
  _YukiSekaiPageState({required this.title});

  late final YukiSekai _game = widget.game ?? YukiSekai();
  bool? _touchLayout; // 手機直式：舞台在上、觸控按鈕在下（進入時決定一次）

  @override
  void initState() {
    Flame.device.fullScreen(); // 維持直式，不切換成橫向
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_touchLayout == null) {
      final size = MediaQuery.sizeOf(context);
      _touchLayout = size.height > size.width;
      _game.showControl = !_touchLayout!; // 直式不顯示搖桿
      _game.zoomedView = _touchLayout!; // 直式畫面放大 20%，左右跟著角色捲動
    }
  }

  // 各地圖鏡頭的長寬比（與 YukiSekaiService.generateCamera 一致）
  double get _viewAspect {
    final v = YukiSekaiService.viewSize(InitData.curr_worldName,
        zoomed: _touchLayout == true);
    return v.x / v.y;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.exit_to_app),
          onPressed: () {
            //Quit Yuki Sekai
            InitData.isInSekai = false;
            Navigator.of(context).popUntil((route) => route.isFirst);
            Flame.device.setPortrait();

            //InitData.yukiSekai = YukiSekai();
            InitData.playersInfo.clear();
            PlayerInfo.deletePlayer(InitData.miyukiUser.uid!);
          },
        ),
        title: Text(title),
        actions: [
          Icon(Icons.light),
          LightSwitch(),
          SizedBox(width: 25),
        ],
      ),
      body: _touchLayout == true
          // 直式：舞台滿寬顯示完整全景，觸控按鈕放在下方空白處，不遮住舞台
          ? SafeArea(
              top: false,
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: _viewAspect,
                        child: GameWidget(game: _game),
                      ),
                    ),
                  ),
                  _TouchControls(game: _game),
                ],
              ),
            )
          : Stack(
              children: [
                GameWidget(game: _game),
              ],
            ),
    );
  }
}

//separate the button in case that setState method rebuild YukiSekai
class LightSwitch extends StatefulWidget {
  const LightSwitch({super.key});

  @override
  State<LightSwitch> createState() => _LightSwitchState();
}

class _LightSwitchState extends State<LightSwitch> {
  @override
  Widget build(BuildContext context) {
    return Switch(
        value: InitData.turnOnEffect,
        onChanged: (val) {
          setState(() {
            InitData.turnOnEffect = !InitData.turnOnEffect;
          });
        });
  }
}

/// 手機直式的單手搖桿：放在下方中央、大拇指自然的位置（不貼底）。
/// 往左右推移動，往上推跳躍（左上、右上＝移動加跳），放開回中。
class _TouchControls extends StatefulWidget {
  final YukiSekai game;
  const _TouchControls({required this.game});

  @override
  State<_TouchControls> createState() => _TouchControlsState();
}

class _TouchControlsState extends State<_TouchControls> {
  static const double _base = 150, _knob = 62;
  static const double _radius = (_base - _knob) / 2;
  Offset _offset = Offset.zero;
  int? _pointer;

  void _move(Offset local) {
    var d = local - const Offset(_base / 2, _base / 2);
    if (d.distance > _radius) d = d / d.distance * _radius;
    setState(() => _offset = d);
    final x = d.dx / _radius, y = d.dy / _radius;
    final move = x > 0.35 ? 1.0 : (x < -0.35 ? -1.0 : 0.0);
    final jump = y < -0.5;
    if (jump && !widget.game.touchJump) HapticFeedback.selectionClick();
    widget.game.touchMovement = move;
    widget.game.touchJump = jump;
  }

  void _release() {
    _pointer = null;
    setState(() => _offset = Offset.zero);
    widget.game.touchMovement = 0;
    widget.game.touchJump = false;
  }

  @override
  void dispose() {
    widget.game.touchMovement = 0;
    widget.game.touchJump = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 96),
      child: Center(
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            if (_pointer != null) return;
            _pointer = e.pointer;
            _move(e.localPosition);
          },
          onPointerMove: (e) {
            if (e.pointer == _pointer) _move(e.localPosition);
          },
          onPointerUp: (e) {
            if (e.pointer == _pointer) _release();
          },
          onPointerCancel: (e) {
            if (e.pointer == _pointer) _release();
          },
          child: SizedBox(
            width: _base,
            height: _base,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.06),
                    border: Border.all(
                        color: Colors.white.withOpacity(0.22), width: 1.5),
                  ),
                ),
                // 上方的跳躍提示
                Positioned(
                  top: 8,
                  child: Icon(Icons.keyboard_arrow_up_rounded,
                      size: 22, color: Colors.white.withOpacity(0.35)),
                ),
                Transform.translate(
                  offset: _offset,
                  child: Container(
                    width: _knob,
                    height: _knob,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white
                          .withOpacity(_pointer == null ? 0.22 : 0.36),
                      border: Border.all(
                          color: Colors.white.withOpacity(0.45), width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
