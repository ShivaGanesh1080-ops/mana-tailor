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

  @override
  Widget build(BuildContext context) {
    final resolved = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
    final size = resolved.fontSize ?? Sizes.body;
    final scale = scaler.scale(size) / size;
    return LayoutBuilder(
      builder: (context, box) {
        var widest = 0.0;
        if (box.hasBoundedWidth) {
          for (final word in text.split(RegExp(r'\s+'))) {
            final painter = TextPainter(
              text: TextSpan(text: word, style: resolved),
              textDirection: TextDirection.ltr,
              textScaler: TextScaler.linear(scale),
            )..layout();
            if (painter.width > widest) widest = painter.width;
            painter.dispose();
          }
        }
        final fits = widest <= box.maxWidth
            ? scale
            : (scale * box.maxWidth * .95 / widest).clamp(
                Sizes.body / size < scale ? Sizes.body / size : scale,
                scale,
              );
        return Text(
          text,
          style: style,
          textAlign: textAlign,
          textScaler: TextScaler.linear(fits),
        );
      },
    );
  }
}
