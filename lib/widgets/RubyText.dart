import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// 漢字上方標假名的一段文字（像 Word 的注音標示）。
/// [ruby] 是要標的範圍：從第幾個字到第幾個字、讀音。
class RubyText extends LeafRenderObjectWidget {
  const RubyText(this.text,
      {super.key, required this.ruby, required this.style, this.maxLines});

  /// 假名是漢字的幾倍大；行高也多留這麼多
  static const scale = 0.5;

  final String text;
  final List<(int, int, String)> ruby;
  final TextStyle style;
  final int? maxLines;

  static final _wide = RegExp(r'[0-9０-９\u3400-\u9fff\uf900-\ufaff々〆ヶ]');

  /// 第 [i] 個讀音比漢字寬時，左右各可超出幾個字寬。旁邊緊接漢字時不可超出，
  /// 才不會壓到它；是平假名、空白或行首行尾時可超出半個字，
  /// 隔一個字又有讀音時兩邊各分一半。
  static (double, double) overhang(
      String text, List<(int, int, String)> ruby, int i) {
    final (start, end, _) = ruby[i];
    double side(int next, bool shared) =>
        next >= 0 && next < text.length && _wide.hasMatch(text[next])
            ? 0
            : shared
                ? 0.25
                : 0.5;
    return (
      side(start - 1, i > 0 && ruby[i - 1].$2 >= start - 1),
      side(end, i + 1 < ruby.length && ruby[i + 1].$1 <= end + 1),
    );
  }

  /// 讀音對準漢字中心後還是放不下時，漢字左右各要空出幾個字寬
  static (double, double) gaps(
      String text, List<(int, int, String)> ruby, int i) {
    final (start, end, reading) = ruby[i];
    final (left, right) = overhang(text, ruby, i);
    // 半形數字約半個字寬
    final width = [
      for (var c = start; c < end; c++) text.codeUnitAt(c) < 128 ? 0.55 : 1.0
    ].fold(0.0, (sum, w) => sum + w);
    final over = (reading.length * scale - width) / 2;
    return (
      start == 0 ? 0 : math.max(0, over - left),
      math.max(0, over - right),
    );
  }

  @override
  RenderRubyText createRenderObject(BuildContext context) => RenderRubyText()
    ..update(text, ruby, style, maxLines, MediaQuery.textScalerOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderRubyText renderObject) =>
      renderObject.update(
          text, ruby, style, maxLines, MediaQuery.textScalerOf(context));
}

class RenderRubyText extends RenderBox {
  final _base = TextPainter(textDirection: TextDirection.ltr);
  // 範圍、讀音、詞後面空出的寬度
  final _readings = <(TextSelection, TextPainter, double)>[];
  String _text = '';
  double _size = 0;

  void update(String text, List<(int, int, String)> ruby, TextStyle style,
      int? maxLines, TextScaler scaler) {
    _text = text;
    _size = scaler.scale(style.fontSize!);
    // 行高多留半個字給假名；沒有漢字的行也一樣高，行距才整齊
    final base = style.copyWith(height: (style.height ?? 1.4) + RubyText.scale);
    for (final (_, painter, _) in _readings) {
      painter.dispose();
    }
    _readings.clear();
    // 每個字後面要空出的寬度；字距只會加在字的右邊，左邊的空隙加在前一個字
    final after = List.filled(text.length, 0.0);
    for (final (i, (start, end, _)) in ruby.indexed) {
      final (left, right) = RubyText.gaps(text, ruby, i);
      if (start > 0) after[start - 1] += _size * left;
      after[end - 1] += _size * right;
    }
    for (final (start, end, reading) in ruby) {
      _readings.add((
        TextSelection(baseOffset: start, extentOffset: end),
        TextPainter(
          text: TextSpan(
              text: reading,
              style: style.copyWith(
                  fontSize: style.fontSize! * RubyText.scale,
                  height: 1,
                  letterSpacing: 0)),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        ),
        after[end - 1],
      ));
    }
    final spans = <TextSpan>[];
    var at = 0;
    for (var c = 0; c < text.length; c++) {
      if (after[c] == 0) continue;
      spans
        ..add(TextSpan(text: text.substring(at, c)))
        ..add(TextSpan(
            text: text[c],
            style: TextStyle(
                letterSpacing: (style.letterSpacing ?? 0) + after[c])));
      at = c + 1;
    }
    spans.add(TextSpan(text: text.substring(at)));
    _base
      ..text = TextSpan(style: base, children: spans)
      ..textScaler = scaler
      ..maxLines = maxLines;
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  Size _layout(BoxConstraints constraints) {
    _base.layout(maxWidth: constraints.maxWidth);
    return constraints.constrain(_base.size);
  }

  @override
  void performLayout() {
    size = _layout(constraints);
    // 假名平均分布在整個詞上方：每個假名佔一樣寬
    for (final (range, painter, after) in _readings) {
      final box = _boxOf(range, after);
      final span = painter.text! as TextSpan;
      TextSpan spaced(double spacing) => TextSpan(
          text: span.text, style: span.style!.copyWith(letterSpacing: spacing));
      painter
        ..text = spaced(0)
        ..layout();
      final spare = box == null ? 0.0 : box.width - painter.width;
      if (spare <= 0) continue;
      painter
        ..text = spaced(spare / span.text!.length)
        ..layout();
    }
  }

  /// 一個詞被折成兩行時，標在字比較多的那一行
  /// [after] 是詞後面空出的寬度，不算在詞裡
  Rect? _boxOf(TextSelection range, double after) {
    final boxes = [
      for (final box in _base.getBoxesForSelection(range)) box.toRect()
    ];
    if (boxes.isEmpty) return null;
    final last = boxes.removeLast();
    boxes.add(
        Rect.fromLTRB(last.left, last.top, last.right - after, last.bottom));
    return boxes.reduce((a, b) => b.width > a.width ? b : a);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _layout(constraints);

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _layout(const BoxConstraints()).width;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _layout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  void paint(PaintingContext context, Offset offset) {
    _base.paint(context.canvas, offset);
    final lines = _base.computeLineMetrics();
    for (final (range, painter, after) in _readings) {
      final box = _boxOf(range, after);
      if (box == null) continue;
      final middle = (box.top + box.bottom) / 2;
      var baseline = box.bottom;
      for (final line in lines) {
        if (middle >= line.baseline - line.ascent &&
            middle <= line.baseline + line.descent) baseline = line.baseline;
      }
      // 對準漢字中心；分散排列的字距，引擎在整段文字的左右已各留一半
      final x = box.center.dx - painter.width / 2;
      painter.paint(context.canvas,
          offset + Offset(x, baseline - _size * 0.92 - painter.height));
    }
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..label = _text
      ..textDirection = TextDirection.ltr;
  }

  @override
  void dispose() {
    _base.dispose();
    for (final (_, painter, _) in _readings) {
      painter.dispose();
    }
    super.dispose();
  }
}
