import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A small woven tile drawn once and repeated by the GPU, so textured cards
/// cost no more than plain ones.
ui.Image? _weaveTile;

ui.Shader _weave() {
  final tile = _weaveTile ??= () {
    const size = 8.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final dark = Paint()..color = const Color(0x12663A1E);
    final light = Paint()..color = const Color(0x40FFFFFF);
    canvas
      ..drawRect(const Rect.fromLTWH(0, 0, 4, 1), dark)
      ..drawRect(const Rect.fromLTWH(4, 4, 4, 1), dark)
      ..drawRect(const Rect.fromLTWH(1, 4, 1, 4), dark)
      ..drawRect(const Rect.fromLTWH(5, 0, 1, 4), dark)
      ..drawRect(const Rect.fromLTWH(0, 1, 4, 1), light)
      ..drawRect(const Rect.fromLTWH(4, 5, 4, 1), light);
    return recorder.endRecording().toImageSync(size.toInt(), size.toInt());
  }();
  return ui.ImageShader(
    tile,
    TileMode.repeated,
    TileMode.repeated,
    (Matrix4.identity()..scaleByDouble(0.75, 0.75, 1, 1)).storage,
  );
}

/// Draws thread stitches along [path]: a soft shadow, the thread, and a
/// highlight so each stitch looks raised. [progress] sews only part of it.
void paintStitches(
  Canvas canvas,
  Path path, {
  required Color color,
  double width = 2.4,
  double stitch = 9,
  double gap = 5,
  double progress = 1,
}) {
  final threads = Path();
  for (final metric in path.computeMetrics()) {
    final end = metric.length * progress;
    final count = (metric.length / (stitch + gap)).round().clamp(1, 4000);
    final step = metric.length / count;
    final length = step * stitch / (stitch + gap);
    for (var d = 0.0; d < end; d += step) {
      threads.addPath(
        metric.extractPath(d, (d + length).clamp(0, end)),
        Offset.zero,
      );
    }
  }
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  canvas
    ..drawPath(
      threads.shift(const Offset(0, 1.2)),
      paint
        ..color = const Color(0x40000000)
        ..strokeWidth = width,
    )
    ..drawPath(threads, paint..color = color)
    ..drawPath(
      threads.shift(Offset(0, -width * .2)),
      paint
        ..color = const Color(0x59FFFFFF)
        ..strokeWidth = width * .3,
    );
}

class FabricPainter extends CustomPainter {
  const FabricPainter({
    required this.color,
    required this.thread,
    this.radius = 20,
    this.inset = 7,
    this.progress = 1,
    this.shadow = true,
  });

  final Color color;
  final Color thread;
  final double radius;
  final double inset;
  final double progress;
  final bool shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    if (shadow) {
      canvas.drawRRect(
        shape.shift(const Offset(0, 3)),
        Paint()
          ..color = const Color(0x2E4B0A1F)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }
    canvas
      ..drawRRect(shape, Paint()..color = color)
      ..drawRRect(shape, Paint()..shader = _weave());
    final seam = shape.deflate(inset);
    if (seam.width > 0 && seam.height > 0) {
      paintStitches(
        canvas,
        Path()..addRRect(seam),
        color: thread,
        progress: progress,
      );
    }
  }

  @override
  bool shouldRepaint(FabricPainter old) =>
      old.color != color ||
      old.thread != thread ||
      old.radius != radius ||
      old.progress != progress;
}

/// A piece of cloth with a stitched edge.
class FabricCard extends StatelessWidget {
  const FabricCard({
    super.key,
    required this.child,
    this.color = AppColors.cloth,
    this.thread = AppColors.marigoldDeep,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final Color color;
  final Color thread;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    Widget content = Padding(padding: padding, child: child);
    if (onTap != null) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Sizes.touch),
            child: content,
          ),
        ),
      );
    }
    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: FabricPainter(color: color, thread: thread),
          child: content,
        ),
      ),
    );
  }
}
