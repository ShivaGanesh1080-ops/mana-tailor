import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Thread that ties itself into a knot when an order is saved.
class KnotAnimation extends StatefulWidget {
  const KnotAnimation({super.key, this.width = 220});
  final double width;

  @override
  State<KnotAnimation> createState() => _KnotAnimationState();
}

class _KnotAnimationState extends State<KnotAnimation>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_progress.isCompleted || _progress.isAnimating) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _progress.value = 1;
    } else {
      _progress.forward();
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _KnotPainter(_progress),
        size: Size(widget.width, widget.width * .5),
      ),
    ),
  );
}

class _KnotPainter extends CustomPainter {
  _KnotPainter(this.progress) : super(repaint: progress);
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 220, size.height / 110);
    // One thread: in from the left, two loops of a bow, out to the right.
    final thread = Path()
      ..moveTo(4, 92)
      ..cubicTo(40, 100, 78, 84, 108, 58)
      ..cubicTo(60, 2, 14, 18, 30, 44)
      ..cubicTo(44, 66, 84, 62, 112, 56)
      ..cubicTo(140, 50, 176, 66, 190, 44)
      ..cubicTo(206, 18, 160, 2, 112, 58)
      ..cubicTo(142, 84, 180, 100, 216, 92);
    final t = Curves.easeInOut.transform(progress.value);
    final drawn = Path();
    for (final m in thread.computeMetrics()) {
      drawn.addPath(m.extractPath(0, m.length * t), Offset.zero);
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(
        drawn.shift(const Offset(0, 3)),
        paint
          ..color = const Color(0x304B0A1F)
          ..strokeWidth = 8,
      )
      ..drawPath(
        drawn,
        paint
          ..color = AppColors.maroon
          ..strokeWidth = 7,
      )
      ..drawPath(
        drawn.shift(const Offset(0, -1.5)),
        paint
          ..color = const Color(0x55FFFFFF)
          ..strokeWidth = 1.6,
      );
    // The knot pulls tight at the end.
    final tight = ((progress.value - .75) / .25).clamp(0.0, 1.0);
    if (tight > 0) {
      canvas
        ..save()
        ..translate(111, 57)
        ..scale(tight);
      final knot = RRect.fromRectAndRadius(
        const Rect.fromLTRB(-15, -13, 15, 13),
        const Radius.circular(9),
      );
      canvas
        ..drawRRect(knot, Paint()..color = AppColors.maroonDark)
        ..drawRRect(
          knot.deflate(4),
          paint
            ..color = AppColors.marigold
            ..strokeWidth = 2.5,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_KnotPainter old) => false;
}
