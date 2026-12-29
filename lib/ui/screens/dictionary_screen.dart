import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/voice/styles.dart';
import '../../core/voice/tokenizer.dart';
import '../../data/models.dart';
import '../../data/repositories/repositories.dart';
import '../../l10n/lang.dart';
import '../../l10n/msg.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/one_shot_mic.dart';
import '../widgets/page_frame.dart';
import '../widgets/voice_panel.dart';
import '../widgets/words.dart';

typedef DictionaryTarget = ({WordKind kind, String code, Msg name});

/// Every measurement and garment, with the words that mean it.
class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({super.key});

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  List<DictionaryTarget> _targets = const [];
  List<DictionaryWord> _words = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final app = AppScope.read(context);
    final garments = await app.catalog.garments();
    final words = await app.dictionary.words();
    if (!mounted) return;
    final names = <String, Set<Msg>>{};
    for (final g in garments) {
      for (final f in g.fields) {
        (names[f.code] ??= {}).add(f.names);
      }
    }
    String joined(Set<Msg> all, Lang lang) =>
        {for (final m in all) m.of(lang)}.join(' / ');
    setState(() {
      _words = [
        for (final w in words)
          if (Tokenizer.suits(app.lang, w.spoken)) w,
      ];
      _targets = [
        for (final e in names.entries)
          (
            kind: WordKind.field,
            code: e.key,
            name: Msg.build((lang) => joined(e.value, lang)),
          ),
        for (final g in garments)
          (kind: WordKind.garment, code: g.code, name: g.names),
        // Styles and numbers appear once a word was learned for them.
        for (final (kind, target) in {
          for (final w in words)
            if (w.kind == WordKind.style || w.kind == WordKind.number)
              (w.kind, w.target),
        })
          (
            kind: kind,
            code: target,
            name: kind == WordKind.style
                ? StyleBook.nameOf(target)
                : Msg.same(target),
          ),
      ];
    });
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    lazy: true,
    body: [
      Heading(context.t(T.teachWords)),
      for (final t in _targets)
        FabricCard(
          onTap: () async {
            await Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => WordsScreen(target: t)),
            );
            if (mounted) await _load();
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Words(
                context.t(t.name),
                style: AppText.label.copyWith(fontSize: 26),
              ),
              Words(
                _words
                    .where((w) => w.kind == t.kind && w.target == t.code)
                    .map((w) => w.spoken)
                    .join(', '),
                style: AppText.body.copyWith(color: AppColors.inkSoft),
              ),
              if (_words.any(
                (w) => w.kind == t.kind && w.target == t.code && !w.verified,
              ))
                const _Unverified(),
            ],
          ),
        ),
    ],
  );
}

class _Unverified extends StatelessWidget {
  const _Unverified();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(
        Icons.help_outline_rounded,
        color: AppColors.overdue,
        size: 26,
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Words(
          context.t(T.unverified),
          style: AppText.body.copyWith(color: AppColors.overdue),
        ),
      ),
    ],
  );
}

/// The words for one measurement or garment: add, confirm or delete.
class WordsScreen extends StatefulWidget {
  const WordsScreen({super.key, required this.target});
  final DictionaryTarget target;

  @override
  State<WordsScreen> createState() => _WordsScreenState();
}

class _WordsScreenState extends State<WordsScreen> {
  late final AppState _app;
  late final OneShotMic _mic;
  final _text = TextEditingController();
  List<DictionaryWord> _words = const [];
  Msg? _problem;

  @override
  void initState() {
    super.initState();
    _app = AppScope.read(context);
    _mic = OneShotMic(_app);
    unawaited(_load());
  }

  @override
  void dispose() {
    _mic.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final all = await _app.dictionary.words();
    if (!mounted) return;
    setState(() {
      _words = [
        for (final w in all)
          if (w.kind == widget.target.kind &&
              w.target == widget.target.code &&
              Tokenizer.suits(_app.lang, w.spoken))
            w,
      ];
    });
  }

  Future<void> _hear() async {
    final heard = await _mic.press();
    if (heard != null && mounted) setState(() => _text.text = heard.text);
  }

  Future<void> _add({bool replace = false}) async {
    final problem = await _app.dictionary.teach(
      kind: widget.target.kind,
      target: widget.target.code,
      spoken: _text.text,
      replace: replace,
    );
    if (!mounted) return;
    if (problem == TeachProblem.usedElsewhere) {
      final move = await askToConfirm(
        context,
        question: context.t(T.wordUsed),
        action: context.t(T.moveHere),
        icon: Icons.drive_file_move_rounded,
        cancel: context.t(T.back),
      );
      if (move && mounted) await _add(replace: true);
      return;
    }
    setState(() {
      _problem = switch (problem) {
        TeachProblem.empty => T.wordEmpty,
        TeachProblem.isNumber => T.wordIsNumber,
        _ => null,
      };
      if (problem == null) _text.clear();
    });
    await _load();
  }

  Future<void> _delete(DictionaryWord w) async {
    final yes = await askToConfirm(
      context,
      question: '“${w.spoken}”\n${context.t(T.deleteWordQuestion)}',
      action: context.t(T.deleteWord),
      icon: Icons.delete_rounded,
      cancel: context.t(T.keep),
    );
    if (!yes) return;
    await _app.dictionary.delete(w.id);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _mic,
    builder: (context, _) => PageFrame(
      body: [
        Heading(context.t(widget.target.name)),
        Words(context.t(T.whatDoYouSay), style: AppText.label),
        VoicePanel(
          phase: _mic.phase,
          level: _mic.level,
          partial: _mic.partial,
          available: _mic.available,
          onMic: _hear,
        ),
        if (_problem ?? _mic.problem case final p?) NoticeCard(context.t(p)),
        FabricCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: TextField(
            controller: _text,
            style: AppText.label.copyWith(fontSize: 28),
            decoration: InputDecoration(
              border: InputBorder.none,
              maintainHintSize: false,
              hint: Words(
                context.t(T.typeWord),
                style: AppText.body.copyWith(color: AppColors.inkSoft),
              ),
              icon: const Icon(
                Icons.edit_rounded,
                size: 30,
                color: AppColors.maroon,
              ),
            ),
          ),
        ),
        TailorButton(
          icon: Icons.add_rounded,
          label: context.t(T.addWord),
          look: ButtonLook.primary,
          onPressed: _add,
        ),
        for (final w in _words)
          FabricCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Words(w.spoken, style: AppText.label.copyWith(fontSize: 28)),
                if (!w.verified) ...[
                  const _Unverified(),
                  const SizedBox(height: 10),
                  TailorButton(
                    icon: Icons.check_rounded,
                    label: context.t(T.correctWord),
                    onPressed: () async {
                      await _app.dictionary.markVerified(w.id);
                      if (mounted) await _load();
                    },
                  ),
                ],
                const SizedBox(height: 10),
                TailorButton(
                  icon: Icons.delete_rounded,
                  label: context.t(T.deleteWord),
                  look: ButtonLook.plain,
                  onPressed: () => _delete(w),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
