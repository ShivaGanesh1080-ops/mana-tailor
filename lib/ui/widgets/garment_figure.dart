import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../data/models.dart';
import '../../l10n/msg.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import 'fabric.dart';
import 'inch_text.dart';

enum GarmentView { front, back, pant }

/// Neck and sleeve shapes, by the code stored with the order.
const frontNecks = <String, Msg>{
  'round': T.neckRound,
  'square': T.neckSquare,
  'v': T.neckV,
  'deep': T.neckDeep,
  'boat': T.neckBoat,
  'heart': T.neckHeart,
};
const backNecks = <String, Msg>{
  'round': T.neckRound,
  'square': T.neckSquare,
  'v': T.neckV,
  'deep': T.neckDeep,
  'boat': T.neckBoat,
  'keyhole': T.neckKeyhole,
};
const sleeves = <String, Msg>{
  'none': T.sleeveNone,
  'short': T.sleeveShort,
  'elbow': T.sleeveElbow,
  'full': T.sleeveFull,
};

String usualSleeve(bool dress) => dress ? 'elbow' : 'short';

/// Where one measurement is taken: the line on the drawing and its label.
class _Mark {
  const _Mark(this.from, this.to, this.label, {this.leader});
  final Offset from;
  final Offset to;
  final Offset label;

  /// Where a thin line from the mark reaches a label standing apart.
  final Offset? leader;
}

/// The garment in a space 320 wide. Only a picture of the chosen shapes: it is
/// not drawn to the measurements.
class _Shape {
  _Shape({required this.dress, required this.view, required GarmentStyle style})
    : neck =
          (view == GarmentView.back ? style.neckBack : style.neckFront) ??
          'round',
      sleeve = style.sleeve ?? usualSleeve(dress);

  final bool dress;
  final GarmentView view;
  final String neck;
  final String sleeve;

  static const width = 320.0;
  static const _middle = width / 2;
  static const _shoulder = Offset(92, 76);

  double get height => switch (view) {
    GarmentView.pant => 350,
    _ => dress ? 450 : 336,
  };

  Offset _mirror(Offset p) => Offset(width - p.dx, p.dy);

  (double, double) get _neckSize => switch (neck) {
    'square' => (34, 58),
    'v' => (34, 74),
    'deep' => (32, 90),
    'boat' => (54, 20),
    'heart' => (38, 66),
    'keyhole' => (32, 18),
    _ => (36, 58),
  };

  static const _neckTop = 66.0;

  void _neck(Path p) {
    final (half, depth) = _neckSize;
    const l = _middle, y = _neckTop;
    final bottom = y + depth;
    p.lineTo(l - half, y);
    switch (neck) {
      case 'square':
        p
          ..lineTo(l - half + 4, bottom)
          ..lineTo(l + half - 4, bottom);
      case 'v':
        p.lineTo(l, bottom);
      case 'deep':
        p.cubicTo(l - half, bottom + 14, l + half, bottom + 14, l + half, y);
      case 'heart':
        p
          ..cubicTo(
            l - half - 2,
            bottom - 16,
            l - 24,
            bottom,
            l - 15,
            bottom - 2,
          )
          ..quadraticBezierTo(l - 3, bottom - 4, l, bottom - 14)
          ..quadraticBezierTo(l + 3, bottom - 4, l + 15, bottom - 2)
          ..cubicTo(l + 24, bottom, l + half + 2, bottom - 16, l + half, y);
      default:
        p
          ..quadraticBezierTo(l - half * .86, bottom, l, bottom)
          ..quadraticBezierTo(l + half * .86, bottom, l + half, y);
    }
    p.lineTo(l + half, y);
  }

  Path get body {
    if (view == GarmentView.pant) {
      return Path()
        ..moveTo(108, 34)
        ..lineTo(212, 34)
        ..quadraticBezierTo(226, 130, 206, 304)
        ..lineTo(174, 304)
        ..lineTo(160, 142)
        ..lineTo(146, 304)
        ..lineTo(114, 304)
        ..quadraticBezierTo(94, 130, 108, 34)
        ..close();
    }
    final p = Path()..moveTo(_shoulder.dx, _shoulder.dy);
    _neck(p);
    final r = _mirror(_shoulder);
    p
      ..lineTo(r.dx, r.dy)
      ..quadraticBezierTo(210, 130, 222, 168);
    if (dress) {
      p
        ..quadraticBezierTo(210, 220, 214, 252)
        ..quadraticBezierTo(232, 320, 250, 420)
        ..quadraticBezierTo(160, 438, 70, 420)
        ..quadraticBezierTo(88, 320, 106, 252)
        ..quadraticBezierTo(110, 220, 98, 168);
    } else {
      p
        ..quadraticBezierTo(214, 230, 212, 300)
        ..quadraticBezierTo(160, 312, 108, 300)
        ..quadraticBezierTo(106, 230, 98, 168);
    }
    return p
      ..quadraticBezierTo(110, 130, _shoulder.dx, _shoulder.dy)
      ..close();
  }

  /// Outer end and inner end of the left sleeve.
  (Offset, Offset)? get _cuff {
    final (down, length, wide) = switch (sleeve) {
      'none' => (0.0, 0.0, 0.0),
      'elbow' => (.92, 122.0, 46.0),
      'full' => (1.2, 190.0, 34.0),
      _ => (.86, 74.0, 54.0),
    };
    if (length == 0) return null;
    final along = Offset(-math.cos(down), math.sin(down));
    final outer = _shoulder + along * length;
    return (outer, outer + Offset(along.dy, -along.dx) * wide);
  }

  Path? get leftSleeve {
    final cuff = _cuff;
    if (cuff == null || view == GarmentView.pant) return null;
    final (outer, inner) = cuff;
    final Offset(:dx, :dy) = _shoulder;
    return Path()
      ..moveTo(dx, dy)
      ..quadraticBezierTo(
        dx - 16,
        dy + 4,
        (dx + outer.dx) / 2 - 5,
        (dy + outer.dy) / 2 - 4,
      )
      ..lineTo(outer.dx, outer.dy)
      ..lineTo(inner.dx, inner.dy)
      ..lineTo(98, 168)
      ..quadraticBezierTo(110, 130, dx, dy)
      ..close();
  }

  /// Seams and small details that make front and back look different.
  Path get seams {
    final p = Path();
    void both(void Function(Offset Function(double, double)) draw) {
      draw(Offset.new);
      draw((x, y) => Offset(width - x, y));
    }

    final bottom = _neckTop + _neckSize.$2;
    if (view == GarmentView.pant) {
      return p
        ..moveTo(107, 50)
        ..lineTo(213, 50);
    }
    if (view == GarmentView.front) {
      both((at) {
        final a = at(126, dress ? 330 : 298);
        final b = at(124, 214);
        p
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy);
      });
      if (!dress) {
        p
          ..moveTo(_middle, bottom)
          ..lineTo(_middle, 304);
      }
    } else if (!dress && neck != 'boat' && neck != 'keyhole') {
      // The tie across the back.
      p
        ..moveTo(_middle - 30, 84)
        ..quadraticBezierTo(_middle, 98, _middle + 30, 84);
    }
    return p;
  }

  Path? get keyhole => view == GarmentView.back && neck == 'keyhole'
      ? (Path()
          ..moveTo(_middle, 98)
          ..quadraticBezierTo(_middle + 26, 136, _middle, 150)
          ..quadraticBezierTo(_middle - 26, 136, _middle, 98)
          ..close())
      : null;

  /// The measurements shown in this view, by field code.
  Map<String, _Mark> get marks {
    if (view == GarmentView.pant) {
      return const {
        'pant_length': _Mark(
          Offset(236, 34),
          Offset(236, 304),
          Offset(270, 170),
        ),
        'pant_bottom': _Mark(
          Offset(114, 312),
          Offset(146, 312),
          Offset(78, 312),
        ),
      };
    }
    final neckBottom = _neckTop + _neckSize.$2;
    // Its label stays above the garment so the neck itself can be seen.
    final front = view == GarmentView.front;
    final neckMark = _Mark(
      const Offset(_middle, _neckTop),
      Offset(_middle, neckBottom),
      Offset(front ? 226 : _middle, 28),
      leader: front ? const Offset(206, 48) : const Offset(_middle, 54),
    );
    if (view == GarmentView.back) {
      final cuff = _cuff;
      // Without sleeves the stored numbers still have a place.
      final (outer, inner) =
          cuff ?? (const Offset(80, 120), const Offset(98, 160));
      Offset kept(Offset p) => Offset(math.max(36, p.dx), p.dy);
      final along = (outer - _shoulder) / (outer - _shoulder).distance;
      final side = Offset(-along.dy, along.dx);
      return {
        'back_neck': neckMark,
        'sleeve_length': _Mark(
          _shoulder + side * 9,
          outer + side * 9,
          kept(
            Offset.lerp(_shoulder, outer, .5)! +
                side * 38 -
                const Offset(0, 16),
          ),
        ),
        'sleeve_round': _Mark(
          outer + along * 8,
          inner + along * 8,
          kept(Offset.lerp(outer, inner, .5)! + along * 42),
        ),
        'armhole': const _Mark(
          Offset(width - 92, 76),
          Offset(width - 98, 168),
          Offset(262, 196),
        ),
      };
    }
    return {
      'shoulder': _Mark(
        Offset(_shoulder.dx, 54),
        Offset(width - _shoulder.dx, 54),
        const Offset(100, 28),
      ),
      'front_neck': neckMark,
      'chest': const _Mark(
        Offset(98, 190),
        Offset(222, 190),
        Offset(_middle, 190),
      ),
      'waist': dress
          ? const _Mark(
              Offset(106, 262),
              Offset(214, 262),
              Offset(_middle, 262),
            )
          : const _Mark(
              Offset(108, 272),
              Offset(212, 272),
              Offset(_middle, 272),
            ),
      if (dress)
        'hip': const _Mark(
          Offset(90, 336),
          Offset(230, 336),
          Offset(_middle, 336),
        ),
      'length': dress
          ? const _Mark(Offset(204, 72), Offset(204, 424), Offset(276, 392))
          : const _Mark(Offset(202, 72), Offset(202, 303), Offset(272, 262)),
    };
  }
}

/// Views that make sense for a garment.
List<GarmentView> viewsOf(Garment garment) => [
  GarmentView.front,
  GarmentView.back,
  if (garment.code == 'punjabi_dress') GarmentView.pant,
];

bool hasFigure(Garment garment) =>
    garment.code == 'blouse' || garment.code == 'punjabi_dress';

/// A sewn drawing of the garment with each value at its place. The outline is
/// stitched in when it appears; nothing waits for that.
class GarmentFigure extends StatefulWidget {
  const GarmentFigure({
    super.key,
    required this.garment,
    required this.view,
    required this.style,
    this.values = const {},
    this.onTap,
    this.animate = true,
  });
  final Garment garment;
  final GarmentView view;
  final GarmentStyle style;
  final Map<String, MeasuredValue> values;

  /// Null for a small picture without labels.
  final ValueChanged<MeasureField>? onTap;
  final bool animate;

  @override
  State<GarmentFigure> createState() => _GarmentFigureState();
}

class _GarmentFigureState extends State<GarmentFigure>
    with SingleTickerProviderStateMixin {
  late final _sew = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    value: 1,
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _start();
    }
  }

  @override
  void didUpdateWidget(GarmentFigure old) {
    super.didUpdateWidget(old);
    if (old.view != widget.view || old.style != widget.style) _start();
  }

  void _start() {
    if (widget.animate && !MediaQuery.disableAnimationsOf(context)) {
      _sew.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _sew.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dress = widget.garment.code == 'punjabi_dress';
    final shape = _Shape(dress: dress, view: widget.view, style: widget.style);
    final onTap = widget.onTap;
    final marks = onTap == null ? const <String, _Mark>{} : shape.marks;
    return AspectRatio(
      aspectRatio: _Shape.width / shape.height,
      child: LayoutBuilder(
        builder: (context, box) {
          final scale = box.maxWidth / _Shape.width;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ExcludeSemantics(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _FigurePainter(
                        shape: shape,
                        marks: [
                          for (final f in widget.garment.fields)
                            if (f.active || widget.values[f.code] != null)
                              ?marks[f.code],
                        ],
                        sew: _sew,
                      ),
                    ),
                  ),
                ),
              ),
              for (final f in widget.garment.fields)
                if (f.active || widget.values[f.code] != null)
                  if (marks[f.code] case final mark?)
                    Positioned(
                      left: (mark.label.dx * scale - _Tag.width / 2).clamp(
                        0,
                        box.maxWidth - _Tag.width,
                      ),
                      top: (mark.label.dy * scale - _Tag.height / 2).clamp(
                        0,
                        shape.height * scale - _Tag.height,
                      ),
                      child: _Tag(
                        field: f,
                        value: widget.values[f.code],
                        onTap: () => onTap!(f),
                      ),
                    ),
            ],
          );
        },
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.field, required this.value, required this.onTap});
  final MeasureField field;
  final MeasuredValue? value;
  final VoidCallback onTap;

  static const width = 80.0;
  static const height = Sizes.touch;

  @override
  Widget build(BuildContext context) {
    final v = value;
    return Semantics(
      button: true,
      label:
          '${field.name(context.lang)}, '
          '${v == null ? context.t(T.notGiven) : context.spoken.measurement(v.eighths)}',
      excludeSemantics: true,
      onTap: onTap,
      child: SizedBox(
        width: width,
        height: height,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Center(
              child: Container(
                height: 54,
                width: width,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: v == null ? const Color(0xFFF3E7D1) : AppColors.cloth,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: v == null
                        ? const Color(0xFFB59F7C)
                        : AppColors.marigoldDeep,
                    width: 2,
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: v == null
                      ? const Icon(
                          Icons.add_rounded,
                          size: 30,
                          color: AppColors.inkSoft,
                        )
                      : InchText(v.eighths, size: 38),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FigurePainter extends CustomPainter {
  _FigurePainter({required this.shape, required this.marks, required this.sew})
    : super(repaint: sew);
  final _Shape shape;
  final List<_Mark> marks;
  final Animation<double> sew;

  static void _mirrored(Canvas canvas, VoidCallback draw) {
    canvas
      ..save()
      ..translate(_Shape.width, 0)
      ..scale(-1, 1);
    draw();
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _Shape.width);
    final color = shape.dress ? AppColors.peacock : AppColors.maroon;
    final body = shape.body;
    final sleeve = shape.leftSleeve;
    final progress = Curves.easeInOut.transform(sew.value);
    final dark = Paint()..color = Color.lerp(color, Colors.black, .14)!;

    void stitches(Path path) => paintStitches(
      canvas,
      path,
      color: AppColors.marigold,
      width: 3,
      stitch: 9,
      gap: 6,
      progress: progress,
    );
    if (sleeve != null) {
      void draw() {
        canvas.drawPath(sleeve, dark);
        stitches(sleeve);
      }

      draw();
      _mirrored(canvas, draw);
    }
    canvas.drawPath(body, Paint()..color = color);
    if (shape.keyhole case final hole?) {
      canvas.drawPath(hole, Paint()..color = AppColors.ivory);
      stitches(hole);
    }
    canvas.drawPath(
      shape.seams,
      Paint()
        ..color = const Color(0x80FFFFFF)
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke,
    );
    stitches(body);

    for (final m in marks) {
      if (m.leader case final end?) {
        canvas.drawLine(
          m.from,
          end,
          Paint()
            ..color = AppColors.inkSoft
            ..strokeWidth = 1.4,
        );
      }
      _measureLine(canvas, m.from, m.to);
    }
    if (progress > 0 && progress < 1) _needle(canvas, body, progress);
  }

  void _measureLine(Canvas canvas, Offset a, Offset b) {
    final along = (b - a) / (b - a).distance;
    final tick = Offset(-along.dy, along.dx) * 6;
    for (final (color, width) in const [
      (AppColors.ivory, 5.0),
      (AppColors.ink, 2.0),
    ]) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;
      canvas
        ..drawLine(a, b, paint)
        ..drawLine(a - tick, a + tick, paint)
        ..drawLine(b - tick, b + tick, paint);
    }
  }

  void _needle(Canvas canvas, Path path, double progress) {
    final metric = path.computeMetrics().first;
    final t = metric.getTangentForOffset(metric.length * progress);
    if (t == null) return;
    canvas
      ..save()
      ..translate(t.position.dx, t.position.dy)
      ..rotate(t.vector.direction)
      ..drawPath(
        Path()
          ..moveTo(0, -2.6)
          ..lineTo(40, 0)
          ..lineTo(0, 2.6)
          ..close(),
        Paint()..color = const Color(0xFF7D8790),
      )
      ..drawLine(
        const Offset(3, 0),
        const Offset(11, 0),
        Paint()
          ..color = AppColors.ivory
          ..strokeWidth = 1.6,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_FigurePainter old) =>
      old.shape.neck != shape.neck ||
      old.shape.sleeve != shape.sleeve ||
      old.shape.view != shape.view ||
      old.marks.length != marks.length;
}
