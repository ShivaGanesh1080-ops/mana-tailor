import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../flow/conversation.dart';
import '../../l10n/texts.dart';
import 'buttons.dart';
import 'page_frame.dart';
import 'voice_panel.dart';

/// The page of a spoken conversation: question, microphone, contents, and the
/// main action at the bottom.
class TalkFrame extends StatelessWidget {
  const TalkFrame({
    super.key,
    required this.talk,
    required this.body,
    this.actions = const [],
    this.mic = true,
    this.largeMic = false,
    this.headerAction,
    this.title,
    this.onBack,
  });
  final Conversation talk;
  final List<Widget> body;
  final List<Widget> actions;
  final bool mic;
  final bool largeMic;
  final Widget? headerAction;

  /// Instead of the current question.
  final String? title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final notice = talk.notice;
    final panel = VoicePanel(
      phase: talk.phase,
      level: talk.level,
      partial: talk.partial,
      available: talk.canListen,
      onMic: talk.micPressed,
      large: largeMic,
    );
    final tight = PageFrame.isTight(context);
    return PageFrame(
      onBack: onBack,
      headerAction: headerAction,
      body: [
        Heading(title ?? context.t(talk.prompt)),
        if (notice != null) NoticeCard(context.t(notice)),
        if (mic && (largeMic || tight)) panel,
        ...body,
      ],
      bottom: [if (mic && !largeMic && !tight) panel, ...actions],
    );
  }
}

/// Two choices side by side, or one above the other for very large letters.
class ChoicePair extends StatelessWidget {
  const ChoicePair({super.key, required this.first, required this.second});
  final Widget Function({required bool narrow}) first;
  final Widget Function({required bool narrow}) second;

  /// Yes and No.
  factory ChoicePair.yesNo(
    BuildContext context, {
    required VoidCallback? onYes,
    required VoidCallback? onNo,
    String? yes,
    String? no,
    IconData noIcon = Icons.edit_rounded,
  }) => ChoicePair(
    first: ({required narrow}) => TailorButton(
      narrow: narrow,
      icon: Icons.check_rounded,
      label: yes ?? context.t(T.yes),
      look: ButtonLook.primary,
      onPressed: onYes,
    ),
    second: ({required narrow}) => TailorButton(
      narrow: narrow,
      icon: noIcon,
      label: no ?? context.t(T.no),
      look: ButtonLook.secondaryTall,
      onPressed: onNo,
    ),
  );

  @override
  Widget build(BuildContext context) => PageFrame.isTight(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            first(narrow: false),
            const SizedBox(height: 14),
            second(narrow: false),
          ],
        )
      : Row(
          children: [
            Expanded(child: first(narrow: true)),
            const SizedBox(width: 12),
            Expanded(child: second(narrow: true)),
          ],
        );
}
