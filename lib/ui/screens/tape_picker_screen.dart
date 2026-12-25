import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../config/app_config.dart';
import '../../core/eighths.dart';
import '../../data/models.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/inch_text.dart';
import '../widgets/page_frame.dart';
import '../widgets/words.dart';

sealed class TapeResult {
  const TapeResult();
}

class TapeValue extends TapeResult {
  const TapeValue(this.eighths);
  final int eighths;
}

class TapeNotNeeded extends TapeResult {
  const TapeNotNeeded();
}

/// Choose one measurement by sliding a measuring tape or tapping buttons.
/// Nothing is selected until the person moves the tape, so a starting
/// position can never be saved by mistake.
class TapePickerScreen extends StatefulWidget {
  const TapePickerScreen({super.key, required this.field, this.initial});
  final MeasureField field;
  final int? initial;

  @override
  State<TapePickerScreen> createState() => _TapePickerScreenState();
}

class _TapePickerScreenState extends State<TapePickerScreen> {
  static const _tick = 15.0; // one eighth of an inch on screen
  static const _inch = _tick * Eighths.perInch;
  static const _max = AppConfig.tapeMaxInches * Eighths.perInch;

  int? _value;
  late final int _start =
      widget.initial ??
      Eighths.of(
        Eighths.wholeInches(
              widget.field.minEighths + widget.field.maxEighths,
            ) ~/
            2,
      );
  late final _scroll = ScrollController(initialScrollOffset: _start * _tick);
  var _movedByButton = false;

  @override
  void initState() {
    super.initState();
    _value = widget.initial;
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_movedByButton) return;
    final v = (_scroll.offset / _tick).round().clamp(1, _max);
    if (v == _value) return;
    final before = _value;
    setState(() => _value = v);
    if (before == null || before ~/ 8 != v ~/ 8) {
      HapticFeedback.selectionClick();
    }
  }

  bool _onScrollEnd(ScrollEndNotification _) {
    final v = _value;
    if (_movedByButton || v == null) return false;
    // Settle exactly on a mark once the finger lets go.
    if ((_scroll.offset - v * _tick).abs() > .5) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _moveTape(v);
      });
    }
    return false;
  }

  void _set(int value) {
    final v = value.clamp(1, _max);
    setState(() => _value = v);
    _moveTape(v);
  }

  Future<void> _moveTape(int v) async {
    _movedByButton = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(v * _tick);
    } else {
      await _scroll.animateTo(
        v * _tick,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
      );
    }
    if (_value == v) _movedByButton = false;
  }

  void _step(int by) => _set((_value ?? _start) + by);
  void _fraction(int eighths) =>
      _set(Eighths.of(Eighths.wholeInches(_value ?? _start), eighths));

  @override
  Widget build(BuildContext context) {
    final value = _value;
    Widget pair(Widget a, Widget b) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ],
    );
    return PageFrame(
      headerAction: HeaderButton(
        icon: Icons.do_not_disturb_on_outlined,
        label: context.t(T.noSuchMeasure),
        onPressed: () => Navigator.pop(context, const TapeNotNeeded()),
      ),
      body: [
        Heading(widget.field.name(context.lang)),
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(64) * 1.4,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                if (value == null)
                  Words('—', style: AppText.number.copyWith(fontSize: 64))
                else
                  InchText(value, size: 64),
                const SizedBox(width: 12),
                Words(context.t(T.inches), style: AppText.label),
              ],
            ),
          ),
        ),
        ExcludeSemantics(child: _tape()),
        Words(
          context.t(T.slideTape),
          style: AppText.body.copyWith(color: AppColors.inkSoft),
          textAlign: TextAlign.center,
        ),
        pair(
          _StepButton('− 1', onPressed: () => _step(-8)),
          _StepButton('+ 1', onPressed: () => _step(8)),
        ),
        pair(
          _StepButton('− 1/8', onPressed: () => _step(-1)),
          _StepButton('+ 1/8', onPressed: () => _step(1)),
        ),
        Row(
          children: [
            for (final (i, (label, e)) in const [
              ('1/4', 2),
              ('1/2', 4),
              ('3/4', 6),
            ].indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: _StepButton(
                  label,
                  selected: value != null && value % 8 == e,
                  onPressed: () => _fraction(e),
                ),
              ),
            ],
          ],
        ),
      ],
      bottom: [
        TailorButton(
          icon: Icons.check_rounded,
          label: context.t(T.useValue),
          look: ButtonLook.primary,
          onPressed: value == null
              ? null
              : () => Navigator.pop(context, TapeValue(value)),
        ),
      ],
    );
  }

  Widget _tape() => SizedBox(
    height: 112,
    child: LayoutBuilder(
      builder: (context, box) => Stack(
        children: [
          Positioned.fill(
            top: 10,
            bottom: 10,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: AppColors.tape,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x444B0A1F),
                    blurRadius: 6,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: NotificationListener<ScrollEndNotification>(
                onNotification: _onScrollEnd,
                child: NotificationListener<UserScrollNotification>(
                  onNotification: (_) {
                    _movedByButton = false;
                    return false;
                  },
                  child: ListView.builder(
                    key: const Key('tape'),
                    controller: _scroll,
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: box.maxWidth / 2),
                    itemExtent: _inch,
                    itemCount: AppConfig.tapeMaxInches,
                    itemBuilder: (context, i) =>
                        CustomPaint(painter: _TapePainter(i)),
                  ),
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: _Pointer())),
          ),
        ],
      ),
    ),
  );
}

class _StepButton extends StatelessWidget {
  const _StepButton(
    this.label, {
    required this.onPressed,
    this.selected = false,
  });
  final String label;
  final VoidCallback onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) => FabricCard(
    onTap: onPressed,
    color: selected ? AppColors.marigold : const Color(0xFFFFEFC9),
    thread: AppColors.maroon,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
    child: Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, style: AppText.label.copyWith(fontSize: 28)),
      ),
    ),
  );
}

/// One inch of tape: a mark for every eighth.
class _TapePainter extends CustomPainter {
  const _TapePainter(this.inch);
  final int inch;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = AppColors.ink
      ..strokeCap = StrokeCap.butt;
    for (var e = 0; e < 8; e++) {
      final x = size.width * e / 8;
      final (length, width) = switch (e) {
        0 => (46.0, 3.0),
        4 => (34.0, 2.4),
        2 || 6 => (25.0, 2.0),
        _ => (16.0, 1.5),
      };
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, length),
        ink..strokeWidth = width,
      );
    }
    final text = TextPainter(
      text: TextSpan(
        text: '$inch',
        style: AppText.label.copyWith(
          fontSize: 30,
          height: 1,
          color: AppColors.maroonDark,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, Offset(-text.width / 2, size.height - text.height - 4));
    text.dispose();
  }

  @override
  bool shouldRepaint(_TapePainter old) => old.inch != inch;
}

class _Pointer extends CustomPainter {
  const _Pointer();

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final red = Paint()
      ..color = AppColors.overdue
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset(x, 6), Offset(x, 60), red)
      ..drawPath(
        Path()
          ..moveTo(x - 12, 0)
          ..lineTo(x + 12, 0)
          ..lineTo(x, 16)
          ..close(),
        red,
      );
  }

  @override
  bool shouldRepaint(_Pointer old) => false;
}
