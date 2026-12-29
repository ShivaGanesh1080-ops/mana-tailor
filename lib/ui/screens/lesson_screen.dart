import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../data/models.dart';
import '../../flow/lesson_controller.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/page_frame.dart';
import '../widgets/talk_frame.dart';
import '../widgets/words.dart';
import 'dictionary_screen.dart';

/// "Learn my voice": which words to practise.
class LessonsScreen extends StatelessWidget {
  const LessonsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) =>
        Navigator.of(context)
            .push<void>(MaterialPageRoute(builder: (_) => screen));
    return PageFrame(
      body: [
        Heading(context.t(T.teachMe)),
        Words(context.t(T.teachMeHelp), style: AppText.body),
        for (final (kind, label, icon) in const [
          (WordKind.field, T.lessonSizes, Icons.straighten_rounded),
          (WordKind.number, T.lessonNumbers, Icons.pin_rounded),
          (WordKind.garment, T.lessonGarments, Icons.checkroom_rounded),
          (WordKind.style, T.lessonStyles, Icons.auto_awesome_rounded),
        ])
          TailorButton(
            icon: icon,
            label: context.t(label),
            onPressed: () => open(LessonScreen(kind: kind)),
          ),
        TailorButton(
          icon: Icons.list_alt_rounded,
          label: context.t(T.teachWords),
          look: ButtonLook.plain,
          onPressed: () => open(const DictionaryScreen()),
        ),
      ],
    );
  }
}

/// One lesson, a word at a time.
class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.kind});
  final WordKind kind;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen>
    with WidgetsBindingObserver {
  LessonController? _lesson;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_begin());
  }

  Future<void> _begin() async {
    final app = AppScope.read(context);
    final lesson = await app.newLesson(widget.kind);
    if (!mounted) return lesson.dispose();
    lesson.addListener(() => app.setListen(lesson.listenReadiness));
    setState(() => _lesson = lesson);
    unawaited(lesson.start());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _lesson?.quiet();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lesson?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lesson = _lesson;
    if (lesson == null) return const PageFrame(body: []);
    return ListenableBuilder(
      listenable: lesson,
      builder: (context, _) => _page(context, lesson),
    );
  }

  Widget _page(BuildContext context, LessonController lesson) {
    if (lesson.isDone) {
      return TalkFrame(
        talk: lesson,
        mic: false,
        body: [
          for (final (i, w) in lesson.words.indexed)
            if (lesson.results[i] case final r?)
              Row(
                children: [
                  Icon(
                    r == LessonResult.learned
                        ? Icons.school_rounded
                        : Icons.check_circle_rounded,
                    color: AppColors.peacock,
                    size: 28,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Words(context.t(w.name), style: AppText.label),
                  ),
                ],
              ),
        ],
        actions: [
          TailorButton(
            icon: Icons.done_all_rounded,
            label: context.t(T.finished),
            look: ButtonLook.primary,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      );
    }
    final pending = lesson.pending;
    return TalkFrame(
      key: ValueKey((lesson.at, pending)),
      talk: lesson,
      headerAction: HeaderButton(
        icon: Icons.skip_next_rounded,
        label: context.t(T.skip),
        onPressed: lesson.next,
      ),
      body: [
        Words(
          context.t(T.stepOf(lesson.at + 1, lesson.words.length)),
          style: AppText.body.copyWith(color: AppColors.inkSoft),
        ),
        FabricCard(
          thread: AppColors.maroon,
          child: SizedBox(
            width: double.infinity,
            child: Words(
              context.t(lesson.current.name),
              style: AppText.display.copyWith(fontSize: 40),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        if (pending != null)
          FabricCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Words(context.t(T.heardLabel), style: AppText.body),
                Words(
                  '“$pending”',
                  style: AppText.label.copyWith(
                    fontSize: 28,
                    color: AppColors.peacock,
                  ),
                ),
              ],
            ),
          ),
        if (lesson.at > 0 && pending == null)
          TailorButton(
            icon: Icons.undo_rounded,
            label: context.t(lesson.words[lesson.at - 1].name),
            look: ButtonLook.plain,
            onPressed: lesson.before,
          ),
      ],
      actions: [
        if (pending != null)
          ChoicePair.yesNo(
            context,
            onYes: lesson.remember,
            onNo: lesson.sayAgain,
            no: context.t(T.sayItAgain),
            noIcon: Icons.replay_rounded,
          ),
      ],
    );
  }
}
