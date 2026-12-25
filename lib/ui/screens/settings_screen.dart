import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../l10n/lang.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/page_frame.dart';
import 'dictionary_screen.dart';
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
          label: context.t(T.teachWords),
          look: ButtonLook.plain,
          onPressed: () => open(const DictionaryScreen()),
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
