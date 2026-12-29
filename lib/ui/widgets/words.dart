import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Text that never breaks inside a word. Indian scripts have long words, and
/// with the largest system font one word can be wider than the screen; then
/// the text is made only as much smaller as that word needs.
class Words extends StatelessWidget {
  const Words(this.text, {super.key, this.style, this.textAlign});
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  /// Measuring Telugu letters is slow, so each width is worked out once.
  static final _widths = <(String, double, FontWeight?, String?), double>{};
  static final _spaces = RegExp(r'\s+');

  /// No text on any page gets less room than this.
  static const _alwaysFits = 60.0;

  /// Whether every word of [text] fits [width] at the smallest letters used.
  static bool fits(BuildContext context, String text, double width) {
    final style = DefaultTextStyle.of(context).style
        .merge(AppText.label)
        .copyWith(fontSize: Sizes.body);
    return _widestWord(text, style, 1) <= width * .95;
  }

  static double _widestWord(String text, TextStyle style, double scale) {
    final key = (
      text,
      (style.fontSize ?? Sizes.body) * scale,
      style.fontWeight,
      style.fontFamily,
    );
    final known = _widths[key];
    if (known != null) return known;
    var widest = 0.0;
    for (final word in text.split(_spaces)) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.linear(scale),
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    if (_widths.length > 1500) _widths.clear();
    return _widths[key] = widest;
  }

  @override
  Widget build(BuildContext context) {
    final resolved = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
    final size = resolved.fontSize ?? Sizes.body;
    final scale = scaler.scale(size) / size;
    Widget write(double at) => Text(
      text,
      style: style,
      textAlign: textAlign,
      textScaler: TextScaler.linear(at),
    );
    final widest = _widestWord(text, resolved, scale);
    if (widest <= _alwaysFits) return write(scale);
    return LayoutBuilder(
      builder: (context, box) => write(
        !box.hasBoundedWidth || widest <= box.maxWidth
            ? scale
            : (scale * box.maxWidth * .95 / widest).clamp(
                Sizes.body / size < scale ? Sizes.body / size : scale,
                scale,
              ),
      ),
    );
  }
}
