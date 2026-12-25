import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'fabric.dart';
import 'words.dart';

/// A number with large minus and plus buttons.
class NumberStepper extends StatelessWidget {
  const NumberStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onLess,
    required this.onMore,
  });
  final String label;
  final String value;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  Widget _button(BuildContext context, IconData icon, VoidCallback? onTap) =>
      Semantics(
        button: true,
        label: '$label ${icon == Icons.add_rounded ? '+' : '−'}',
        excludeSemantics: true,
        onTap: onTap,
        child: FabricCard(
          onTap: onTap,
          padding: EdgeInsets.zero,
          color: const Color(0xFFFFEFC9),
          child: SizedBox.square(
            dimension: Sizes.touch + 8,
            child: Icon(icon, size: 40, color: AppColors.maroon),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Words(label, style: AppText.label, textAlign: TextAlign.center),
      const SizedBox(height: 8),
      Row(
        children: [
          _button(context, Icons.remove_rounded, onLess),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: AppText.number.copyWith(fontSize: 52),
                ),
              ),
            ),
          ),
          _button(context, Icons.add_rounded, onMore),
        ],
      ),
    ],
  );
}
