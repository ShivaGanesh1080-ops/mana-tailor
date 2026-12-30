import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/rupees.dart';
import '../../core/voice/shop_request.dart';
import '../../flow/assistant_controller.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/contact_buttons.dart';
import '../widgets/measure_label.dart';
import '../widgets/order_card.dart';
import '../widgets/talk_frame.dart';
import '../widgets/words.dart';
import 'date_change_screen.dart';
import 'order_flow_screen.dart';
import 'order_view_screen.dart';

/// Ask anything about the orders, or say what to do.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key, this.heard});

  /// Something already said on another page.
  final String? heard;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen>
    with WidgetsBindingObserver {
  AssistantController? _talk;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_begin());
  }

  Future<void> _begin() async {
    final talk = await AppScope.read(context).newAssistant(
      onSaved: HapticFeedback.lightImpact,
      onNewOrder: (heard) {
        if (!mounted) return;
        unawaited(
          Navigator.of(context).pushReplacement<void, void>(
            MaterialPageRoute(builder: (_) => OrderFlowScreen(heard: heard)),
          ),
        );
      },
      onChangeDate: (order, heard) {
        if (!mounted) return;
        unawaited(
          Navigator.of(context).pushReplacement<void, void>(
            MaterialPageRoute(
              builder: (_) => DateChangeScreen(order: order, heard: heard),
            ),
          ),
        );
      },
    );
    if (!mounted) return talk.dispose();
    setState(() => _talk = talk);
    unawaited(talk.start(heard: widget.heard));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _talk?.quiet();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _talk?.dispose();
    super.dispose();
  }

  void _back() {
    if (!(_talk?.goBack() ?? false)) Navigator.of(context).pop();
  }

  Future<void> _open(String orderId) async {
    _talk!.quiet();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => OrderViewScreen(orderId: orderId)),
    );
    // It may have been changed or deleted there.
    if (mounted) await _talk!.askAgain();
  }

  @override
  Widget build(BuildContext context) {
    final talk = _talk;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: talk == null
          ? const Scaffold()
          : ListenableBuilder(
              listenable: talk,
              builder: (context, _) => _page(context, talk),
            ),
    );
  }

  Widget _page(BuildContext context, AssistantController talk) {
    final app = AppScope.of(context);
    final d = talk.details;
    final cards = [
      for (final o in talk.shown)
        OrderCard(
          order: o,
          today: talk.today,
          onTap: switch (talk.step) {
            AssistantStep.choose => () => unawaited(talk.choose(o)),
            AssistantStep.answer => () => unawaited(_open(o.id)),
            _ => () {},
          },
        ),
    ];
    final deleting = talk.request?.kind == RequestKind.delete;
    return TalkFrame(
      key: ValueKey((talk.step, d?.summary.id, talk.tellCustomer)),
      talk: talk,
      onBack: _back,
      largeMic: talk.step == AssistantStep.ask,
      body: switch (talk.step) {
        AssistantStep.ask => [
          Words(context.t(T.forExample), style: AppText.label),
          for (final e in T.askExamples)
            Words(
              '“${context.t(e)}”',
              style: AppText.body.copyWith(color: AppColors.inkSoft),
            ),
        ],
        AssistantStep.choose || AssistantStep.confirm => cards,
        AssistantStep.answer => [
          if (talk.tellCustomer && d != null)
            ContactButtons(
              openNow: true,
              beforeOpening: talk.quiet,
              payRupees: d.balance,
              customer: d.summary.customer,
              message: context.t(
                T.readyMessage(
                  d.summary.customer.name,
                  d.summary.title,
                  d.balance,
                  app.shopName,
                  upi: app.upiId,
                ),
              ),
            ),
          if (talk.request?.kind case RequestKind.balance || RequestKind.pay
              when d != null)
            InfoLabel(
              icon: Icons.currency_rupee_rounded,
              label: context.t(T.balanceLabel),
              value: switch (d.balance) {
                null => context.t(T.noPriceYet),
                0 => context.t(T.allPaid),
                final b => Rupees.format(b),
              },
            ),
          if (talk.request?.kind == RequestKind.measures && d != null)
            for (final f in d.summary.garment.fields)
              if (d.values[f.code] case final v?)
                MeasureLabel(field: f, value: v, skipped: true, onTap: null),
          ...cards,
        ],
      },
      actions: [
        if (talk.step == AssistantStep.confirm)
          ChoicePair.yesNo(
            context,
            onYes: talk.saving ? null : talk.approve,
            onNo: talk.saving ? null : talk.askAgain,
            yes: deleting ? context.t(T.discard) : null,
            no: deleting ? context.t(T.keep) : null,
            noIcon: Icons.close_rounded,
          ),
      ],
    );
  }
}
