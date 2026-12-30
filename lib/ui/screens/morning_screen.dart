import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../data/models.dart';
import '../../flow/morning_controller.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/contact_buttons.dart';
import '../widgets/order_card.dart';
import '../widgets/page_frame.dart';
import '../widgets/talk_frame.dart';
import '../widgets/words.dart';
import 'date_change_screen.dart';
import 'order_view_screen.dart';

/// Each morning: who comes today, and what is finished.
class MorningScreen extends StatefulWidget {
  const MorningScreen({super.key});

  @override
  State<MorningScreen> createState() => _MorningScreenState();
}

class _MorningScreenState extends State<MorningScreen>
    with WidgetsBindingObserver {
  late final MorningController _talk;
  final _contact = GlobalKey<ContactButtonsState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _talk = AppScope.read(context).newMorning(
      onMove: (o, heard) => _move(o, heard),
      onWhatsApp: (_) async => _contact.currentState?.whatsApp(),
      onSaved: HapticFeedback.lightImpact,
    );
    unawaited(_talk.start());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _talk.quiet();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _talk.dispose();
    super.dispose();
  }

  Future<void> _move(OrderSummary o, [String? heard]) async {
    _talk.quiet();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DateChangeScreen(order: o, heard: heard),
      ),
    );
    if (!mounted) return;
    // Moved to another day: go on with the next one.
    final now = await AppScope.read(context).orders.details(o.id);
    if (!mounted) return;
    if (now?.summary.deliveryDate != o.deliveryDate) await _talk.next();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _talk,
    builder: (context, _) {
      final app = AppScope.of(context);
      final o = _talk.current;
      Widget card(OrderSummary o) => OrderCard(
        order: o,
        today: _talk.today,
        onTap: () {
          _talk.quiet();
          Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => OrderViewScreen(orderId: o.id)),
          );
        },
      );
      return switch (_talk.step) {
        MorningStep.finished when o != null => TalkFrame(
          key: ValueKey(o.id),
          talk: _talk,
          body: [
            Words(
              '${_talk.number} / ${_talk.total}',
              style: AppText.body.copyWith(color: AppColors.inkSoft),
            ),
            card(o),
            TailorButton(
              icon: Icons.edit_calendar_rounded,
              label: context.t(T.changeDate),
              onPressed: () => _move(o),
            ),
          ],
          actions: [
            ChoicePair.yesNo(
              context,
              onYes: _talk.finished,
              onNo: _talk.next,
              yes: context.t(T.doReady),
              no: context.t(T.notYet),
              noIcon: Icons.hourglass_bottom_rounded,
            ),
          ],
        ),
        MorningStep.tell => TalkFrame(
          key: ValueKey((o!.id, 'tell')),
          talk: _talk,
          body: [
            Words(
              '${o.customer.name} – ${context.t(o.title)}',
              style: AppText.display,
            ),
            ContactButtons(
              key: _contact,
              customer: o.customer,
              payRupees: o.balance,
              beforeOpening: _talk.quiet,
              message: context.t(
                T.readyMessage(
                  o.customer.name,
                  o.title,
                  o.balance,
                  app.shopName,
                  upi: app.upiId,
                ),
              ),
            ),
          ],
          actions: [
            TailorButton(
              icon: Icons.arrow_forward_rounded,
              label: context.t(T.nextOrder),
              look: ButtonLook.primary,
              onPressed: _talk.next,
            ),
          ],
        ),
        _ => TalkFrame(
          key: const ValueKey('end'),
          talk: _talk,
          mic: false,
          body: [
            for (final (label, list) in [
              (T.dueToday, _talk.due),
              (T.overdue, _talk.late),
            ])
              if (list.isNotEmpty) ...[
                Heading(context.t(label)),
                for (final o in list)
                  Words(
                    '${o.customer.name} – ${context.t(o.title)}',
                    style: AppText.label,
                  ),
              ],
          ],
          actions: [
            TailorButton(
              icon: Icons.home_rounded,
              label: context.t(T.home),
              look: ButtonLook.primary,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      };
    },
  );
}
