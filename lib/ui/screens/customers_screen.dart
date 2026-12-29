import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/voice/answer_parser.dart';
import '../../data/models.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/fabric.dart';
import '../widgets/one_shot_mic.dart';
import '../widgets/page_frame.dart';
import '../widgets/voice_panel.dart';
import '../widgets/words.dart';
import 'customer_screen.dart';
import 'number_entry_screen.dart';

/// Finds a customer by name or mobile number, spoken or typed.
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _text = TextEditingController();
  late final OneShotMic _mic = OneShotMic(AppScope.read(context));
  List<Customer>? _found;
  var _search = 0;

  @override
  void initState() {
    super.initState();
    _text.addListener(_look);
    unawaited(_run());
  }

  @override
  void dispose() {
    _text.dispose();
    _mic.dispose();
    super.dispose();
  }

  var _last = '';
  void _look() {
    if (_text.text == _last) return; // only the cursor moved
    _last = _text.text;
    unawaited(_run());
  }

  Future<void> _run() async {
    final mine = ++_search;
    final found = await AppScope.read(context).customers.search(_text.text);
    if (mounted && mine == _search) setState(() => _found = found);
  }

  Future<void> _listen() async {
    final heard = await _mic.press(
      hints: {for (final c in _found ?? const <Customer>[]) c.name}.toList(),
    );
    if (heard == null || !mounted) return;
    _text.text = AnswerParser.mobile(heard.text) ?? heard.text;
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    return ListenableBuilder(
      listenable: _mic,
      builder: (context, _) => PageFrame(
        lazy: true,
        body: [
          Heading(context.t(T.customers)),
          VoicePanel(
            phase: _mic.phase,
            level: _mic.level,
            partial: _mic.partial,
            available: _mic.available,
            onMic: () => unawaited(_listen()),
          ),
          if (_mic.problem case final p?) NoticeCard(context.t(p)),
          FabricCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: TextField(
              controller: _text,
              textInputAction: TextInputAction.search,
              style: AppText.label.copyWith(fontSize: 26),
              decoration: InputDecoration(
                border: InputBorder.none,
                maintainHintSize: false,
                hint: Words(
                  context.t(T.findCustomer),
                  style: AppText.body.copyWith(color: AppColors.inkSoft),
                ),
                icon: const Icon(
                  Icons.search_rounded,
                  size: 32,
                  color: AppColors.maroon,
                ),
              ),
            ),
          ),
          if (_found?.isEmpty ?? false)
            Words(context.t(T.nobodyFound), style: AppText.label),
          for (final c in _found ?? const <Customer>[])
            FabricCard(
              key: ValueKey(c.id),
              onTap: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => CustomerScreen(id: c.id)),
                );
                await _run();
              },
              child: Row(
                children: [
                  const Icon(
                    Icons.person_rounded,
                    size: 40,
                    color: AppColors.maroon,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Words(
                          c.name,
                          style: AppText.label.copyWith(fontSize: 26),
                        ),
                        Words(
                          c.mobile == null
                              ? context.t(T.noMobile)
                              : spacedMobile(c.mobile!),
                          style: AppText.body,
                        ),
                        if (c.lastOrderDate case final d?)
                          Words(
                            '${context.t(T.lastOrder)}: '
                            '${c.lastGarment?.name(lang) ?? ''}, '
                            '${d.dayMonth(lang)} ${d.year}',
                            style: AppText.body,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
