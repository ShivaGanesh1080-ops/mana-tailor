import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/calendar_date.dart';
import '../../core/rupees.dart';
import '../../data/models.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import 'buttons.dart';
import 'fabric.dart';
import 'garment_glyph.dart';
import 'words.dart';

/// Colour, icon and words of a status, always shown together.
(IconData, Color) statusLook(OrderStatus status) => switch (status) {
  OrderStatus.pending => (Icons.pending_actions_rounded, AppColors.maroon),
  OrderStatus.stitching => (Icons.content_cut_rounded, AppColors.marigoldDeep),
  OrderStatus.ready => (Icons.check_circle_rounded, AppColors.peacock),
  OrderStatus.delivered => (Icons.handshake_rounded, AppColors.inkSoft),
};

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.color, this.text);
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 26, color: color),
      const SizedBox(width: 6),
      Expanded(
        child: Words(text, style: AppText.label.copyWith(color: color)),
      ),
    ],
  );
}

/// One order in a list, with a button for what usually happens next.
class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.order,
    required this.today,
    required this.onTap,
    this.onStatus,
    this.showDate = true,
    this.showName = true,
  });
  final OrderSummary order;
  final CalendarDate today;
  final VoidCallback onTap;
  final ValueChanged<OrderStatus>? onStatus;
  final bool showDate;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final o = order;
    final done = o.status == OrderStatus.delivered;
    final daysLate = done ? 0 : o.deliveryDate.daysUntil(today);
    final late = daysLate > 0;
    final next = onStatus == null ? null : o.status.next;
    final (icon, color) = statusLook(o.status);
    return FabricCard(
      onTap: onTap,
      thread: late
          ? AppColors.overdue
          : o.status == OrderStatus.ready
          ? AppColors.peacock
          : AppColors.marigoldDeep,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GarmentGlyph(code: o.garment.code, size: 56),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showName)
                      Words(
                        o.customer.name,
                        style: AppText.label.copyWith(fontSize: 26),
                      ),
                    // Room for strokes below the line, as in లక్ష్మి.
                    if (showName) const SizedBox(height: 10),
                    Words(
                      context.t(o.title),
                      style: showName
                          ? AppText.label.copyWith(color: AppColors.maroon)
                          : AppText.label.copyWith(fontSize: 26),
                    ),
                    if (showDate)
                      Words(
                        o.deliveryDate.year == today.year
                            ? o.deliveryDate.dayMonth(lang)
                            : '${o.deliveryDate.dayMonth(lang)} '
                                  '${o.deliveryDate.year}',
                        style: AppText.body,
                      ),
                    _Fact(icon, color, context.t(T.status(o.status))),
                    if (o.status == OrderStatus.ready)
                      if (o.balance case final b? when b > 0)
                        _Fact(
                          Icons.currency_rupee_rounded,
                          AppColors.ink,
                          '${context.t(T.balanceLabel)}: ${Rupees.format(b)}',
                        ),
                    if (late)
                      _Fact(
                        Icons.warning_amber_rounded,
                        AppColors.overdue,
                        context.t(T.daysLate(daysLate)),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 10),
            TailorButton(
              icon: statusLook(next).$1,
              label: context.t(T.moveTo(next)),
              look: next == OrderStatus.ready
                  ? ButtonLook.ready
                  : ButtonLook.secondary,
              onPressed: () => onStatus!(next),
            ),
          ],
        ],
      ),
    );
  }
}
