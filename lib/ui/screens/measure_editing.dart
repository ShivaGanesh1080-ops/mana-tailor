import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../data/models.dart';
import '../../l10n/texts.dart';
import '../widgets/page_frame.dart';
import 'tape_picker_screen.dart';

/// Changes one stored measurement with the tape. A value outside the usual
/// range is kept only after a yes. True when something was changed.
Future<bool> editMeasure(
  BuildContext context,
  String orderId,
  MeasureField field,
  MeasuredValue? old,
) async {
  final result = await Navigator.of(context).push<TapeResult>(
    MaterialPageRoute(
      builder: (_) => TapePickerScreen(field: field, initial: old?.eighths),
    ),
  );
  if (result == null || !context.mounted) return false;
  MeasuredValue? value;
  if (result case TapeValue(:final eighths)) {
    final unusual = eighths < field.minEighths || eighths > field.maxEighths;
    if (unusual &&
        !await askToConfirm(
          context,
          question:
              '${field.name(AppScope.read(context).lang)}: '
              '${AppScope.read(context).spoken.measurement(eighths)}. '
              '${T.unusualKeep.of(AppScope.read(context).lang)}',
          action: T.yesRight.of(AppScope.read(context).lang),
          icon: Icons.check_rounded,
          cancel: T.back.of(AppScope.read(context).lang),
        )) {
      return false;
    }
    value = MeasuredValue(
      eighths: eighths,
      source: ValueSource.touch,
      rangeConfirmed: unusual,
    );
  }
  if (!context.mounted) return false;
  await AppScope.read(context).orders.setMeasurement(orderId, field, value);
  return true;
}
