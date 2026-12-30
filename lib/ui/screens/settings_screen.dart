import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../l10n/lang.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/page_frame.dart';
import 'backup_screen.dart';
import 'fields_screen.dart';
import 'lesson_screen.dart';
import 'preference_screens.dart';
import 'text_entry_screen.dart';
import 'upi_screen.dart';
import 'voice_check_screen.dart';
import '../widgets/words.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    void open(Widget screen) =>
        Navigator.of(context)
            .push<void>(MaterialPageRoute(builder: (_) => screen));
    return PageFrame(
      body: [
        Heading(context.t(T.settings)),
        Words(context.t(T.language), style: AppText.label),
        for (final lang in Lang.values)
          Semantics(
            selected: app.lang == lang,
            child: TailorButton(
              icon: app.lang == lang
                  ? Icons.check_circle_rounded
                  : Icons.circle_outlined,
              label: lang.ownName,
              look: app.lang == lang ? ButtonLook.secondary : ButtonLook.plain,
              onPressed: () => app.setLang(lang),
            ),
          ),
        const SizedBox(height: 10),
        TailorButton(
          icon: Icons.record_voice_over_rounded,
          label: context.t(T.teachMe),
          onPressed: () => open(const LessonsScreen()),
        ),
        TailorButton(
          icon: Icons.alarm_rounded,
          label: context.t(T.reminder),
          look: ButtonLook.plain,
          onPressed: () => open(const ReminderScreen()),
        ),
        TailorButton(
          icon: Icons.save_rounded,
          label: context.t(T.backup),
          look: ButtonLook.plain,
          onPressed: () => open(const BackupScreen()),
        ),
        TailorButton(
          icon: Icons.event_busy_rounded,
          label: '${context.t(T.dayLimit)}: ${app.dayLimit}',
          look: ButtonLook.plain,
          onPressed: () => open(const DayLimitScreen()),
        ),
        if (app.lang == Lang.te)
          TailorButton(
            icon: Icons.straighten_rounded,
            label: context.t(T.fractionStyle),
            look: ButtonLook.plain,
            onPressed: () => open(const FractionStyleScreen()),
          ),
        TailorButton(
          icon: Icons.storefront_rounded,
          label: '${context.t(T.shopNameLabel)}: ${app.shopName}',
          look: ButtonLook.plain,
          onPressed: () async {
            final name = await Navigator.of(context).push<String>(
              MaterialPageRoute(
                builder: (_) => TextEntryScreen(
                  title: T.shopNameLabel,
                  help: T.shopNameHelp,
                  initial: app.shopName,
                ),
              ),
            );
            if (name != null) await app.setShopName(name);
          },
        ),
        TailorButton(
          icon: Icons.qr_code_rounded,
          label: context.t(T.upiId),
          look: ButtonLook.plain,
          onPressed: () => open(const UpiScreen()),
        ),
        TailorButton(
          icon: Icons.format_list_numbered_rounded,
          label: context.t(T.editFields),
          look: ButtonLook.plain,
          onPressed: () => open(const FieldsScreen()),
        ),
        TailorButton(
          icon: Icons.mic_rounded,
          label: context.t(T.voiceCheck),
          look: ButtonLook.plain,
          onPressed: () => open(const VoiceCheckScreen()),
        ),
        TailorButton(
          icon: Icons.description_rounded,
          label: context.t(T.licences),
          look: ButtonLook.plain,
          onPressed: () => showLicensePage(context: context),
        ),
      ],
    );
  }
}
