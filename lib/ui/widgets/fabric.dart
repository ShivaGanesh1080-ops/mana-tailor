import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Cloth and thread are small pictures made once when the app starts. Every
/// card then costs the phone a few copies of them, instead of hundreds of
/// curves to work out again for each frame while scrolling.
abstract final class FabricArt {
  static ui.Image? _weave;
  static ui.Image? _threads;

  static const _weaveSize = 8;
  static const _scale = 6.0; // thread pixels for each unit of thickness
  static const _pad = 2.0;

  /// Stitch length divided by thickness: long for seams, short for drawings.
  static const _ratios = [4.75, 3.5];
  static const _rowHeight = _scale + _pad * 2;

  /// Pictures copied out of the graphics chip stay usable when Android takes
  /// the chip away in the background.
  static Future<void> prepare() async {
    _weave = await _kept(_drawWeave(), _weaveSize, _weaveSize);
    _threads = await _kept(_drawThreads(), _threadsWidth, _threadsHeight);
  }

  static Future<ui.Image> _kept(ui.Picture picture, int w, int h) async {
    final drawn = await picture.toImage(w, h);
    final bytes = await drawn.toByteData();
    drawn.dispose();
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      bytes!.buffer.asUint8List(),
      w,
      h,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    return done.future;
  }

  static ui.Picture _drawWeave() {
    final recorder = ui.PictureRecorder();
    final dark = Paint()..color = const Color(0x12663A1E);
    final light = Paint()..color = const Color(0x40FFFFFF);
    Canvas(recorder)
      ..drawRect(const Rect.fromLTWH(0, 0, 4, 1), dark)
      ..drawRect(const Rect.fromLTWH(4, 4, 4, 1), dark)
      ..drawRect(const Rect.fromLTWH(1, 4, 1, 4), dark)
      ..drawRect(const Rect.fromLTWH(5, 0, 1, 4), dark)
      ..drawRect(const Rect.fromLTWH(0, 1, 4, 1), light)
      ..drawRect(const Rect.fromLTWH(4, 5, 4, 1), light);
    return recorder.endRecording();
  }

  static final int _threadsWidth = (_ratios.first * _scale + _pad * 2).ceil();
  static const int _threadsHeight = 20;

  /// White stitches, one row for each length; colour is added when drawing.
  static ui.Picture _drawThreads() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (final (row, ratio) in _ratios.indexed) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(_pad, row * _rowHeight + _pad, ratio * _scale, _scale),
          const Radius.circular(_scale / 2),
        ),
        Paint()..color = const Color(0xFFFFFFFF),
      );
    }
    return recorder.endRecording();
  }

  static ui.Shader get weave => ui.ImageShader(
    _weave ??= _drawWeave().toImageSync(_weaveSize, _weaveSize),
    TileMode.repeated,
    TileMode.repeated,
    (Matrix4.identity()..scaleByDouble(0.75, 0.75, 1, 1)).storage,
  );

  static ui.Image get threads =>
      _threads ??= _drawThreads().toImageSync(_threadsWidth, _threadsHeight);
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
  final at = <double>[];
  var length = 0.0;
  for (final metric in path.computeMetrics()) {
    final count = (metric.length / (stitch + gap)).round().clamp(1, 4000);
    final step = metric.length / count;
    length = step * stitch / (stitch + gap);
    final sewn = metric.length * progress;
    for (var i = 0; i < count && i * step < sewn; i++) {
      final t = metric.getTangentForOffset(i * step + length / 2);
      if (t == null) continue;
      at.addAll([t.position.dx, t.position.dy, t.vector.dx, t.vector.dy]);
    }
  }
  if (at.isEmpty) return;

  final ratio = length / width + 1; // round ends stick out
  final row =
      (ratio - FabricArt._ratios[0]).abs() <
          (ratio - FabricArt._ratios[1]).abs()
      ? 0
      : 1;
  final top = row * FabricArt._rowHeight;
  final right = FabricArt._ratios[row] * FabricArt._scale + FabricArt._pad * 2;
  final n = at.length ~/ 4;
  final places = Float32List(n * 3 * 4);
  final parts = Float32List(n * 3 * 4);
  final colors = Int32List(n * 3);
  // All shadows first, then all thread, then all shine.
  for (final (layer, (dy, size, argb)) in [
    (1.2, width, 0x40000000),
    (0.0, width, color.toARGB32()),
    (-width * .22, width * .42, 0x66FFFFFF),
  ].indexed) {
    final scale = size / FabricArt._scale;
    const middleY = FabricArt._rowHeight / 2;
    for (var i = 0; i < n; i++) {
      final cos = at[i * 4 + 2] * scale;
      final sin = at[i * 4 + 3] * scale;
      final o = (layer * n + i) * 4;
      places[o] = cos;
      places[o + 1] = sin;
      places[o + 2] = at[i * 4] - cos * right / 2 + sin * middleY;
      places[o + 3] = at[i * 4 + 1] + dy - sin * right / 2 - cos * middleY;
      parts[o] = 0;
      parts[o + 1] = top;
      parts[o + 2] = right;
      parts[o + 3] = top + FabricArt._rowHeight;
      colors[layer * n + i] = argb;
    }
  }
  canvas.drawRawAtlas(
    FabricArt.threads,
    places,
    parts,
    colors,
    BlendMode.modulate,
    null,
    Paint()..filterQuality = FilterQuality.medium,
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
      // Two plain layers instead of a blur, which slow phones draw badly.
      canvas
        ..drawRRect(
          shape.shift(const Offset(0, 4)).inflate(1),
          Paint()..color = const Color(0x124B0A1F),
        )
        ..drawRRect(
          shape.shift(const Offset(0, 2)),
          Paint()..color = const Color(0x1F4B0A1F),
        );
    }
    canvas
      ..drawRRect(shape, Paint()..color = color)
      ..drawRRect(shape, Paint()..shader = FabricArt.weave);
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
