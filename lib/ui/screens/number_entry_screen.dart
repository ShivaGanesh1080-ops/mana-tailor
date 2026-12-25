import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../config/app_config.dart';
import '../../core/rupees.dart';
import '../../core/voice/answer_parser.dart';
import '../../l10n/msg.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/keypad.dart';
import '../widgets/one_shot_mic.dart';
import '../widgets/page_frame.dart';
import '../widgets/voice_panel.dart';

/// "98480 22338"
String spacedMobile(String mobile) => mobile.length <= 5
    ? mobile
    : '${mobile.substring(0, 5)} ${mobile.substring(5)}';

/// Types or says one number. What was heard is only filled in; the person
/// still presses Save. Returns a ten-digit mobile as text, or rupees.
class NumberEntryScreen extends StatefulWidget {
  const NumberEntryScreen.mobile({super.key})
    : title = T.askMobile,
      money = false,
      initial = '',
      max = 0;

  const NumberEntryScreen.money({
    super.key,
    required this.title,
    this.initial = '',
    this.max = AppConfig.maxRupees,
  }) : money = true;

  final Msg title;
  final bool money;
  final String initial;
  final int max;

  @override
  State<NumberEntryScreen> createState() => _NumberEntryScreenState();
}

class _NumberEntryScreenState extends State<NumberEntryScreen> {
  late var _digits = widget.initial;
  late final OneShotMic _mic = OneShotMic(AppScope.read(context));
  Msg? _problem;

  /// A number was said or typed here. Until then the mic is offered, even
  /// beside the old amount.
  var _entered = false;

  /// Typing ends the listening, so late words cannot replace the keys.
  void _type(String digits) {
    _mic.cancel();
    setState(() {
      _digits = digits;
      _entered = digits.isNotEmpty;
      _problem = null;
    });
  }

  @override
  void dispose() {
    _mic.dispose();
    super.dispose();
  }

  Future<void> _listen() async {
    final heard = await _mic.press();
    if (heard == null || !mounted) return;
    final value = widget.money
        ? AnswerParser.rupees(heard.text)?.toString()
        : AnswerParser.mobile(heard.text);
    setState(() {
      _problem = value == null
          ? (widget.money ? T.amountUnclear : T.mobileUnclear)
          : null;
      if (value != null) {
        _digits = value;
        _entered = true;
      }
    });
  }

  String? get _result {
    if (!widget.money) return AnswerParser.normalizeMobile(_digits);
    final amount = int.tryParse(_digits) ?? 0;
    return amount > 0 && amount <= widget.max ? '$amount' : null;
  }

  @override
  Widget build(BuildContext context) {
    final amount = int.tryParse(_digits);
    final shown = widget.money
        ? (amount == null ? '₹' : Rupees.format(amount))
        : (_digits.isEmpty ? '—' : spacedMobile(_digits));
    final most = widget.money ? 7 : 10;
    return ListenableBuilder(
      listenable: _mic,
      builder: (context, _) {
        final problem = !_entered ? _mic.problem ?? _problem : null;
        final voice = VoicePanel(
          phase: _mic.phase,
          level: _mic.level,
          partial: _mic.partial,
          available: _mic.available,
          onMic: () => unawaited(_listen()),
        );
        return PageFrame(
          body: [
            Heading(context.t(widget.title)),
            if (problem != null)
              NoticeCard(context.t(problem))
            else
              FabricCard(
                child: SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(shown, style: AppText.number),
                  ),
                ),
              ),
            Keypad(
              eraseLabel: context.t(T.erase),
              onDigit: (d) {
                if (_digits.length < most) _type(_digits + d);
              },
              onErase: () {
                if (_digits.isEmpty) return;
                _type(_digits.substring(0, _digits.length - 1));
              },
            ),
            // Filled in already: it can be saved as it is, or said anew.
            if (!_entered && _digits.isNotEmpty) voice,
          ],
          bottom: [
            // One at a time, so that no number key is pushed out of sight.
            if (!_entered && _digits.isEmpty)
              voice
            else
              TailorButton(
                icon: Icons.check_rounded,
                label: context.t(T.save),
                look: ButtonLook.primary,
                onPressed: _result == null
                    ? null
                    : () => Navigator.pop(context, _result),
              ),
          ],
        );
      },
    );
  }
}
