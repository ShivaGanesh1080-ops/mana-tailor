import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'fabric.dart';

/// Large number keys, so the small system keyboard is not needed.
class Keypad extends StatelessWidget {
  const Keypad({
    super.key,
    required this.onDigit,
    required this.onErase,
    required this.eraseLabel,
  });
  final ValueChanged<String> onDigit;
  final VoidCallback onErase;
  final String eraseLabel;

  @override
  Widget build(BuildContext context) {
    Widget key(String digit) => FabricCard(
      onTap: () => onDigit(digit),
      padding: EdgeInsets.zero,
      thread: const Color(0xFFCDB391),
      child: SizedBox(
        height: 68,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(digit, style: AppText.number.copyWith(fontSize: 36)),
          ),
        ),
      ),
    );
    final erase = FabricCard(
      onTap: onErase,
      semanticLabel: eraseLabel,
      padding: EdgeInsets.zero,
      color: const Color(0xFFFFEFC9),
      child: SizedBox(
        height: 68,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  const Icon(
                    Icons.backspace_rounded,
                    size: 30,
                    color: AppColors.maroon,
                  ),
                  const SizedBox(width: 8),
                  Text(eraseLabel, style: AppText.label),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    Widget row(List<(Widget, int)> keys) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          for (final (i, (w, flex)) in keys.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(flex: flex, child: w),
          ],
        ],
      ),
    );
    return Column(
      children: [
        row([(key('1'), 1), (key('2'), 1), (key('3'), 1)]),
        row([(key('4'), 1), (key('5'), 1), (key('6'), 1)]),
        row([(key('7'), 1), (key('8'), 1), (key('9'), 1)]),
        row([(key('0'), 1), (erase, 2)]),
      ],
    );
  }
}
