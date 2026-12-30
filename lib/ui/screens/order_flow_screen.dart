import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/calendar_date.dart';
import '../../core/rupees.dart';
import '../../core/voice/styles.dart';
import '../../data/models.dart';
import '../../flow/order_draft.dart';
import '../../flow/order_flow_controller.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/cloth_chip.dart';
import '../widgets/fabric.dart';
import '../widgets/garment_glyph.dart';
import '../widgets/inch_text.dart';
import '../widgets/keypad.dart';
import '../widgets/knot.dart';
import '../widgets/measure_label.dart';
import '../widgets/page_frame.dart';
import '../widgets/stitch_progress.dart';
import '../widgets/talk_frame.dart';
import 'assistant_screen.dart';
import 'date_list_screen.dart';
import 'designs_screen.dart';
import 'number_entry_screen.dart';
import 'tape_picker_screen.dart';
import '../widgets/words.dart';

/// Takes one order from the customer's name to the saved delivery date.
class OrderFlowScreen extends StatefulWidget {
  const OrderFlowScreen({super.key, this.resume, this.heard});
  final OrderDraft? resume;

  /// The first sentence, already said on another page.
  final String? heard;

  @override
  State<OrderFlowScreen> createState() => _OrderFlowScreenState();
}

class _OrderFlowScreenState extends State<OrderFlowScreen>
    with WidgetsBindingObserver {
  OrderFlowController? _flow;
  final _text = TextEditingController();
  var _digits = '';
  OrderStep? _shownStep;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_begin());
  }

  Future<void> _begin() async {
    final app = AppScope.read(context);
    final flow = await app.newOrderFlow(
      resume: widget.resume,
      onSaved: HapticFeedback.lightImpact,
      onRequest: (heard) {
        if (!mounted) return;
        unawaited(
          Navigator.of(context).pushReplacement<void, void>(
            MaterialPageRoute(builder: (_) => AssistantScreen(heard: heard)),
          ),
        );
      },
    );
    if (!mounted) {
      flow.dispose();
      return;
    }
    flow.addListener(_onFlow);
    setState(() => _flow = flow);
    unawaited(flow.start(heard: widget.heard));
  }

  void _onFlow() {
    final flow = _flow!;
    AppScope.read(context).setListen(flow.listenReadiness);
    if (flow.step == OrderStep.finished) {
      Navigator.of(context).pop();
      return;
    }
    if (flow.step != _shownStep) {
      _shownStep = flow.step;
      _digits = '';
      _text.text = switch (flow.step) {
        OrderStep.name => flow.draft.name,
        OrderStep.style => flow.draft.styleName ?? '',
        _ => '',
      };
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _flow?.quiet();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flow
      ?..removeListener(_onFlow)
      ..dispose();
    _text.dispose();
    super.dispose();
  }

  void _back() {
    if (!(_flow?.goBack() ?? false)) Navigator.of(context).pop();
  }

  Future<void> _openTape(MeasureField field) async {
    final flow = _flow!..quiet();
    final result = await Navigator.of(context).push<TapeResult>(
      MaterialPageRoute(
        builder: (_) => TapePickerScreen(
          field: field,
          initial: flow.draft.values[field.code]?.eighths,
        ),
      ),
    );
    if (!mounted) return;
    switch (result) {
      case TapeValue(:final eighths):
        await flow.setByTouch(field, eighths);
      case TapeNotNeeded():
        await flow.skipField(field);
      case null:
        break;
    }
  }

  Future<void> _openCalendar() async {
    final flow = _flow!..quiet();
    final date = await Navigator.of(context).push<CalendarDate>(
      MaterialPageRoute(builder: (_) => DateListScreen(today: flow.today)),
    );
    if (date != null && mounted) await flow.pickDate(date);
  }

  Future<void> _pickDesign(OrderFlowController flow) async {
    flow.quiet();
    final design = await Navigator.of(context).push<Design>(
      MaterialPageRoute(
        builder: (_) => DesignsScreen(pick: flow.draft.garment),
      ),
    );
    if (design != null && mounted) await flow.chooseDesign(design);
  }

  Future<void> _photo(PhotoKind kind, {required bool camera}) async {
    final flow = _flow!..quiet();
    try {
      final name = await AppScope.read(context)
          .addPhoto(flow.orderId!, kind, camera: camera);
      if (name != null && mounted) flow.photoAdded(kind, name);
    } on Object catch (e, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack));
      if (mounted) flow.photoFailed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final flow = _flow;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: flow == null
          ? const Scaffold()
          : ListenableBuilder(
              listenable: flow,
              builder: (context, _) => _page(context, flow),
            ),
    );
  }

  Widget _page(BuildContext context, OrderFlowController flow) {
    if (flow.rangeQuestion != null) return _rangePage(context, flow);
    if (flow.unknownWord != null) return _unknownPage(context, flow);
    return switch (flow.step) {
      OrderStep.name => _namePage(context, flow),
      OrderStep.customerMatch => _matchPage(context, flow),
      OrderStep.garment => _garmentPage(context, flow),
      OrderStep.newGarment => _newGarmentPage(context, flow),
      OrderStep.newSizes => _sizesPage(context, flow),
      OrderStep.style => _stylePage(context, flow),
      OrderStep.reuse => _reusePage(context, flow),
      OrderStep.measure => _measurePage(context, flow),
      OrderStep.review || OrderStep.correct => _reviewPage(context, flow),
      OrderStep.delivery => _deliveryPage(context, flow),
      OrderStep.saved || OrderStep.finished => _savedPage(context, flow),
      OrderStep.mobile => _mobilePage(context, flow),
      OrderStep.design => _designPage(context, flow),
      OrderStep.price || OrderStep.advance => _moneyPage(context, flow),
      OrderStep.photos => _photosPage(context, flow),
    };
  }

  // --------------------------------------------------------------- shared

  Widget _frame(
    OrderFlowController flow, {
    required List<Widget> body,
    List<Widget> actions = const [],
    bool mic = true,
    bool largeMic = false,
    Widget? headerAction,
    String? title,
  }) {
    return TalkFrame(
      key: ValueKey((
        flow.step,
        flow.rangeQuestion,
        flow.unknownWord,
        flow.newGarment,
        flow.suggestedPrice,
      )),
      talk: flow,
      onBack: _back,
      headerAction: headerAction,
      title: title,
      mic: mic,
      largeMic: largeMic,
      top: _progress(flow),
      body: body,
      actions: actions,
    );
  }

  static const _stages = [
    Icons.person_rounded,
    Icons.checkroom_rounded,
    Icons.straighten_rounded,
    Icons.currency_rupee_rounded,
    Icons.checklist_rounded,
    Icons.event_rounded,
  ];

  /// Where in the order we are, until it is saved.
  Widget? _progress(OrderFlowController flow) {
    if (flow.isSaved || PageFrame.isTight(context)) return null;
    final at = switch (flow.step) {
      OrderStep.name || OrderStep.customerMatch => 0,
      OrderStep.garment || OrderStep.newGarment || OrderStep.newSizes => 1,
      OrderStep.reuse || OrderStep.measure => 2,
      OrderStep.price when flow.draft.deliveryDate == null => 3,
      OrderStep.delivery => 5,
      _ => 4,
    };
    return StitchProgress(icons: _stages, at: at);
  }

  Widget _yesNo(
    OrderFlowController flow, {
    required VoidCallback onYes,
    required VoidCallback onNo,
  }) => ChoicePair.yesNo(
    context,
    onYes: flow.saving ? null : onYes,
    onNo: flow.saving ? null : onNo,
  );

  Widget _skipAction(OrderFlowController flow) => HeaderButton(
    icon: Icons.skip_next_rounded,
    label: context.t(T.skip),
    onPressed: flow.skipExtra,
  );

  Widget _field(
    String hint,
    OrderFlowController flow, {
    int lines = 1,
    ValueChanged<String>? onSubmitted,
  }) => FabricCard(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
    child: TextField(
      controller: _text,
      onTap: flow.quiet,
      minLines: lines,
      maxLines: lines == 1 ? 1 : 5,
      textCapitalization: TextCapitalization.words,
      textInputAction: lines == 1 ? TextInputAction.done : null,
      onSubmitted: lines == 1 ? onSubmitted ?? flow.submitName : null,
      style: AppText.label.copyWith(fontSize: 28),
      decoration: InputDecoration(
        border: InputBorder.none,
        maintainHintSize: false,
        hint: Words(
          hint,
          style: AppText.body.copyWith(color: AppColors.inkSoft),
        ),
        icon: const Icon(Icons.edit_rounded, size: 30, color: AppColors.maroon),
      ),
    ),
  );

  // ---------------------------------------------------------------- steps

  Widget _namePage(BuildContext context, OrderFlowController flow) => _frame(
    flow,
    largeMic: true,
    body: [
      Words(
        context.t(T.sayAllAtOnce),
        style: AppText.body.copyWith(color: AppColors.inkSoft),
        textAlign: TextAlign.center,
      ),
      _field(context.t(T.typeName), flow),
    ],
    actions: [
      TailorButton(
        icon: Icons.arrow_forward_rounded,
        label: context.t(T.next),
        look: ButtonLook.primary,
        onPressed: () => flow.submitName(_text.text),
      ),
    ],
  );

  Widget _matchPage(BuildContext context, OrderFlowController flow) {
    final lang = context.lang;
    return _frame(
      flow,
      body: [
        for (final c in flow.matches)
          FabricCard(
            onTap: () => flow.chooseCustomer(c),
            child: Row(
              children: [
                const Icon(
                  Icons.person_rounded,
                  size: 44,
                  color: AppColors.maroon,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Words(
                        c.name,
                        style: AppText.label.copyWith(fontSize: 28),
                      ),
                      Words(
                        c.mobile ?? context.t(T.noMobile),
                        style: AppText.label,
                      ),
                      if (c.lastOrderDate case final d?)
                        Words(
                          '${context.t(T.lastOrder)}: '
                          '${c.lastTitle?.of(lang) ?? ''}, '
                          '${d.dayMonth(lang)} ${d.year}',
                          style: AppText.body,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        TailorButton(
          icon: Icons.person_add_alt_1_rounded,
          label: context.t(T.newCustomer),
          onPressed: () => flow.chooseCustomer(null),
        ),
      ],
    );
  }

  Widget _garmentPage(BuildContext context, OrderFlowController flow) => _frame(
    flow,
    body: [
      Words(
        context.t(T.garmentHelp),
        style: AppText.body.copyWith(color: AppColors.inkSoft),
      ),
      for (final g in flow.garments)
        FabricCard(
          onTap: () => flow.chooseGarment(g),
          child: Row(
            children: [
              GarmentGlyph(code: g.code),
              const SizedBox(width: 18),
              Expanded(
                child: Words(g.name(context.lang), style: AppText.display),
              ),
            ],
          ),
        ),
      TailorButton(
        icon: Icons.add_rounded,
        label: context.t(T.newGarment),
        look: ButtonLook.plain,
        onPressed: () {
          _text.clear();
          flow.askNewGarment('');
        },
      ),
    ],
  );

  /// Something was said that is no garment yet: a new kind, another word for
  /// one of ours, or misheard.
  Widget _newGarmentPage(BuildContext context, OrderFlowController flow) {
    final name = flow.newGarment ?? '';
    if (name.isEmpty) {
      return _frame(
        flow,
        body: [
          _field(
            context.t(T.newGarment),
            flow,
            onSubmitted: flow.askNewGarment,
          ),
        ],
        actions: [
          TailorButton(
            icon: Icons.arrow_forward_rounded,
            label: context.t(T.next),
            look: ButtonLook.primary,
            onPressed: () => flow.askNewGarment(_text.text),
          ),
        ],
      );
    }
    return _frame(
      flow,
      body: [
        FabricCard(
          child: Row(
            children: [
              const GarmentGlyph(code: '', size: 64),
              const SizedBox(width: 14),
              Expanded(child: Words(name, style: AppText.display)),
            ],
          ),
        ),
        TailorButton(
          icon: Icons.replay_rounded,
          label: context.t(T.sayAgain),
          onPressed: flow.sayGarmentAgain,
        ),
        Words(context.t(T.itMeans), style: AppText.label),
        for (final g in flow.garments)
          TailorButton(
            icon: Icons.checkroom_rounded,
            label: g.name(context.lang),
            look: ButtonLook.plain,
            onPressed: () => flow.teachGarment(g),
          ),
      ],
      actions: [
        TailorButton(
          icon: Icons.check_rounded,
          label: context.t(T.yesNewGarment),
          look: ButtonLook.primary,
          onPressed: flow.acceptNewGarment,
        ),
      ],
    );
  }

  Widget _sizesPage(BuildContext context, OrderFlowController flow) => _frame(
    flow,
    body: [
      Words(
        context.t(T.saySizes),
        style: AppText.body.copyWith(color: AppColors.inkSoft),
      ),
      Wrap(
        spacing: 10,
        runSpacing: 12,
        children: [
          for (final f in flow.knownSizes)
            ClothChip(
              label: f.name(context.lang),
              selected: flow.chosenSizes.contains(f.code),
              onTap: () => flow.toggleSize(f),
            ),
        ],
      ),
    ],
    actions: [
      TailorButton(
        icon: Icons.arrow_forward_rounded,
        label: flow.chosenSizes.isEmpty
            ? context.t(T.next)
            : '${context.t(T.next)} (${flow.chosenSizes.length})',
        look: ButtonLook.primary,
        onPressed: flow.chosenSizes.isEmpty || flow.saving
            ? null
            : flow.sizesChosen,
      ),
    ],
  );

  Widget _stylePage(BuildContext context, OrderFlowController flow) => _frame(
    flow,
    body: [
      _field(
        context.t(T.typeStyle),
        flow,
        onSubmitted: (text) => flow.submitStyle(text),
      ),
      Wrap(
        spacing: 10,
        runSpacing: 12,
        children: [
          ClothChip(
            label: context.t(T.noStyle),
            icon: Icons.block_rounded,
            onTap: () => flow.submitStyle(''),
          ),
          for (final s in flow.styleChoices)
            ClothChip(
              label: s,
              selected: s == flow.draft.styleName,
              onTap: () => flow.submitStyle(s),
            ),
        ],
      ),
    ],
    actions: [
      TailorButton(
        icon: Icons.check_rounded,
        label: context.t(T.save),
        look: ButtonLook.primary,
        onPressed: () => flow.submitStyle(_text.text),
      ),
    ],
  );

  /// Last time's price for the same style, to accept or to replace.
  Widget _samePricePage(BuildContext context, OrderFlowController flow) =>
      _frame(
        flow,
        headerAction: _laterAction(flow),
        body: [
          FabricCard(
            child: Column(
              children: [
                Words(
                  context.t(flow.draft.title!),
                  style: AppText.display,
                  textAlign: TextAlign.center,
                ),
                Words(context.t(T.lastPriceLabel), style: AppText.body),
                Words(
                  Rupees.format(flow.suggestedPrice!),
                  style: AppText.number.copyWith(fontSize: 56),
                ),
              ],
            ),
          ),
        ],
        actions: [
          ChoicePair.yesNo(
            context,
            onYes: () => flow.submitRupees(flow.suggestedPrice!),
            onNo: flow.otherPrice,
            no: context.t(T.newPrice),
          ),
        ],
      );

  Widget _laterAction(OrderFlowController flow) => HeaderButton(
    icon: Icons.schedule_rounded,
    label: context.t(T.priceLater),
    onPressed: flow.skipExtra,
  );

  List<Widget> _measureLabels(OrderFlowController flow) => [
    for (final f in flow.draft.garment!.fields)
      MeasureLabel(
        key: ValueKey(f.code),
        field: f,
        value: flow.draft.values[f.code],
        skipped: flow.draft.skipped.contains(f.code),
        asking: flow.asking?.code == f.code,
        onTap: () => _openTape(f),
      ),
  ];

  Widget _reusePage(BuildContext context, OrderFlowController flow) => _frame(
    flow,
    body: [
      for (final f in flow.draft.garment!.fields)
        if (flow.oldMeasures[f.code] case final v?)
          MeasureLabel(field: f, value: v, skipped: false, onTap: null),
    ],
    actions: [
      ChoicePair.yesNo(
        context,
        onYes: flow.useOldMeasures,
        onNo: flow.takeNewMeasures,
        no: context.t(T.newMeasures),
        noIcon: Icons.straighten_rounded,
      ),
    ],
  );

  Widget _measurePage(BuildContext context, OrderFlowController flow) {
    final missing = flow.draft.missing;
    return _frame(
      flow,
      body: [
        ..._measureLabels(flow),
        if (missing.isNotEmpty)
          TailorButton(
            icon: Icons.do_not_disturb_on_outlined,
            label: context.t(T.noneLeft),
            look: ButtonLook.plain,
            onPressed: flow.skipMissing,
          ),
      ],
      actions: [
        TailorButton(
          icon: missing.isEmpty
              ? Icons.checklist_rounded
              : Icons.straighten_rounded,
          label: missing.isEmpty
              ? context.t(T.seeAll)
              : '${context.t(T.next)}: '
                    '${missing.first.name(context.lang)}',
          look: ButtonLook.primary,
          onPressed: missing.isEmpty
              ? flow.measuresDone
              : () => _openTape(missing.first),
        ),
      ],
    );
  }

  Widget _rangePage(BuildContext context, OrderFlowController flow) {
    final q = flow.rangeQuestion!;
    return _frame(
      flow,
      mic: false,
      body: [
        NoticeCard(context.t(T.unusual)),
        FabricCard(
          child: Column(
            children: [
              Words(q.field.name(context.lang), style: AppText.display),
              InchText(q.eighths, size: 64, color: AppColors.overdue),
              const SizedBox(height: 10),
              Words('${context.t(T.usual)}:', style: AppText.body),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  InchText(q.field.minEighths, size: 26, color: AppColors.ink),
                  Words('  –  ', style: AppText.label),
                  InchText(q.field.maxEighths, size: 26, color: AppColors.ink),
                ],
              ),
            ],
          ),
        ),
      ],
      actions: [
        TailorButton(
          icon: Icons.edit_rounded,
          label: context.t(T.change),
          look: ButtonLook.primary,
          onPressed: flow.rejectRange,
        ),
        TailorButton(
          icon: Icons.check_rounded,
          label: context.t(T.yesRight),
          onPressed: flow.confirmRange,
        ),
      ],
    );
  }

  Widget _unknownPage(BuildContext context, OrderFlowController flow) {
    final word = flow.unknownWord!;
    return _frame(
      flow,
      mic: false,
      body: [
        Align(
          alignment: Alignment.centerLeft,
          child: InchText(word.eighths!, size: 48),
        ),
        for (final f in flow.draft.garment!.fields)
          TailorButton(
            icon: Icons.straighten_rounded,
            label: f.name(context.lang),
            look: ButtonLook.plain,
            onPressed: () => flow.teachUnknown(f),
          ),
      ],
      actions: [
        TailorButton(
          icon: Icons.close_rounded,
          label: context.t(T.noneOfThese),
          onPressed: flow.dismissUnknown,
        ),
      ],
    );
  }

  Widget _reviewPage(BuildContext context, OrderFlowController flow) {
    final lang = context.lang;
    final correcting = flow.step == OrderStep.correct;
    final draft = flow.draft;
    return _frame(
      flow,
      headerAction: correcting
          ? null
          : HeaderButton(
              icon: Icons.volume_up_rounded,
              label: context.t(T.readAgain),
              onPressed: flow.readAgain,
            ),
      body: [
        InfoLabel(
          icon: Icons.person_rounded,
          label: context.t(T.nameLabel),
          value: draft.name,
          onTap: flow.correctName,
        ),
        InfoLabel(
          icon: Icons.checkroom_rounded,
          label: context.t(T.garmentLabel),
          value: draft.garment!.name(lang),
          onTap: flow.correctGarment,
        ),
        InfoLabel(
          icon: Icons.auto_awesome_rounded,
          label: context.t(T.styleLabel),
          value: switch (draft.styleName ?? '') {
            '' => context.t(T.noStyle),
            final s => StyleBook.show(s, lang),
          },
          onTap: flow.correctStyle,
        ),
        InfoLabel(
          icon: Icons.sell_rounded,
          label: context.t(T.priceLabel),
          value: switch (draft.price) {
            final p? => Rupees.format(p),
            null => context.t(T.setPrice),
          },
          onTap: flow.correctPrice,
        ),
        if (draft.deliveryDate != null || draft.dateChoices.isNotEmpty)
          InfoLabel(
            icon: Icons.event_rounded,
            label: context.t(T.delivery),
            value: [
              ?draft.deliveryDate,
              ...draft.dateChoices,
            ].map((d) => d.full(lang)).join(' / '),
            onTap: flow.correctDate,
          ),
        if (draft.mobile case final m?)
          InfoLabel(
            icon: Icons.phone_rounded,
            label: context.t(T.mobileLabel),
            value: spacedMobile(m),
            onTap: flow.correctMobile,
          ),
        if (draft.advance case final a?)
          InfoLabel(
            icon: Icons.payments_rounded,
            label: context.t(T.advanceLabel),
            value: Rupees.format(a),
            onTap: flow.correctAdvance,
          ),
        ..._measureLabels(flow),
      ],
      actions: [
        if (correcting)
          TailorButton(
            icon: Icons.volume_up_rounded,
            label: context.t(T.readAgain),
            onPressed: flow.readAgain,
          )
        else
          _yesNo(flow, onYes: flow.approve, onNo: flow.reject),
      ],
    );
  }

  Widget _deliveryPage(BuildContext context, OrderFlowController flow) {
    final options = flow.dateOptions;
    if (flow.saveFailed) {
      return _frame(
        flow,
        mic: false,
        body: [_dateCard(flow.draft.deliveryDate!)],
        actions: [
          TailorButton(
            icon: Icons.refresh_rounded,
            label: context.t(T.tryAgain),
            look: ButtonLook.primary,
            onPressed: flow.retrySave,
          ),
        ],
      );
    }
    return _frame(
      flow,
      body: [
        if (options.isEmpty) ...[
          for (final (label, ahead) in const [(T.tomorrow, 1), (T.dayAfter, 2)])
            TailorButton(
              icon: Icons.event_available_rounded,
              label:
                  '${context.t(label)} – '
                  '${flow.today.addDays(ahead).weekdayName(context.lang)}',
              onPressed: () => flow.pickDate(flow.today.addDays(ahead)),
            ),
          TailorButton(
            icon: Icons.calendar_month_rounded,
            label: context.t(T.calendar),
            onPressed: _openCalendar,
          ),
        ] else ...[
          for (final d in options)
            _dateCard(
              d,
              onTap: options.length == 2 && !flow.saving
                  ? () => flow.chooseDate(d)
                  : null,
            ),
          TailorButton(
            icon: Icons.edit_calendar_rounded,
            label: context.t(T.otherDate),
            look: ButtonLook.plain,
            onPressed: flow.askDateAgain,
          ),
        ],
      ],
      actions: [
        if (options.length == 1)
          TailorButton(
            icon: Icons.check_rounded,
            label: context.t(T.yes),
            look: ButtonLook.primary,
            onPressed: flow.saving
                ? null
                : () => flow.chooseDate(options.single),
          ),
      ],
    );
  }

  Widget _dateCard(CalendarDate d, {VoidCallback? onTap}) => FabricCard(
    onTap: onTap,
    color: onTap == null ? AppColors.cloth : const Color(0xFFFFEFC9),
    thread: AppColors.maroon,
    semanticLabel: d.full(context.lang),
    child: ExcludeSemantics(
      child: Row(
        children: [
          if (onTap != null) ...[
            const Icon(
              Icons.touch_app_rounded,
              size: 36,
              color: AppColors.maroon,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Words(
                  d.weekdayName(context.lang),
                  style: AppText.label.copyWith(fontSize: 26),
                ),
                Words(d.dayMonth(context.lang), style: AppText.number),
                Words('${d.year}', style: AppText.label),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _savedPage(BuildContext context, OrderFlowController flow) => _frame(
    flow,
    mic: false,
    title: '',
    body: [
      const Center(child: KnotAnimation()),
      Semantics(
        liveRegion: true,
        child: Words(
          context.t(T.saved),
          textAlign: TextAlign.center,
          style: AppText.display.copyWith(
            fontSize: 42,
            color: AppColors.peacock,
          ),
        ),
      ),
      InfoLabel(
        icon: Icons.checkroom_rounded,
        label: flow.draft.name,
        value: [
          context.t(flow.draft.title!),
          if (flow.price case final p?) Rupees.format(p),
        ].join(' – '),
      ),
      InfoLabel(
        icon: Icons.event_available_rounded,
        label: context.t(T.delivery),
        value: flow.draft.deliveryDate!.full(context.lang),
      ),
      if (flow.mobile case final m?)
        InfoLabel(
          icon: Icons.phone_rounded,
          label: context.t(T.mobileLabel),
          value: spacedMobile(m),
        ),
      TailorButton(
        icon: Icons.edit_rounded,
        label: context.t(T.change),
        onPressed: flow.changeSaved,
      ),
      TailorButton(
        icon: Icons.home_rounded,
        label: context.t(T.enough),
        look: ButtonLook.plain,
        onPressed: flow.finish,
      ),
    ],
    actions: [
      TailorButton(
        icon: Icons.playlist_add_rounded,
        label: context.t(T.addMore),
        look: ButtonLook.primary,
        onPressed: flow.addDetails,
      ),
    ],
  );

  // -------------------------------------------------------- extra details

  /// A value heard by voice, waiting for "సరే".
  Widget _pendingPage(OrderFlowController flow, String value) => _frame(
    flow,
    headerAction: _skipAction(flow),
    body: [
      FabricCard(
        child: Words(value, style: AppText.number, textAlign: TextAlign.center),
      ),
    ],
    actions: [
      _yesNo(
        flow,
        onYes: flow.confirmPending,
        onNo: () {
          _digits = '';
          flow.rejectPending();
        },
      ),
    ],
  );

  Widget _bigEntry(String shown) => FabricCard(
    child: SizedBox(
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(shown.isEmpty ? '—' : shown, style: AppText.number),
      ),
    ),
  );

  Widget _keypad(OrderFlowController flow, int maxDigits) => Keypad(
    eraseLabel: context.t(T.erase),
    onDigit: (d) {
      flow.quiet();
      if (_digits.length < maxDigits) setState(() => _digits += d);
    },
    onErase: () {
      flow.quiet();
      if (_digits.isNotEmpty) {
        setState(() => _digits = _digits.substring(0, _digits.length - 1));
      }
    },
  );

  // On the number pages the microphone gives way to Save with the first digit
  // typed. Together they would hide the 0 key on many phones.

  Widget _mobilePage(BuildContext context, OrderFlowController flow) {
    final pending = flow.pendingText;
    if (pending != null) return _pendingPage(flow, spacedMobile(pending));
    return _frame(
      flow,
      headerAction: _skipAction(flow),
      mic: _digits.isEmpty,
      body: [_bigEntry(spacedMobile(_digits)), _keypad(flow, 10)],
      actions: [
        if (_digits.isNotEmpty)
          TailorButton(
            icon: Icons.check_rounded,
            label: context.t(T.save),
            look: ButtonLook.primary,
            onPressed: _digits.length == 10 && !flow.saving
                ? () => flow.submitText(_digits)
                : null,
          ),
      ],
    );
  }

  Widget _designPage(BuildContext context, OrderFlowController flow) {
    final pending = flow.pendingText;
    if (pending != null) return _pendingPage(flow, pending);
    return _frame(
      flow,
      largeMic: true,
      headerAction: _skipAction(flow),
      body: [
        _field(context.t(T.typeDesign), flow, lines: 2),
        TailorButton(
          icon: Icons.photo_library_rounded,
          label: context.t(T.fromDesigns),
          onPressed: flow.saving ? null : () => _pickDesign(flow),
        ),
      ],
      actions: [
        TailorButton(
          icon: Icons.check_rounded,
          label: context.t(T.save),
          look: ButtonLook.primary,
          onPressed: flow.saving ? null : () => flow.submitText(_text.text),
        ),
      ],
    );
  }

  Widget _moneyPage(BuildContext context, OrderFlowController flow) {
    final pending = flow.pendingRupees;
    if (pending != null) return _pendingPage(flow, Rupees.format(pending));
    if (flow.suggestedPrice != null) return _samePricePage(context, flow);
    final amount = int.tryParse(_digits);
    final price = flow.price;
    return _frame(
      flow,
      headerAction: flow.step == OrderStep.price && !flow.isSaved
          ? _laterAction(flow)
          : _skipAction(flow),
      mic: _digits.isEmpty,
      body: [
        _bigEntry(amount == null ? '₹' : Rupees.format(amount)),
        _keypad(flow, 7),
        if (flow.step == OrderStep.advance && price != null) ...[
          Words(
            '${context.t(T.priceLabel)}: ${Rupees.format(price)}',
            style: AppText.label,
          ),
          if (amount != null && amount <= price)
            Words(
              '${context.t(T.balanceLabel)}: ${Rupees.format(price - amount)}',
              style: AppText.label.copyWith(color: AppColors.peacock),
            ),
        ],
      ],
      actions: [
        if (_digits.isNotEmpty)
          TailorButton(
            icon: Icons.check_rounded,
            label: context.t(T.save),
            look: ButtonLook.primary,
            onPressed: amount != null && amount > 0 && !flow.saving
                ? () => flow.submitRupees(amount)
                : null,
          ),
      ],
    );
  }

  Widget _photosPage(BuildContext context, OrderFlowController flow) {
    final store = AppScope.of(context).photoStore;
    return _frame(
      flow,
      mic: false,
      body: [
        for (final (kind, label) in const [
          (PhotoKind.cloth, T.photoCloth),
          (PhotoKind.design, T.photoDesign),
          (PhotoKind.slip, T.photoSlip),
        ])
          FabricCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Words(
                  context.t(label),
                  style: AppText.label.copyWith(fontSize: 26),
                ),
                const SizedBox(height: 10),
                if (flow.photos.any((p) => p.kind == kind)) ...[
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final p in flow.photos)
                        if (p.kind == kind)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              store.file(p.fileName),
                              width: 110,
                              height: 110,
                              fit: BoxFit.cover,
                              cacheWidth: 330,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.broken_image_rounded,
                                size: 64,
                              ),
                            ),
                          ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                TailorButton(
                  icon: Icons.photo_camera_rounded,
                  label: context.t(T.camera),
                  onPressed: () => _photo(kind, camera: true),
                ),
                const SizedBox(height: 12),
                TailorButton(
                  icon: Icons.photo_library_rounded,
                  label: context.t(T.gallery),
                  look: ButtonLook.plain,
                  onPressed: () => _photo(kind, camera: false),
                ),
              ],
            ),
          ),
      ],
      actions: [
        TailorButton(
          icon: Icons.done_all_rounded,
          label: context.t(T.finished),
          look: ButtonLook.primary,
          onPressed: flow.finish,
        ),
      ],
    );
  }
}
