import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/voice/spoken.dart';
import '../../l10n/lang.dart';
import '../../l10n/texts.dart';
import '../../services/voice.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/page_frame.dart';
import '../widgets/words.dart';

/// A number with large minus and plus buttons.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onLess,
    required this.onMore,
  });
  final String label;
  final String value;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  Widget _button(BuildContext context, IconData icon, VoidCallback? onTap) =>
      Semantics(
        button: true,
        label: '$label ${icon == Icons.add_rounded ? '+' : '−'}',
        excludeSemantics: true,
        onTap: onTap,
        child: FabricCard(
          onTap: onTap,
          padding: EdgeInsets.zero,
          color: const Color(0xFFFFEFC9),
          child: SizedBox.square(
            dimension: Sizes.touch + 8,
            child: Icon(icon, size: 40, color: AppColors.maroon),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Words(label, style: AppText.label, textAlign: TextAlign.center),
      const SizedBox(height: 8),
      Row(
        children: [
          _button(context, Icons.remove_rounded, onLess),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: AppText.number.copyWith(fontSize: 52),
                ),
              ),
            ),
          ),
          _button(context, Icons.add_rounded, onMore),
        ],
      ),
    ],
  );
}

/// "ఉదయం 7:30"
String clockText(BuildContext context, int minuteOfDay) {
  final hour = minuteOfDay ~/ 60;
  final minute = '${minuteOfDay % 60}'.padLeft(2, '0');
  return '${context.t(hour < 12 ? T.am : T.pm)} '
      '${hour % 12 == 0 ? 12 : hour % 12}:$minute';
}

class ReminderScreen extends StatelessWidget {
  const ReminderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final minute = app.reminderMinute;
    void move(int by) =>
        unawaited(app.setReminder(minute: (minute + by) % (24 * 60)));
    return PageFrame(
      body: [
        Heading(context.t(T.reminder)),
        if (app.reminderOn && app.reminderAllowed == false)
          NoticeCard(
            context.t(T.reminderBlocked),
            onTap: app.askReminderPermission,
          ),
        for (final (on, label, icon) in const [
          (true, T.reminderOn, Icons.notifications_active_rounded),
          (false, T.reminderOff, Icons.notifications_off_rounded),
        ])
          Semantics(
            selected: app.reminderOn == on,
            child: TailorButton(
              icon: app.reminderOn == on ? Icons.check_circle_rounded : icon,
              label: context.t(label),
              look: app.reminderOn == on
                  ? ButtonLook.secondary
                  : ButtonLook.plain,
              onPressed: () => app.setReminder(on: on),
            ),
          ),
        if (app.reminderOn) ...[
          Words(context.t(T.reminderTime), style: AppText.body),
          Words(
            clockText(context, minute),
            style: AppText.number,
            textAlign: TextAlign.center,
          ),
          _Stepper(
            label: context.t(T.hour),
            value: '${minute ~/ 60 % 12 == 0 ? 12 : minute ~/ 60 % 12}',
            onLess: () => move(-60),
            onMore: () => move(60),
          ),
          _Stepper(
            label: context.t(T.minute),
            value: '${minute % 60}'.padLeft(2, '0'),
            onLess: () => move(-5),
            onMore: () => move(5),
          ),
          Words(
            context.t(T.reminderNote),
            style: AppText.body.copyWith(color: AppColors.inkSoft),
          ),
        ],
      ],
    );
  }
}

class DayLimitScreen extends StatelessWidget {
  const DayLimitScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final n = app.dayLimit;
    return PageFrame(
      body: [
        Heading(context.t(T.dayLimit)),
        Words(context.t(T.dayLimitHelp), style: AppText.body),
        _Stepper(
          label: context.t(T.orders),
          value: '$n',
          onLess: n > 1 ? () => app.setDayLimit(n - 1) : null,
          onMore: n < 99 ? () => app.setDayLimit(n + 1) : null,
        ),
      ],
    );
  }
}

/// Which words are used for 1/8 and 1/4. Tapping a choice also says it.
class FractionStyleScreen extends StatefulWidget {
  const FractionStyleScreen({super.key});

  @override
  State<FractionStyleScreen> createState() => _FractionStyleScreenState();
}

class _FractionStyleScreenState extends State<FractionStyleScreen> {
  late final SpeechOutput _voice = AppScope.read(context).speechOutput;

  @override
  void dispose() {
    unawaited(_voice.stop());
    super.dispose();
  }

  static const _samples = [8 * 7 + 1, 8 * 7 + 2, 8 * 7 + 3, 8 * 7 + 6];

  String _words(Lang lang, FractionStyle style) =>
      _samples.map(Spoken(lang, style).measurement).join('.  ');

  Future<void> _choose(AppState app, FractionStyle style) async {
    await app.setFractionStyle(style);
    await _voice.stop();
    await _voice.speak(app.lang, '${_words(app.lang, style)}.');
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return PageFrame(
      body: [
        Heading(context.t(T.fractionStyle)),
        Words('7 1/8,  7 1/4,  7 3/8,  7 3/4', style: AppText.label),
        for (final style in FractionStyle.values)
          Semantics(
            selected: app.fractionStyle == style,
            child: TailorButton(
              icon: app.fractionStyle == style
                  ? Icons.check_circle_rounded
                  : Icons.volume_up_rounded,
              label: _words(app.lang, style),
              look: app.fractionStyle == style
                  ? ButtonLook.secondary
                  : ButtonLook.plain,
              onPressed: () => _choose(app, style),
            ),
          ),
      ],
    );
  }
}
