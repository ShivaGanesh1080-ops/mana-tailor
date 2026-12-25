import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/rupees.dart';
import '../../data/models.dart';
import '../../l10n/msg.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/measure_label.dart';
import '../widgets/page_frame.dart';
import '../widgets/talk_frame.dart';
import '../widgets/words.dart';
import 'number_entry_screen.dart';

/// Price, what was paid and what is left. The app only writes down payments;
/// it never moves money.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.orderId});
  final String orderId;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  OrderDetails? _details;
  Msg? _problem;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final d = await AppScope.read(context).orders.details(widget.orderId);
    if (mounted) setState(() => _details = d);
  }

  Future<int?> _number(NumberEntryScreen screen) async {
    final text = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => screen));
    return text == null ? null : int.parse(text);
  }

  Future<void> _price(OrderDetails d) async {
    final orders = AppScope.read(context).orders;
    final price = await _number(
      NumberEntryScreen.money(
        title: T.askPrice,
        initial: '${d.priceRupees ?? ''}',
      ),
    );
    if (price == null) return;
    if (price < d.summary.paidTotal) {
      if (mounted) setState(() => _problem = T.priceBelowPaid);
      return;
    }
    await orders.setPrice(widget.orderId, price);
    _problem = null;
    if (mounted) await _load();
  }

  Future<void> _pay(OrderDetails d, PayMethod method) async {
    final app = AppScope.read(context);
    final rupees = await _number(
      NumberEntryScreen.money(
        title: T.howMuchPaid,
        initial: '${d.balance}',
        max: d.balance!,
      ),
    );
    if (rupees == null) return;
    await app.orders.addPayment(widget.orderId, rupees, method, app.today);
    if (mounted) await _load();
  }

  Future<void> _remove(Payment p) async {
    final orders = AppScope.read(context).orders;
    final yes = await askToConfirm(
      context,
      question: '${context.t(T.removePayment)} ${Rupees.format(p.rupees)}',
      action: context.t(T.remove),
      icon: Icons.delete_rounded,
      cancel: context.t(T.keep),
    );
    if (!yes) return;
    await orders.deletePayment(p.id);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _details;
    if (d == null) return const PageFrame(body: []);
    final lang = context.lang;
    final balance = d.balance;
    return PageFrame(
      body: [
        Heading('${d.summary.customer.name} – ${context.t(T.money)}'),
        if (_problem case final p?) NoticeCard(context.t(p)),
        if (d.priceRupees case final price?)
          InfoLabel(
            icon: Icons.sell_rounded,
            label: context.t(T.priceLabel),
            value: Rupees.format(price),
            onTap: () => _price(d),
          ),
        for (final p in d.payments)
          FabricCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Words(
                  [
                    context.t(p.isAdvance ? T.advanceLabel : T.paidLabel),
                    if (p.method != null)
                      context.t(p.method == PayMethod.cash ? T.cash : T.upi),
                    p.paidOn.dayMonth(lang),
                  ].join(' – '),
                  style: AppText.body,
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Words(
                      Rupees.format(p.rupees),
                      style: AppText.label.copyWith(fontSize: 30),
                    ),
                    HeaderButton(
                      icon: Icons.delete_rounded,
                      label: context.t(T.remove),
                      onPressed: () => _remove(p),
                    ),
                  ],
                ),
              ],
            ),
          ),
        if (balance != null)
          balance == 0
              ? NoticeCard(context.t(T.allPaid), kind: NoticeKind.info)
              : FabricCard(
                  thread: AppColors.maroon,
                  child: Column(
                    children: [
                      Words(context.t(T.balanceLabel), style: AppText.label),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          Rupees.format(balance),
                          style: AppText.number.copyWith(fontSize: 52),
                        ),
                      ),
                    ],
                  ),
                ),
      ],
      bottom: [
        if (balance == null)
          TailorButton(
            icon: Icons.sell_rounded,
            label: context.t(T.setPrice),
            look: ButtonLook.primary,
            onPressed: () => _price(d),
          )
        else if (balance > 0) ...[
          Words(context.t(T.howPaid), style: AppText.label),
          ChoicePair(
            first: ({required narrow}) => TailorButton(
              narrow: narrow,
              icon: Icons.payments_rounded,
              label: context.t(T.cash),
              look: ButtonLook.primary,
              onPressed: () => _pay(d, PayMethod.cash),
            ),
            second: ({required narrow}) => TailorButton(
              narrow: narrow,
              icon: Icons.qr_code_rounded,
              label: context.t(T.upi),
              look: ButtonLook.secondaryTall,
              onPressed: () => _pay(d, PayMethod.upi),
            ),
          ),
        ],
      ],
    );
  }
}
