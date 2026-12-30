import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../l10n/msg.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/page_frame.dart';
import '../widgets/words.dart';

/// Types one short text. Returns it without spaces around it, never empty.
class TextEntryScreen extends StatefulWidget {
  const TextEntryScreen({
    super.key,
    required this.title,
    this.help,
    this.initial = '',
    this.keyboard,
    this.clean,
    this.problem,
  });
  final Msg title;
  final Msg? help;
  final String initial;
  final TextInputType? keyboard;

  /// Tidies what was typed; null when it cannot be right, and [problem] is
  /// shown.
  final String? Function(String)? clean;
  final Msg? problem;

  @override
  State<TextEntryScreen> createState() => _TextEntryScreenState();
}

class _TextEntryScreenState extends State<TextEntryScreen> {
  late final _text = TextEditingController(text: widget.initial);

  var _wrong = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    final clean = widget.clean == null ? text : widget.clean!(text);
    if (clean == null) {
      setState(() => _wrong = true);
    } else {
      Navigator.pop(context, clean);
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    body: [
      Heading(context.t(widget.title)),
      if (widget.help case final help?)
        Words(context.t(help), style: AppText.body),
      if (_wrong)
        if (widget.problem case final problem?) NoticeCard(context.t(problem)),
      FabricCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: TextField(
          controller: _text,
          autofocus: true,
          textInputAction: TextInputAction.done,
          keyboardType: widget.keyboard,
          autocorrect: widget.keyboard == null,
          textCapitalization: widget.keyboard == null
              ? TextCapitalization.words
              : TextCapitalization.none,
          onSubmitted: (_) => _save(),
          style: AppText.label.copyWith(fontSize: 28),
          decoration: const InputDecoration(
            border: InputBorder.none,
            icon: Icon(Icons.edit_rounded, size: 30, color: AppColors.maroon),
          ),
        ),
      ),
    ],
    bottom: [
      ListenableBuilder(
        listenable: _text,
        builder: (context, _) => TailorButton(
          icon: Icons.check_rounded,
          label: context.t(T.save),
          look: ButtonLook.primary,
          onPressed: _text.text.trim().isEmpty ? null : _save,
        ),
      ),
    ],
  );
}
