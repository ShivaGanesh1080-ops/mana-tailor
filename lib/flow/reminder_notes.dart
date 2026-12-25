import '../config/app_config.dart';
import '../core/calendar_date.dart';
import '../data/models.dart';
import '../l10n/lang.dart';
import '../l10n/texts.dart';
import '../services/phone.dart';

/// What the reminder says on each coming morning, if nothing changes until
/// then. Days with nothing to give stay quiet.
Map<String, DayNote> reminderNotes(
  List<OrderSummary> open,
  CalendarDate today,
  Lang lang,
) {
  String line(OrderSummary o) => '${o.customer.name} – ${o.garment.name(lang)}';
  final notes = <String, DayNote>{};
  for (var i = 0; i < AppConfig.reminderDays; i++) {
    final day = today.addDays(i);
    final due = [
      for (final o in open)
        if (o.deliveryDate == day) line(o),
    ];
    final late = [
      for (final o in open)
        if (o.deliveryDate.isBefore(day)) line(o),
    ];
    if (due.isEmpty && late.isEmpty) continue;
    final overdue = '${T.overdue.of(lang)}: ${late.length}';
    notes[day.toIso()] = DayNote(
      due.isEmpty ? overdue : '${T.dueToday.of(lang)}: ${due.length}',
      [
        ...due,
        if (late.isNotEmpty) ...[if (due.isNotEmpty) overdue, ...late],
      ].join('\n'),
    );
  }
  return notes;
}
