import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../config/app_config.dart';
import '../../core/calendar_date.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/fabric.dart';
import '../widgets/page_frame.dart';
import '../widgets/words.dart';

/// A calendar as a list of large rows. A normal month grid would make each
/// day far too small to tap.
class DateListScreen extends StatefulWidget {
  const DateListScreen({super.key, required this.today});
  final CalendarDate today;

  @override
  State<DateListScreen> createState() => _DateListScreenState();
}

class _DateListScreenState extends State<DateListScreen> {
  var _monthsAhead = 0;

  CalendarDate _firstOf(int ahead) {
    final m = widget.today.month - 1 + ahead;
    return CalendarDate(widget.today.year + m ~/ 12, m % 12 + 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final first = _firstOf(_monthsAhead);
    final last = widget.today.addDays(AppConfig.maxDeliveryDays);
    final days = [
      for (var d = first; d.month == first.month; d = d.addDays(1))
        if (!d.isBefore(widget.today) && !d.isAfter(last)) d,
    ];
    String month(int ahead) => _firstOf(ahead).monthName(lang);
    return PageFrame(
      lazy: true,
      key: ValueKey(_monthsAhead),
      body: [
        Heading('${month(_monthsAhead)} ${first.year}'),
        Wrap(
          spacing: 8,
          children: [
            if (_monthsAhead > 0)
              HeaderButton(
                icon: Icons.chevron_left_rounded,
                label: month(_monthsAhead - 1),
                onPressed: () => setState(() => _monthsAhead--),
              ),
            if (!_firstOf(_monthsAhead + 1).isAfter(last))
              HeaderButton(
                icon: Icons.chevron_right_rounded,
                label: month(_monthsAhead + 1),
                onPressed: () => setState(() => _monthsAhead++),
              ),
          ],
        ),
        for (final d in days)
          FabricCard(
            onTap: () => Navigator.pop(context, d),
            semanticLabel: d.full(lang),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Row(
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 64),
                  child: Words('${d.day}', style: AppText.number),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Words(
                        d.weekdayName(lang),
                        style: AppText.label.copyWith(
                          color: d.weekday == 7
                              ? AppColors.overdue
                              : AppColors.ink,
                        ),
                      ),
                      if (d == widget.today)
                        Words(context.t(T.today), style: AppText.body),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
