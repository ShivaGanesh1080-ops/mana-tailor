import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/rupees.dart';
import '../../core/voice/spoken.dart';
import '../../data/models.dart';
import '../../l10n/texts.dart';
import '../../services/voice.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/measure_label.dart';
import '../widgets/page_frame.dart';
import '../widgets/words.dart';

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

  @override
  void dispose() {
    unawaited(_voice.stop());
    super.dispose();
  }

  Future<void> _read(OrderDetails d) async {
    final o = d.summary;
    final lang = AppScope.read(context).lang;
    final spoken = Spoken(lang);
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
    final lang = context.lang;
    final o = d.summary;
    Widget row(IconData icon, String label, String value) =>
        InfoLabel(icon: icon, label: label, value: value);
    return PageFrame(
      body: [
        Heading(o.customer.name),
        row(
          Icons.checkroom_rounded,
          context.t(T.garmentLabel),
          o.garment.name(lang),
        ),
        row(
          Icons.event_rounded,
          context.t(T.delivery),
          o.deliveryDate.full(lang),
        ),
        if (o.customer.mobile case final m?)
          row(
            Icons.phone_rounded,
            context.t(T.mobileLabel),
            '${m.substring(0, 5)} ${m.substring(5)}',
          ),
        if (d.designNote case final note?)
          row(Icons.brush_rounded, context.t(T.designLabel), note),
        if (d.priceRupees case final price?)
          row(
            Icons.sell_rounded,
            context.t(T.priceLabel),
            Rupees.format(price),
          ),
        for (final paid in d.paidRupees)
          row(
            Icons.payments_rounded,
            context.t(T.advanceLabel),
            Rupees.format(paid),
          ),
        if (d.balance case final balance?)
          row(
            Icons.account_balance_wallet_rounded,
            context.t(T.balanceLabel),
            Rupees.format(balance),
          ),
        Heading(context.t(T.measuresLabel)),
        for (final f in o.garment.fields)
          MeasureLabel(
            field: f,
            value: d.values[f.code],
            skipped: true,
            onTap: null,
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
        TailorButton(
          icon: Icons.volume_up_rounded,
          label: context.t(T.readAloud),
          look: ButtonLook.primary,
          onPressed: () => _read(d),
        ),
      ],
    );
  }
}
