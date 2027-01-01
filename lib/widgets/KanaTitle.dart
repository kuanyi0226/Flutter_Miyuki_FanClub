import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/string_service.dart';

/// 歌名，下方以淺灰小字標讀音。歌名與讀音各一行、一樣寬：
/// 較短的一行拉開字距，太長放不下時縮小字。
class KanaTitle extends StatelessWidget {
  const KanaTitle(this.title, {super.key, this.kana, required this.style});

  final String title;
  final String? kana;
  final TextStyle style;

  static const _kanaSize = 10.0;

  /// SelectableText 會替游標保留的寬度
  static const _caret = 4.0;

  @override
  Widget build(BuildContext context) {
    final kana = this.kana;
    if (kana == null) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: SelectableText(title, style: style, maxLines: 1),
      );
    }
    final name = StringService.withoutKana(title, kana);
    final base = DefaultTextStyle.of(context).style;
    final kanaStyle =
        TextStyle(fontSize: _kanaSize, height: 1.2, color: Colors.grey[400]);

    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    // 把 [text] 拉開到 [width] 要加的字距
    double spacing(String text, double natural, double width) =>
        text.length < 2 ? 0 : math.max(0, width - natural) / (text.length - 1);

    // 字距平分在每個字的兩側，所以整行往左移半個字距，
    // 第一個字與最後一個字才會貼齊兩端。
    Widget line(double width, double gap, Widget child) => Transform.translate(
          offset: Offset(-gap / 2, 0),
          child: SizedBox(width: width + gap + _caret, child: child),
        );

    return LayoutBuilder(builder: (context, constraints) {
      final maxWidth = constraints.maxWidth - _caret;
      var titleStyle = style;
      var titleWidth = measure(name, titleStyle);
      if (titleWidth > maxWidth) {
        titleStyle =
            style.copyWith(fontSize: style.fontSize! * maxWidth / titleWidth);
        titleWidth = maxWidth;
      }
      final kanaWidth = measure(kana, kanaStyle);
      final width = math.min(math.max(titleWidth, kanaWidth), maxWidth);
      final titleGap = spacing(name, titleWidth, width);
      final kanaGap = spacing(kana, kanaWidth, width);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          line(
            width,
            titleGap,
            SelectableText(
              name,
              style: titleStyle.copyWith(letterSpacing: titleGap),
              textAlign: name.length < 2 ? TextAlign.center : null,
              maxLines: 1,
            ),
          ),
          kanaWidth > width
              ? SizedBox(
                  width: width,
                  child: FittedBox(
                    child: Text(kana, style: kanaStyle, maxLines: 1),
                  ),
                )
              : line(
                  width,
                  kanaGap,
                  Text(
                    kana,
                    style: kanaStyle.copyWith(letterSpacing: kanaGap),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                  ),
                ),
        ],
      );
    });
  }
}
