import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../data/models.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/order_card.dart';
import '../widgets/page_frame.dart';
import '../widgets/words.dart';
import 'order_view_screen.dart';

/// Orders already given to their customers, the latest first.
class DeliveredScreen extends StatefulWidget {
  const DeliveredScreen({super.key});

  @override
  State<DeliveredScreen> createState() => _DeliveredScreenState();
}

class _DeliveredScreenState extends State<DeliveredScreen> {
  List<OrderSummary>? _orders;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final orders = await AppScope.read(context).orders.delivered();
    if (mounted) setState(() => _orders = orders);
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    lazy: true,
    body: [
      Heading(context.t(T.deliveredList)),
      if (_orders?.isEmpty ?? false)
        Words(context.t(T.noOrders), style: AppText.label),
      for (final o in _orders ?? const <OrderSummary>[])
        OrderCard(
          order: o,
          today: AppScope.of(context).today,
          onTap: () async {
            await Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => OrderViewScreen(orderId: o.id)),
            );
            await _load();
          },
        ),
    ],
  );
}
