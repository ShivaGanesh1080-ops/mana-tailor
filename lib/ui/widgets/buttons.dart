import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'fabric.dart';
import 'words.dart';

/// Paints a sewing button: raised rim, sunken middle.
void paintSewingButton(
  Canvas canvas,
  Offset center,
  double radius,
  Color color,
) {
  final rect = Rect.fromCircle(center: center, radius: radius);
  Color shade(double amount) => amount >= 0
      ? Color.lerp(color, Colors.white, amount)!
      : Color.lerp(color, Colors.black, -amount)!;
  canvas
    ..drawCircle(
      center + Offset(0, radius * .07),
      radius * 1.02,
      Paint()..color = const Color(0x1F4B0A1F),
    )
    ..drawCircle(
      center + Offset(0, radius * .035),
      radius,
      Paint()..color = const Color(0x3D4B0A1F),
    )
    ..drawCircle(
      center,
      radius,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [shade(.32), color, shade(-.35)],
        ).createShader(rect),
    )
    ..drawCircle(
      center,
      radius * .8,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [shade(-.28), shade(.06)],
        ).createShader(rect),
    );
}

class _DiscPainter extends CustomPainter {
  const _DiscPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => paintSewingButton(
    canvas,
    size.center(Offset.zero),
    size.width / 2,
    color,
  );

  @override
  bool shouldRepaint(_DiscPainter old) => old.color != color;
}

enum ButtonLook { primary, secondary, secondaryTall, ready, plain }

/// The app's button: a cloth strip closed by a real-looking button that
/// carries the icon. Always an icon and a label, at least 64dp tall.
class TailorButton extends StatelessWidget {
  const TailorButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.look = ButtonLook.secondary,
    this.expand = true,
    this.narrow = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final ButtonLook look;
  final bool expand;

  /// Less room around the icon, for two buttons side by side.
  final bool narrow;

  /// Icon and margins of a narrow button.
  static const narrowExtra = 11.0 * 2 + 40 + 8;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    var (cloth, text, disc, iconColor, thread) = switch (look) {
      ButtonLook.primary => (
        AppColors.maroon,
        Colors.white,
        AppColors.marigold,
        AppColors.maroonDark,
        AppColors.marigold,
      ),
      ButtonLook.ready => (
        AppColors.peacock,
        Colors.white,
        AppColors.marigold,
        AppColors.maroonDark,
        const Color(0xFFBFE8E0),
      ),
      ButtonLook.secondary || ButtonLook.secondaryTall => (
        const Color(0xFFFFEFC9),
        AppColors.maroonDark,
        AppColors.maroon,
        Colors.white,
        AppColors.marigoldDeep,
      ),
      ButtonLook.plain => (
        AppColors.cloth,
        AppColors.maroonDark,
        AppColors.maroon,
        Colors.white,
        const Color(0xFFCDB391),
      ),
    };
    if (!enabled) {
      cloth = const Color(0xFFE6DCCB);
      text = AppColors.inkSoft;
      disc = const Color(0xFFA99A86);
      iconColor = Colors.white;
      thread = const Color(0xFFC2B39D);
    }
    final big = look != ButtonLook.secondary && look != ButtonLook.plain;
    final discSize = narrow ? 40.0 : (big ? 52.0 : 46.0);
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: FabricPainter(color: cloth, thread: thread, inset: 6),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onPressed,
              borderRadius: BorderRadius.circular(20),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: big ? 80 : 68),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: narrow ? 11 : 14,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                    children: [
                      CustomPaint(
                        painter: _DiscPainter(disc),
                        size: Size.square(discSize),
                        child: SizedBox.square(
                          dimension: discSize,
                          child: Icon(icon, color: iconColor, size: 28),
                        ),
                      ),
                      SizedBox(width: narrow ? 8 : 12),
                      Flexible(
                        child: Words(
                          label,
                          style: AppText.label.copyWith(
                            color: text,
                            fontSize: big ? 26 : 22,
                            height: 1.35,
                          ),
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

/// The large sewn-on microphone button.
class MicButton extends StatelessWidget {
  const MicButton({
    super.key,
    required this.size,
    required this.onPressed,
    required this.label,
    this.icon = Icons.mic_rounded,
    this.color = AppColors.maroon,
  });

  final double size;
  final VoidCallback? onPressed;
  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onPressed,
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _MicPainter(color),
        child: Material(
          type: MaterialType.transparency,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: SizedBox.square(
              dimension: size,
              child: Icon(icon, size: size * .46, color: Colors.white),
            ),
          ),
        ),
      ),
    ),
  );
}

class _MicPainter extends CustomPainter {
  const _MicPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    paintSewingButton(canvas, c, r, color);
    // Four holes joined by thread, two on each side of the microphone.
    final hole = Paint()..color = const Color(0xCC26040F);
    final thread = Paint()
      ..color = AppColors.marigold
      ..strokeWidth = r * .07
      ..strokeCap = StrokeCap.round;
    for (final side in const [-1, 1]) {
      Offset at(double angle) =>
          c + Offset(math.cos(angle) * side, math.sin(angle)) * (r * .58);
      final top = at(-.42);
      final bottom = at(.42);
      canvas
        ..drawCircle(top, r * .07, hole)
        ..drawCircle(bottom, r * .07, hole)
        ..drawLine(top, bottom, thread);
    }
  }

  @override
  bool shouldRepaint(_MicPainter old) => old.color != color;
}
