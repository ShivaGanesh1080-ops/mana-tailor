import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/calendar_date.dart';
import '../../data/models.dart';
import '../../flow/date_change_controller.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/contact_buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/measure_label.dart';
import '../widgets/order_card.dart';
import '../widgets/page_frame.dart';
import '../widgets/talk_frame.dart';
import '../widgets/words.dart';
import 'date_list_screen.dart';

/// Moves an order to another day, by voice or touch.
class DateChangeScreen extends StatefulWidget {
  const DateChangeScreen({super.key, this.order, this.heard});

  /// Null when the person still has to say which order.
  final OrderSummary? order;

  /// Something already said about [order].
  final String? heard;

  @override
  State<DateChangeScreen> createState() => _DateChangeScreenState();
}

class _DateChangeScreenState extends State<DateChangeScreen>
    with WidgetsBindingObserver {
  DateChangeController? _talk;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_begin());
  }

  Future<void> _begin() async {
    final talk = await AppScope.read(context)
        .newDateChange(onSaved: HapticFeedback.lightImpact);
    if (!mounted) return talk.dispose();
    setState(() => _talk = talk);
    unawaited(talk.start(about: widget.order, heard: widget.heard));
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

  Future<void> _calendar(DateChangeController talk) async {
    talk.quiet();
    final date = await Navigator.of(context).push<CalendarDate>(
      MaterialPageRoute(builder: (_) => DateListScreen(today: talk.today)),
    );
    if (date != null && mounted) await talk.pickDate(date);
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

  Widget _page(BuildContext context, DateChangeController talk) {
    final lang = context.lang;
    final order = talk.order;
    final today = talk.today;
    List<Widget> choices(List<OrderSummary> list) => [
      for (final o in list)
        OrderCard(order: o, today: today, onTap: () => talk.chooseOrder(o)),
    ];
    Widget orderLabel() => InfoLabel(
      icon: Icons.checkroom_rounded,
      label: order!.garment.name(lang),
      value: order.customer.name,
    );
    final (body, actions, mic) = switch (talk.step) {
      DateChangeStep.nothingOpen => (<Widget>[], <Widget>[], false),
      DateChangeStep.say => (
        [
          Words(
            context.t(T.changeDateHelp),
            style: AppText.body.copyWith(color: AppColors.inkSoft),
          ),
          ...choices(talk.open),
        ],
        <Widget>[],
        true,
      ),
      DateChangeStep.choose => (choices(talk.candidates), <Widget>[], true),
      DateChangeStep.date => (
        [
          orderLabel(),
          for (final (label, ahead) in const [(T.tomorrow, 1), (T.dayAfter, 2)])
            TailorButton(
              icon: Icons.event_available_rounded,
              label:
                  '${context.t(label)} – '
                  '${today.addDays(ahead).weekdayName(lang)}',
              onPressed: () => talk.pickDate(today.addDays(ahead)),
            ),
          TailorButton(
            icon: Icons.calendar_month_rounded,
            label: context.t(T.calendar),
            onPressed: () => _calendar(talk),
          ),
        ],
        <Widget>[],
        true,
      ),
      DateChangeStep.confirm => (
        [
          orderLabel(),
          InfoLabel(
            icon: Icons.history_rounded,
            label: context.t(T.oldDate),
            value: order!.deliveryDate.full(lang),
          ),
          if (talk.dates.length == 1)
            InfoLabel(
              icon: Icons.event_available_rounded,
              label: context.t(T.newDate),
              value: talk.dates.single.full(lang),
              onTap: talk.askDateAgain,
            )
          else
            for (final d in talk.dates)
              FabricCard(
                onTap: () => talk.pickDate(d),
                color: const Color(0xFFFFEFC9),
                thread: AppColors.maroon,
                child: Row(
                  children: [
                    const Icon(
                      Icons.touch_app_rounded,
                      size: 36,
                      color: AppColors.maroon,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Words(d.full(lang), style: AppText.display),
                    ),
                  ],
                ),
              ),
        ],
        [
          if (talk.dates.length == 1)
            ChoicePair.yesNo(
              context,
              onYes: talk.saving ? null : talk.approve,
              onNo: talk.saving ? null : talk.askDateAgain,
            ),
        ],
        true,
      ),
      DateChangeStep.done => (
        [
          NoticeCard(talk.dates.single.full(lang), kind: NoticeKind.info),
          orderLabel(),
          Words(context.t(T.tellCustomer), style: AppText.label),
          ContactButtons(
            customer: order!.customer,
            beforeOpening: talk.quiet,
            message: context.t(
              T.dateMessage(
                order.customer.name,
                order.garment.names,
                talk.dates.single,
                AppScope.of(context).shopName,
                changed: true,
              ),
            ),
          ),
        ],
        [
          TailorButton(
            icon: Icons.done_all_rounded,
            label: context.t(T.finished),
            look: ButtonLook.primary,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
        false,
      ),
    };
    return TalkFrame(
      key: ValueKey(talk.step),
      talk: talk,
      onBack: _back,
      mic: mic,
      body: body,
      actions: actions,
    );
  }
}
