import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/rupees.dart';
import '../../data/models.dart';
import '../../l10n/texts.dart';
import '../../services/voice.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/contact_buttons.dart';
import '../widgets/measure_label.dart';
import '../widgets/order_card.dart';
import '../widgets/page_frame.dart';
import '../widgets/words.dart';
import 'date_change_screen.dart';
import 'number_entry_screen.dart';
import 'payment_screen.dart';
import 'tape_picker_screen.dart';

/// Everything stored for one order, including the words that were heard.
class OrderViewScreen extends StatefulWidget {
  const OrderViewScreen({super.key, required this.orderId});
  final String orderId;

  @override
  State<OrderViewScreen> createState() => _OrderViewScreenState();
}

class _OrderViewScreenState extends State<OrderViewScreen> {
  OrderDetails? _details;
  late final SpeechOutput _voice;

  @override
  void initState() {
    super.initState();
    _voice = AppScope.read(context).speechOutput;
    unawaited(_load());
  }

  Future<void> _load() async {
    final d = await AppScope.read(context).orders.details(widget.orderId);
    if (mounted) setState(() => _details = d);
  }

  Future<R?> _open<R>(Widget screen) async {
    unawaited(_voice.stop());
    final result = await Navigator.of(context)
        .push<R>(MaterialPageRoute(builder: (_) => screen));
    if (mounted) await _load();
    return result;
  }

  Future<void> _setStatus(OrderStatus status) async {
    await AppScope.read(context).orders.setStatus(widget.orderId, status);
    if (mounted) await _load();
  }

  Future<void> _measure(MeasureField field, MeasuredValue? old) async {
    final result = await _open<TapeResult>(
      TapePickerScreen(field: field, initial: old?.eighths),
    );
    if (result == null || !mounted) return;
    MeasuredValue? value;
    if (result case TapeValue(:final eighths)) {
      final unusual = eighths < field.minEighths || eighths > field.maxEighths;
      if (unusual &&
          !await askToConfirm(
            context,
            question:
                '${field.name(context.lang)} '
                '${context.spoken.measurement(eighths)}. '
                '${context.t(T.unusualKeep)}',
            action: context.t(T.yesRight),
            icon: Icons.check_rounded,
            cancel: context.t(T.back),
          )) {
        return;
      }
      value = MeasuredValue(
        eighths: eighths,
        source: ValueSource.touch,
        rangeConfirmed: unusual,
      );
    }
    if (!mounted) return;
    await AppScope.read(context).orders
        .setMeasurement(widget.orderId, field, value);
    if (mounted) await _load();
  }

  @override
  void dispose() {
    unawaited(_voice.stop());
    super.dispose();
  }

  Future<void> _read(OrderDetails d) async {
    final o = d.summary;
    final lang = AppScope.read(context).lang;
    final spoken = AppScope.read(context).spoken;
    await _voice.stop();
    await _voice.speak(
      lang,
      [
        o.customer.name,
        o.garment.name(lang),
        for (final f in o.garment.fields)
          if (d.values[f.code] case final v?)
            '${f.name(lang)}, ${spoken.measurement(v.eighths)}',
        '${T.delivery.of(lang)}, ${spoken.date(o.deliveryDate)}',
      ].join('. '),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _details;
    if (d == null) return const PageFrame(body: []);
    final app = AppScope.of(context);
    final lang = context.lang;
    final o = d.summary;
    final next = o.status.next;
    final ready = o.status == OrderStatus.ready;
    return PageFrame(
      headerAction: HeaderButton(
        icon: Icons.volume_up_rounded,
        label: context.t(T.readAloud),
        onPressed: () => _read(d),
      ),
      body: [
        Heading('${o.customer.name} – ${o.garment.name(lang)}'),
        InfoLabel(
          icon: Icons.event_rounded,
          label: context.t(T.delivery),
          value: o.deliveryDate.full(lang),
          onTap: () => _open<void>(DateChangeScreen(order: o)),
        ),
        if (d.dateChanges.isNotEmpty)
          Words(
            '${context.t(T.dateHistory)}: '
            '${[d.dateChanges.first.from, for (final c in d.dateChanges) c.to].map((x) => x.dayMonth(lang)).join(' → ')}',
            style: AppText.body,
          ),
        Words(context.t(T.statusLabel), style: AppText.label),
        for (final s in OrderStatus.values)
          Semantics(
            selected: s == o.status,
            child: TailorButton(
              icon: s == o.status
                  ? Icons.check_circle_rounded
                  : statusLook(s).$1,
              label: context.t(T.status(s)),
              look: s == o.status
                  ? (ready ? ButtonLook.ready : ButtonLook.secondary)
                  : ButtonLook.plain,
              onPressed: () => s == o.status ? null : _setStatus(s),
            ),
          ),
        InfoLabel(
          icon: Icons.currency_rupee_rounded,
          label: context.t(T.money),
          value: switch (d.balance) {
            null => context.t(T.setPrice),
            0 => context.t(T.allPaid),
            final b => '${context.t(T.balanceLabel)}: ${Rupees.format(b)}',
          },
          onTap: () => _open<void>(PaymentScreen(orderId: o.id)),
        ),
        if (o.customer.mobile case final m?)
          InfoLabel(
            icon: Icons.phone_rounded,
            label: context.t(T.mobileLabel),
            value: spacedMobile(m),
          ),
        ContactButtons(
          customer: o.customer,
          onMobile: (_) => _load(),
          beforeOpening: () => unawaited(_voice.stop()),
          message: context.t(
            ready
                ? T.readyMessage(
                    o.customer.name,
                    o.garment.names,
                    d.balance,
                    app.shopName,
                  )
                : T.dateMessage(
                    o.customer.name,
                    o.garment.names,
                    o.deliveryDate,
                    app.shopName,
                    changed: false,
                  ),
          ),
        ),
        if (d.designNote case final note?)
          InfoLabel(
            icon: Icons.brush_rounded,
            label: context.t(T.designLabel),
            value: note,
          ),
        Heading(context.t(T.measuresLabel)),
        for (final f in o.garment.fields)
          if (f.active || d.values[f.code] != null)
            MeasureLabel(
              field: f,
              value: d.values[f.code],
              skipped: true,
              onTap: () => _measure(f, d.values[f.code]),
            ),
        if (d.photos.isNotEmpty) ...[
          Heading(context.t(T.photos)),
          for (final p in d.photos)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(
                AppScope.of(context).photoStore.file(p.fileName),
                fit: BoxFit.contain,
                cacheWidth: 1080,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.broken_image_rounded, size: 64),
              ),
            ),
        ],
        if (d.transcripts.isNotEmpty) ...[
          Heading(context.t(T.heardWords)),
          FabricCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final t in d.transcripts)
                  Words('“${t.text}”', style: AppText.body),
              ],
            ),
          ),
        ],
      ],
      bottom: [
        if (next != null)
          TailorButton(
            icon: statusLook(next).$1,
            label: context.t(T.moveTo(next)),
            look: ButtonLook.primary,
            onPressed: () => _setStatus(next),
          ),
      ],
    );
  }
}
