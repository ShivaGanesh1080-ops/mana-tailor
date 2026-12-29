import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import 'fabric.dart';

/// How far an order has come: one sewn-on picture for each part, joined by a
/// seam that is stitched as far as the work is done.
class StitchProgress extends StatelessWidget {
  const StitchProgress({super.key, required this.icons, required this.at});
  final List<IconData> icons;
  final int at;

  static const _disc = 40.0;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.t(T.stepOf(at + 1, icons.length)),
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _Seam(count: icons.length, at: at),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final (i, icon) in icons.indexed)
                Container(
                  width: _disc,
                  height: _disc,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < at
                        ? AppColors.peacock
                        : i == at
                        ? AppColors.maroon
                        : const Color(0xFFEADBC2),
                    border: i == at
                        ? Border.all(color: AppColors.marigold, width: 3)
                        : null,
                  ),
                  child: Icon(
                    i < at ? Icons.check_rounded : icon,
                    size: 24,
                    color: i <= at ? Colors.white : const Color(0xFF7A6455),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Seam extends CustomPainter {
  const _Seam({required this.count, required this.at});
  final int count;
  final int at;

  @override
  void paint(Canvas canvas, Size size) {
    const half = StitchProgress._disc / 2;
    final y = size.height / 2;
    final step = (size.width - half * 2) / (count - 1);
    final here = half + step * at;
    void seam(double from, double to, Color color) {
      if (to <= from) return;
      paintStitches(
        canvas,
        Path()
          ..moveTo(from, y)
          ..lineTo(to, y),
        color: color,
      );
    }

    seam(half, here, AppColors.peacock);
    seam(here, size.width - half, const Color(0xFFD5C3A5));
  }

  @override
  bool shouldRepaint(_Seam old) => old.at != at || old.count != count;
}
