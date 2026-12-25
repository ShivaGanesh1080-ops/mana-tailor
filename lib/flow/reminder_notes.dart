import '../config/app_config.dart';
import '../core/calendar_date.dart';
import '../data/models.dart';
import '../l10n/lang.dart';
import '../l10n/texts.dart';
import '../services/phone.dart';

/// What the reminder says on each coming morning, if nothing changes until
/// then. Days with nothing to give stay quiet, except that once a week a
/// missing backup is mentioned.
Map<String, DayNote> reminderNotes(
  List<OrderSummary> open,
  CalendarDate today,
  Lang lang, {
  CalendarDate? backupDue,
}) {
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
    final backup =
        backupDue != null &&
        !day.isBefore(backupDue) &&
        backupDue.daysUntil(day) % AppConfig.backupEvery == 0;
    if (due.isEmpty && late.isEmpty) {
      if (backup) {
        notes[day.toIso()] = DayNote(
          T.backup.of(lang),
          T.backupReminder.of(lang),
        );
      }
      continue;
    }
    final overdue = '${T.overdue.of(lang)}: ${late.length}';
    notes[day.toIso()] = DayNote(
      due.isEmpty ? overdue : '${T.dueToday.of(lang)}: ${due.length}',
      [
        ...due,
        if (late.isNotEmpty) ...[if (due.isNotEmpty) overdue, ...late],
        if (backup) T.backupReminder.of(lang),
      ].join('\n'),
    );
  }
  return notes;
}
