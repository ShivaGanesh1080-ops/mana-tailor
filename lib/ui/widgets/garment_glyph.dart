import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'fabric.dart';

/// A small stitched drawing of a garment, for choosing by picture.
class GarmentGlyph extends StatelessWidget {
  const GarmentGlyph({super.key, required this.code, this.size = 96});
  final String code;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: switch (code) {
      'blouse' || 'punjabi_dress' => RepaintBoundary(
        child: CustomPaint(
          size: Size.square(size),
          painter: _GlyphPainter(dress: code == 'punjabi_dress'),
        ),
      ),
      _ => Icon(Icons.checkroom, size: size, color: AppColors.maroon),
    },
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter({required this.dress});
  final bool dress;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    final shape = dress ? _dress() : _blouse();
    final color = dress ? AppColors.peacock : AppColors.maroon;
    canvas.drawPath(shape, Paint()..color = color);
    paintStitches(
      canvas,
      shape,
      color: AppColors.marigold,
      width: 2,
      stitch: 5,
      gap: 3.5,
    );
    final seam = Paint()
      ..color = const Color(0x66FFFFFF)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    if (dress) {
      canvas
        ..drawLine(const Offset(33, 58), const Offset(29, 78), seam)
        ..drawLine(const Offset(67, 58), const Offset(71, 78), seam);
    } else {
      canvas.drawLine(const Offset(50, 48), const Offset(50, 80), seam);
      for (final y in const [54.0, 63.0, 72.0]) {
        canvas.drawCircle(
          Offset(50, y),
          2,
          Paint()..color = AppColors.marigold,
        );
      }
    }
  }

  Path _blouse() => Path()
    ..moveTo(34, 20)
    ..quadraticBezierTo(38, 48, 50, 48)
    ..quadraticBezierTo(62, 48, 66, 20)
    ..lineTo(78, 24)
    ..lineTo(94, 50)
    ..lineTo(79, 59)
    ..lineTo(72, 48)
    ..lineTo(70, 80)
    ..quadraticBezierTo(50, 86, 30, 80)
    ..lineTo(28, 48)
    ..lineTo(21, 59)
    ..lineTo(6, 50)
    ..lineTo(22, 24)
    ..close();

  Path _dress() => Path()
    ..moveTo(39, 7)
    ..quadraticBezierTo(50, 24, 61, 7)
    ..lineTo(71, 11)
    ..lineTo(86, 40)
    ..lineTo(76, 45)
    ..lineTo(67, 30)
    ..lineTo(66, 42)
    ..lineTo(77, 78)
    ..lineTo(65, 80)
    ..lineTo(64, 95)
    ..lineTo(53, 95)
    ..lineTo(51, 82)
    ..lineTo(49, 82)
    ..lineTo(47, 95)
    ..lineTo(36, 95)
    ..lineTo(35, 80)
    ..lineTo(23, 78)
    ..lineTo(34, 42)
    ..lineTo(33, 30)
    ..lineTo(24, 45)
    ..lineTo(14, 40)
    ..lineTo(29, 11)
    ..close();

  @override
  bool shouldRepaint(_GlyphPainter old) => old.dress != dress;
}
