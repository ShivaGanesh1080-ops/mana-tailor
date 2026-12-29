import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'fabric.dart';
import 'words.dart';

/// A small piece of cloth with one word, to tap or to tick.
class ClothChip extends StatelessWidget {
  const ClothChip({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.icon,
  });
  final String label;
  final VoidCallback? onTap;
  final bool selected;

  /// Shown before the word while not selected.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : AppColors.maroonDark;
    final mark = selected ? Icons.check_circle_rounded : icon;
    return Semantics(
      button: true,
      selected: selected,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: FabricPainter(
            color: selected ? AppColors.peacock : AppColors.cloth,
            thread: selected
                ? const Color(0xFFBFE8E0)
                : const Color(0xFFCDB391),
            radius: 16,
            inset: 5,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: Sizes.touch,
                  minWidth: Sizes.touch,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (mark != null) ...[
                        Icon(mark, size: 26, color: color),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Words(
                          label,
                          style: AppText.label.copyWith(color: color),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
