import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/voice/measurement_parser.dart';
import '../../core/voice/phrase_dictionary.dart';
import '../../core/voice/tokenizer.dart';
import '../../data/models.dart';
import '../../l10n/texts.dart';
import '../../services/voice.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/inch_text.dart';
import '../widgets/one_shot_mic.dart';
import '../widgets/page_frame.dart';
import '../widgets/voice_panel.dart';
import '../widgets/words.dart';

/// Explains in plain words whether listening and speaking work, helps to fix
/// them, and shows exactly what the phone hears.
class VoiceCheckScreen extends StatefulWidget {
  const VoiceCheckScreen({super.key});

  @override
  State<VoiceCheckScreen> createState() => _VoiceCheckScreenState();
}

class _VoiceCheckScreenState extends State<VoiceCheckScreen>
    with WidgetsBindingObserver {
  late final AppState _app;
  late final OneShotMic _mic;
  Heard? _heard;
  MeasurementParse? _parse;
  Map<String, MeasureField> _fields = const {};

  @override
  void initState() {
    super.initState();
    _app = AppScope.read(context);
    _mic = OneShotMic(_app);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_app.checkVoice());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_app.checkVoice());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_app.speechOutput.stop());
    _mic.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    final words = await _app.dictionary.words();
    final garments = await _app.catalog.garments();
    final spoken = {
      for (final w in words)
        if (w.kind == WordKind.field) w.spoken: w.target,
    };
    final heard = await _mic.press(
      hints: [
        for (final s in spoken.keys)
          if (Tokenizer.suits(_app.lang, s)) s,
      ],
    );
    if (heard == null || !mounted) return;
    setState(() {
      _heard = heard;
      _parse = MeasurementParser(PhraseDictionary(spoken)).parse(heard.text);
      _fields = {
        for (final g in garments.reversed)
          for (final f in g.fields) f.code: f,
      };
    });
  }

  Future<void> _allow() async =>
      _app.setListen(await _app.speechInput.requestPermission(_app.lang));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final heard = _heard;
    return ListenableBuilder(
      listenable: _mic,
      builder: (context, _) => PageFrame(
        body: [
          Heading(context.t(T.voiceCheck)),
          if (app.listen case final l?) _listenCard(context, l),
          if (app.speak case final s?) _speakCard(context, s),
          if (app.listen != null && !app.voiceReady)
            NoticeCard(context.t(T.touchStillWorks), kind: NoticeKind.info),
          if (app.listen?.canTry ?? false) ...[
            Words(context.t(T.testMic), style: AppText.label),
            VoicePanel(
              phase: _mic.phase,
              level: _mic.level,
              partial: _mic.partial,
              available: _mic.available,
              onMic: _test,
              large: true,
            ),
          ],
          if (_mic.problem case final p?) NoticeCard(context.t(p)),
          if (heard != null) _result(context, heard),
        ],
      ),
    );
  }

  Widget _status(
    BuildContext context, {
    required String title,
    required bool good,
    required String text,
    List<Widget> actions = const [],
  }) => FabricCard(
    thread: good ? AppColors.peacock : AppColors.overdue,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              good ? Icons.check_circle_rounded : Icons.error_outline_rounded,
              size: 36,
              color: good ? AppColors.peacock : AppColors.overdue,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Words(title, style: AppText.label.copyWith(fontSize: 26)),
            ),
          ],
        ),
        Words(text, style: AppText.label),
        for (final a in actions) ...[const SizedBox(height: 12), a],
      ],
    ),
  );

  Widget _listenCard(BuildContext context, ListenReadiness l) => _status(
    context,
    title: context.t(T.listening),
    good: l.canTry,
    text: context.t(OneShotMic.listenProblem(l)),
    actions: [
      if (l == ListenReadiness.needsPermission)
        TailorButton(
          icon: Icons.mic_rounded,
          label: context.t(T.allow),
          look: ButtonLook.primary,
          onPressed: _allow,
        ),
      if (l == ListenReadiness.permissionBlocked)
        TailorButton(
          icon: Icons.settings_rounded,
          label: context.t(T.openSettings),
          look: ButtonLook.primary,
          onPressed: _app.speechInput.openAppPermissions,
        ),
      if (l == ListenReadiness.notInstalled)
        TailorButton(
          icon: Icons.download_rounded,
          label: context.t(T.install),
          look: ButtonLook.primary,
          onPressed: _app.speechInput.openVoiceApp,
        ),
      if (l == ListenReadiness.languageMissing)
        TailorButton(
          icon: Icons.settings_rounded,
          label: context.t(T.openSettings),
          onPressed: _app.speechInput.openMicSettings,
        ),
    ],
  );

  Widget _speakCard(BuildContext context, SpeakReadiness s) => _status(
    context,
    title: context.t(T.speaking),
    good: s == SpeakReadiness.ready,
    text: context.t(switch (s) {
      SpeakReadiness.ready => T.ready,
      SpeakReadiness.notInstalled => T.speakNotInstalled,
      SpeakReadiness.languageMissing => T.speakNoLanguage,
    }),
    actions: [
      switch (s) {
        SpeakReadiness.ready => TailorButton(
          icon: Icons.volume_up_rounded,
          label: context.t(T.hearSample),
          onPressed: () async {
            await _app.speechOutput.stop();
            await _app.speechOutput.speak(
              _app.lang,
              T.sampleSpeech.of(_app.lang),
            );
          },
        ),
        SpeakReadiness.notInstalled => TailorButton(
          icon: Icons.download_rounded,
          label: context.t(T.install),
          onPressed: _app.speechInput.openVoiceApp,
        ),
        SpeakReadiness.languageMissing => TailorButton(
          icon: Icons.settings_rounded,
          label: context.t(T.openSettings),
          onPressed: _app.speechOutput.openSpeechSettings,
        ),
      },
    ],
  );

  Widget _result(BuildContext context, Heard heard) {
    final values = _parse!.values;
    return FabricCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Words(context.t(T.heardAs), style: AppText.body),
          Words('“${heard.text}”', style: AppText.label.copyWith(fontSize: 28)),
          const SizedBox(height: 10),
          Words(context.t(T.understoodAs), style: AppText.body),
          if (values.isEmpty)
            Words(
              context.t(T.nothingUnderstood),
              style: AppText.label.copyWith(color: AppColors.overdue),
            ),
          for (final e in values.entries)
            Wrap(
              spacing: 14,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Words(
                  _fields[e.key]?.name(context.lang) ?? e.key,
                  style: AppText.label,
                ),
                InchText(e.value),
              ],
            ),
          if (heard.others.isNotEmpty) ...[
            const SizedBox(height: 10),
            Words(context.t(T.alsoPossible), style: AppText.body),
            for (final o in heard.others) Words('“$o”', style: AppText.body),
          ],
        ],
      ),
    );
  }
}
