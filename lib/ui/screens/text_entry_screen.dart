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
  });
  final Msg title;
  final Msg? help;
  final String initial;

  @override
  State<TextEntryScreen> createState() => _TextEntryScreenState();
}

class _TextEntryScreenState extends State<TextEntryScreen> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final text = _text.text.trim();
    if (text.isNotEmpty) Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    body: [
      Heading(context.t(widget.title)),
      if (widget.help case final help?)
        Words(context.t(help), style: AppText.body),
      FabricCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: TextField(
          controller: _text,
          autofocus: true,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.words,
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
