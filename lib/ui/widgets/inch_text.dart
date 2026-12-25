import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/eighths.dart';
import '../../core/voice/spoken.dart';
import '../theme/app_theme.dart';

/// A measurement with a real stacked fraction: 36½.
class InchText extends StatelessWidget {
  const InchText(
    this.eighths, {
    super.key,
    this.size = Sizes.keyNumber,
    this.color,
  });
  final int eighths;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.maroon;
    final style = AppText.number.copyWith(fontSize: size, color: c);
    final small = style.copyWith(fontSize: size * .55, height: 1.05);
    final f = Eighths.fraction(eighths);
    final whole = Eighths.wholeInches(eighths);
    return Semantics(
      label: Spoken(context.lang).measurement(eighths),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (whole > 0 || f == null) Text('$whole', style: style),
          if (f != null) ...[
            const SizedBox(width: 5),
            IntrinsicWidth(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${f.numerator}',
                    style: small,
                    textAlign: TextAlign.center,
                  ),
                  Container(height: 2.5, color: c),
                  Text(
                    '${f.denominator}',
                    style: small,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
