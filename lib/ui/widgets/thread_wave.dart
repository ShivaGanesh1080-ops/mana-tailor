import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A thread that moves with the voice, pulled along by a needle. It only
/// runs while [active], so an idle screen draws nothing.
class ThreadWave extends StatefulWidget {
  const ThreadWave({super.key, required this.level, required this.active});

  final ValueListenable<double> level;
  final bool active;

  @override
  State<ThreadWave> createState() => _ThreadWaveState();
}

class _ThreadWaveState extends State<ThreadWave>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..addListener(_ease);
  final _shown = ValueNotifier<double>(0);

  void _ease() {
    _shown.value += (widget.level.value - _shown.value) * .18;
  }

  void _sync() {
    final run = widget.active && !MediaQuery.disableAnimationsOf(context);
    if (run && !_clock.isAnimating) {
      _clock.repeat();
    } else if (!run && _clock.isAnimating) {
      _clock.stop();
      _shown.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ThreadWave old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _clock.dispose();
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // With reduced motion the thread still answers the voice, but does not
    // travel across the screen.
    final still = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: CustomPaint(
        painter: _WavePainter(
          _clock,
          still ? widget.level : _shown,
          active: widget.active,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.clock, this.level, {required this.active})
    : super(repaint: Listenable.merge([clock, level]));

  final Animation<double> clock;
  final ValueListenable<double> level;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    final end = size.width - 30;
    final height = active ? middle * (.12 + .78 * level.value) : 1.5;
    final phase = clock.value * 2 * math.pi;
    double y(double x) {
      final t = x / end;
      final envelope = math.sin(math.pi * t.clamp(0, 1));
      return middle +
          envelope *
              height *
              (math.sin(t * 13 - phase * 2) * .65 +
                  math.sin(t * 23 - phase * 3) * .35);
    }

    final path = Path()..moveTo(0, y(0));
    for (var x = 5.0; x <= end; x += 5) {
      path.lineTo(x, y(x));
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(
        path.shift(const Offset(0, 2)),
        paint
          ..color = const Color(0x334B0A1F)
          ..strokeWidth = 5,
      )
      ..drawPath(
        path,
        paint
          ..color = active ? AppColors.maroon : const Color(0xFFB98A86)
          ..strokeWidth = 5,
      )
      ..drawPath(
        path.shift(const Offset(0, -1)),
        paint
          ..color = const Color(0x66FFFFFF)
          ..strokeWidth = 1.3,
      );
    // The needle.
    final needle = Path()
      ..moveTo(end - 2, middle - 3)
      ..lineTo(end + 10, middle - 3)
      ..lineTo(size.width, middle)
      ..lineTo(end + 10, middle + 3)
      ..lineTo(end - 2, middle + 3)
      ..close();
    canvas
      ..drawPath(needle, Paint()..color = const Color(0xFF8D8F96))
      ..drawCircle(
        Offset(end + 3, middle),
        1.4,
        Paint()..color = AppColors.ivory,
      );
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.active != active || old.level != level;
}
