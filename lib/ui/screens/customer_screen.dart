import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../data/models.dart';
import '../../flow/order_draft.dart';
import '../../l10n/texts.dart';
import '../widgets/buttons.dart';
import '../widgets/contact_buttons.dart';
import '../widgets/measure_label.dart';
import '../widgets/order_card.dart';
import '../widgets/page_frame.dart';
import 'number_entry_screen.dart';
import 'order_flow_screen.dart';
import 'order_view_screen.dart';
import 'text_entry_screen.dart';

/// One customer: number, all orders, and a new order with the same sizes.
class CustomerScreen extends StatefulWidget {
  const CustomerScreen({super.key, required this.id});
  final String id;

  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> {
  Customer? _customer;
  List<OrderSummary> _orders = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final app = AppScope.read(context);
    final customer = await app.customers.byId(widget.id);
    final orders = await app.orders.ofCustomer(widget.id);
    if (mounted) {
      setState(() {
        _customer = customer;
        _orders = orders;
      });
    }
  }

  Future<R?> _open<R>(Widget screen) async {
    final result = await Navigator.of(context)
        .push<R>(MaterialPageRoute(builder: (_) => screen));
    if (mounted) await _load();
    return result;
  }

  Future<void> _name(Customer c) async {
    final app = AppScope.read(context);
    final name = await _open<String>(
      TextEntryScreen(title: T.changeName, initial: c.name),
    );
    if (name == null) return;
    await app.customers.setName(c.id, name);
    if (mounted) await _load();
  }

  Future<void> _mobile(Customer c) async {
    final app = AppScope.read(context);
    final mobile = await _open<String>(const NumberEntryScreen.mobile());
    if (mobile == null) return;
    await app.customers.setMobile(c.id, mobile);
    if (mounted) await _load();
  }

  Future<void> _delete(Customer c) async {
    final app = AppScope.read(context);
    final yes = await askToConfirm(
      context,
      question:
          '${c.name}\n${context.t(T.deleteCustomerQuestion(_orders.length))}',
      action: context.t(T.deleteCustomer),
      icon: Icons.delete_rounded,
      cancel: context.t(T.keep),
    );
    if (!yes) return;
    await app.photoStore.remove(await app.customers.delete(c.id));
    unawaited(app.planReminders());
    if (mounted) Navigator.of(context).pop();
  }

  /// The order conversation starts with what is already known; it still reads
  /// everything back before saving.
  Future<void> _newOrder(Customer c, [OrderSummary? like]) async {
    final app = AppScope.read(context);
    final draft = OrderDraft()
      ..name = c.name
      ..customer = c
      ..mobile = c.mobile;
    if (like != null) {
      final garment = (await app.catalog.garments())
          .where((g) => g.id == like.garment.id)
          .firstOrNull;
      final old = (await app.orders.details(like.id))?.values ?? const {};
      if (garment != null) {
        draft
          ..garment = garment
          ..values.addAll({
            for (final f in garment.fields) f.code: ?old[f.code],
          })
          ..skipped.addAll([
            for (final f in garment.fields)
              if (!old.containsKey(f.code)) f.code,
          ]);
      }
    }
    if (mounted) await _open<void>(OrderFlowScreen(resume: draft));
  }

  @override
  Widget build(BuildContext context) {
    final c = _customer;
    if (c == null) return const PageFrame(body: []);
    final app = AppScope.of(context);
    final greeting = _orders.firstOrNull;
    // The newest order of each garment can be repeated.
    final repeat = <String, OrderSummary>{};
    for (final o in _orders) {
      repeat.putIfAbsent(o.garment.id, () => o);
    }
    return PageFrame(
      lazy: true,
      body: [
        Heading(c.name),
        InfoLabel(
          icon: Icons.phone_rounded,
          label: context.t(T.mobileLabel),
          value: c.mobile == null
              ? context.t(T.noMobile)
              : spacedMobile(c.mobile!),
          onTap: () => _mobile(c),
        ),
        ContactButtons(
          key: ValueKey(c.mobile),
          customer: c,
          payRupees: greeting?.status == OrderStatus.ready
              ? greeting?.balance
              : null,
          onMobile: (_) => _load(),
          message: greeting == null
              ? ''
              : context.t(
                  greeting.status == OrderStatus.ready
                      ? T.readyMessage(
                          c.name,
                          greeting.title,
                          greeting.balance,
                          app.shopName,
                          upi: app.upiId,
                        )
                      : T.dateMessage(
                          c.name,
                          greeting.title,
                          greeting.deliveryDate,
                          app.shopName,
                          changed: false,
                        ),
                ),
        ),
        for (final o in repeat.values)
          TailorButton(
            icon: Icons.content_copy_rounded,
            label:
                '${context.t(T.sameMeasures)} – '
                '${context.t(o.title)}',
            onPressed: () => _newOrder(c, o),
          ),
        TailorButton(
          icon: Icons.edit_rounded,
          label: context.t(T.changeName),
          look: ButtonLook.plain,
          onPressed: () => _name(c),
        ),
        Heading(context.t(T.pastOrders)),
        for (final o in _orders)
          OrderCard(
            order: o,
            today: app.today,
            showName: false,
            onTap: () => _open<void>(OrderViewScreen(orderId: o.id)),
          ),
        TailorButton(
          icon: Icons.delete_rounded,
          label: context.t(T.deleteCustomer),
          look: ButtonLook.plain,
          onPressed: () => _delete(c),
        ),
      ],
      bottom: [
        TailorButton(
          icon: Icons.add_rounded,
          label: context.t(T.orderFor),
          look: ButtonLook.primary,
          onPressed: () => _newOrder(c),
        ),
      ],
    );
  }
}
