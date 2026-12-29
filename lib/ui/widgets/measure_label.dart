import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../data/models.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import 'fabric.dart';
import 'inch_text.dart';
import 'words.dart';

/// One measurement as a woven label. When a value arrives its border is
/// stitched in.
class MeasureLabel extends StatefulWidget {
  const MeasureLabel({
    super.key,
    required this.field,
    required this.value,
    required this.skipped,
    required this.onTap,
    this.asking = false,
  });
  final MeasureField field;
  final MeasuredValue? value;
  final bool skipped;
  final bool asking;
  final VoidCallback? onTap;

  @override
  State<MeasureLabel> createState() => _MeasureLabelState();
}

class _MeasureLabelState extends State<MeasureLabel>
    with SingleTickerProviderStateMixin {
  late final _sew = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: 1,
  );

  @override
  void didUpdateWidget(MeasureLabel old) {
    super.didUpdateWidget(old);
    if (widget.value != null && widget.value?.eighths != old.value?.eighths) {
      if (!MediaQuery.disableAnimationsOf(context)) _sew.forward(from: 0);
    }
    if (widget.asking && !old.asking) _show();
  }

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    Scrollable.ensureVisible(
      context,
      alignment: .3,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
    );
  });

  @override
  void dispose() {
    _sew.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final filled = value != null;
    final name = Words(widget.field.name(context.lang), style: AppText.label);
    final Widget answer = filled
        ? InchText(value.eighths)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.skipped ? Icons.remove_rounded : Icons.touch_app_rounded,
                color: AppColors.inkSoft,
                size: 28,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Words(
                  context.t(widget.skipped ? T.notGiven : T.tapToFill),
                  style: AppText.body.copyWith(color: AppColors.inkSoft),
                ),
              ),
            ],
          );
    return Semantics(
      button: widget.onTap != null,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _sew,
          builder: (context, child) => CustomPaint(
            painter: FabricPainter(
              color: widget.asking
                  ? const Color(0xFFFFE7AE)
                  : filled
                  ? AppColors.cloth
                  : const Color(0xFFF3E7D1),
              thread: widget.asking
                  ? AppColors.maroon
                  : filled
                  ? AppColors.marigoldDeep
                  : const Color(0xFFD5C3A5),
              progress: _sew.value,
              radius: 14,
              inset: 5,
              shadow: filled,
            ),
            child: child,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(14),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 76),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  child: Center(
                    // Side by side when it fits, one above the other when the
                    // letters are very large.
                    child: SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        children: [name, answer],
                      ),
                    ),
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

/// A name and value row used in read-backs (name, garment, date).
class InfoLabel extends StatelessWidget {
  const InfoLabel({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => FabricCard(
    onTap: onTap,
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    child: Row(
      children: [
        Icon(icon, color: AppColors.maroon, size: 32),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Words(
                label,
                style: AppText.body.copyWith(color: AppColors.inkSoft),
              ),
              Words(value, style: AppText.label.copyWith(fontSize: 28)),
            ],
          ),
        ),
        if (onTap != null)
          const Icon(
            Icons.edit_rounded,
            color: AppColors.marigoldDeep,
            size: 26,
          ),
      ],
    ),
  );
}
