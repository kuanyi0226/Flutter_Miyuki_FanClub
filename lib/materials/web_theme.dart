import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

const yukiWebBackground = Color(0xff10121a);
const yukiWebSurface = Color(0xff1a1d28);
const yukiWebSurfaceHigh = Color(0xff232735);
const yukiWebBorder = Color(0xff343949);
const yukiWebAccent = Color(0xffe4b7df);
const yukiWebMuted = Color(0xffaeb4c5);

/// 網頁版的中日文字型（main.dart 開站時載入）。沒有沿用主題文字樣式的地方要自己加上，
/// 否則 Flutter 會改用「遇到新字才下載」的備用字型：先出現方框，捲動也會停頓。
/// Roboto 是 Flutter 自己會載入的英數字型，iPhone／Mac 上要寫出來才會先用它。
const yukiWebFonts = ['Roboto', 'YukiSans', 'YukiSansExtra'];

// 換頁只做短暫淡入淡出：比預設的縮放／滑動輕，開新頁不會瞬間切換，返回也不會停頓一下才消失。
class _WebFadePageTransitionsBuilder extends PageTransitionsBuilder {
  const _WebFadePageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 200);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 150);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(opacity: animation, child: child);
  }
}

ThemeData buildYukiDarkTheme() {
  if (!kIsWeb) {
    return ThemeData(brightness: Brightness.dark);
  }

  final scheme =
      ColorScheme.fromSeed(
        seedColor: yukiWebAccent,
        brightness: Brightness.dark,
        surface: yukiWebSurface,
      ).copyWith(
        primary: yukiWebAccent,
        onPrimary: const Color(0xff241822),
        secondary: const Color(0xffa8c8f0),
        surface: yukiWebSurface,
        onSurface: const Color(0xfff3eef5),
        outline: yukiWebBorder,
        outlineVariant: const Color(0xff292d3a),
      );

  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: yukiWebBackground,
    fontFamilyFallback: yukiWebFonts,
  );

  return base.copyWith(
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _WebFadePageTransitionsBuilder(),
        TargetPlatform.iOS: _WebFadePageTransitionsBuilder(),
        TargetPlatform.macOS: _WebFadePageTransitionsBuilder(),
        TargetPlatform.windows: _WebFadePageTransitionsBuilder(),
        TargetPlatform.linux: _WebFadePageTransitionsBuilder(),
        TargetPlatform.fuchsia: _WebFadePageTransitionsBuilder(),
      },
    ),
    textTheme: base.textTheme.copyWith(
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.55),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.5),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: yukiWebBackground,
      foregroundColor: Color(0xfff3eef5),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: 68,
      titleTextStyle: TextStyle(
        color: Color(0xfff3eef5),
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
        fontFamilyFallback: yukiWebFonts,
      ),
      iconTheme: IconThemeData(color: yukiWebAccent),
    ),
    cardTheme: CardThemeData(
      color: yukiWebSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: yukiWebBorder),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: yukiWebBorder,
      thickness: 1,
      space: 1,
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: yukiWebAccent,
      textColor: Color(0xfff3eef5),
      contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: yukiWebSurfaceHigh,
      hintStyle: const TextStyle(color: yukiWebMuted),
      labelStyle: const TextStyle(color: yukiWebMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: yukiWebBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: yukiWebAccent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.error),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: yukiWebAccent,
        foregroundColor: const Color(0xff241822),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontFamilyFallback: yukiWebFonts,
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: yukiWebSurfaceHigh,
        foregroundColor: yukiWebAccent,
        elevation: 0,
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: yukiWebBorder),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: yukiWebAccent,
        minimumSize: const Size(0, 46),
        side: const BorderSide(color: yukiWebBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: yukiWebAccent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: yukiWebAccent,
      unselectedLabelColor: yukiWebMuted,
      indicatorColor: yukiWebAccent,
      dividerColor: yukiWebBorder,
      indicatorSize: TabBarIndicatorSize.label,
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: yukiWebSurface,
      surfaceTintColor: Colors.transparent,
      width: 340,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(22)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: yukiWebSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: yukiWebBorder),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: yukiWebSurfaceHigh,
      contentTextStyle: const TextStyle(
        color: Color(0xfff3eef5),
        fontFamilyFallback: yukiWebFonts,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: yukiWebAccent,
    ),
  );
}

DeviceGestureSettings mobileWebGestureSettings(DeviceGestureSettings settings, TargetPlatform platform) {
  const mobileSlop = 9.0;
  if ((platform == TargetPlatform.iOS || platform == TargetPlatform.android) &&
      (settings.touchSlop ?? kTouchSlop) > mobileSlop) {
    return const DeviceGestureSettings(touchSlop: mobileSlop);
  }
  return settings;
}

class YukiScrollBehavior extends MaterialScrollBehavior {
  const YukiScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    if (kIsWeb) return const ClampingScrollPhysics();
    return super.getScrollPhysics(context);
  }
}

/// 觸控板與滾輪事件的間隔和螢幕更新不一致，直接套用會有的格不動、有的格動兩倍，看起來一頓一頓。
/// 這裡先記下每個事件的時間與累計位移，每次更新畫面時再取那個時間點的位置，讓每一格移動平均。
class YukiWebBinding extends WidgetsFlutterBinding {
  // 取樣要比現在晚一點才等得到下一個事件，依事件實際晚到的程度在 16～40ms 之間調整
  double _delay = 20;
  final _track = <(double, double)>[]; // (事件時間 ms, 累計位移)
  PointerScrollEvent? _last;
  double _shown = 0;
  double _frame = 0;
  bool _running = false;

  @override
  void handlePointerEvent(PointerEvent event) {
    // 橫向滑動照原樣處理，才能保留瀏覽器的返回手勢
    if (event is PointerScrollEvent &&
        event.scrollDelta.dy.abs() > event.scrollDelta.dx.abs()) {
      _add(event);
      return;
    }
    if (event is PointerDownEvent) _stop();
    super.handlePointerEvent(event);
  }

  void _add(PointerScrollEvent event) {
    final time = event.timeStamp.inMicroseconds / 1000;
    final dy = event.scrollDelta.dy;
    // 反向時丟掉還沒走完的位移，立刻跟著手指轉向
    if (_track.isNotEmpty && (_track.last.$2 - _shown) * dy < 0) _stop();
    if (_track.isEmpty) {
      _track.add((time - 16, 0));
    } else if (time - _track.last.$1 > 60) {
      _track.add((time - 16, _track.last.$2));
    } else if (_frame > 0) {
      final late = _frame - _track.last.$1;
      _delay = (_delay + (late - _delay).clamp(-.2, 3)).clamp(16, 40);
    }
    _track.add((math.max(time, _track.last.$1 + .1), _track.last.$2 + dy));
    _last = event;
    if (!_running) {
      _running = true;
      _frame = 0;
      scheduleFrameCallback(_tick);
    }
  }

  void _stop() {
    _track.clear();
    _shown = 0;
  }

  void _tick(Duration _) {
    final event = _last;
    if (_track.isEmpty || event == null) {
      _running = false;
      return;
    }
    final now = currentSystemFrameTimeStamp.inMicroseconds / 1000;
    final (end, target) = _track.last;
    final at = now - _delay;
    while (_track.length > 2 && _track[1].$1 <= at) {
      _track.removeAt(0);
    }
    var y = target;
    // 事件時間比畫面時間晚太多表示瀏覽器兩邊的時鐘不同，直接走到定位
    if (end - now < 200 && at < end) {
      final (t0, y0) = _track[0];
      final (t1, y1) = _track[1];
      y = y0 + (y1 - y0) * ((at - t0) / (t1 - t0)).clamp(0, 1);
    }
    // 滑鼠滾輪一次跳一大格，改成滑過去
    if (event.kind != PointerDeviceKind.trackpad) {
      final elapsed = _frame == 0 ? 16.7 : math.min(now - _frame, 50);
      y = _shown + (y - _shown) * (1 - math.exp(-elapsed / 60));
      if ((target - y).abs() < .5) y = target;
    }
    final step = y - _shown;
    _shown = y;
    _frame = now;
    if (step != 0) {
      super.handlePointerEvent(PointerScrollEvent(
        viewId: event.viewId,
        timeStamp: event.timeStamp,
        kind: event.kind,
        device: event.device,
        position: event.position,
        scrollDelta: Offset(0, step),
      ));
    }
    if (y == target && at >= end) {
      _stop();
      _running = false;
    } else {
      scheduleFrameCallback(_tick);
    }
  }
}

Timer? _revealTimer;

/// 把正在輸入的那一行捲到看得見。Flutter 只在引擎回報鍵盤高度時才會自己捲，
/// 網頁版的鍵盤高度是另外量的（webKeyboardInset），所以鍵盤升起後由這裡補上。
void revealFocusedField() {
  _revealTimer?.cancel();
  // 等視窗縮到鍵盤上方（AlertDialog 的動畫 0.1 秒）再捲
  _revealTimer = Timer(const Duration(milliseconds: 150), () {
    final field = FocusManager.instance.primaryFocus?.context
        ?.findAncestorStateOfType<EditableTextState>();
    if (field == null || !field.textEditingValue.selection.isValid) return;
    final caret = field.textEditingValue.selection.extent;
    field.bringIntoView(caret);
    field.renderEditable.showOnScreen(
      rect: field.widget.scrollPadding
          .inflateRect(field.renderEditable.getLocalRectForCaret(caret)),
    );
  });
}
