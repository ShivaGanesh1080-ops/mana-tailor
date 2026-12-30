import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/flow/assistant_controller.dart';
import 'package:mana_tailor/flow/order_flow_controller.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/l10n/texts.dart';

import '../support/fakes.dart';

void main() {
  late Harness h;
  late List<Garment> garments;
  late Directory photos;
  final today = CalendarDate(2026, 12, 25);

  setUp(() async {
    photos = await Directory.systemTemp.createTemp('assistant');
    h = await Harness.create(photoFolder: photos);
    garments = await h.app.catalog.garments();
  });
  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 30));
    await h.db.close();
    await photos.delete(recursive: true);
  });

  Future<String> add(
    String name,
    int inDays, {
    int garment = 0,
    int? price,
    int? waist,
    String? customerId,
  }) => h.app.orders.create(
    OrderInput(
      customerId: customerId,
      customerName: name,
      garment: garments[garment],
      values: {
        if (waist != null)
          'waist': MeasuredValue(eighths: waist * 8, source: ValueSource.voice),
      },
      deliveryDate: today.addDays(inDays),
      price: price,
    ),
    const [],
  );
  Future<OrderDetails?> order(String id) => h.app.orders.details(id);

  Future<void> settle() async {
    for (var i = 0; i < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      if (h.input.isListening) return;
    }
  }

  late AssistantController talk;
  final newOrders = <String>[];
  final moved = <(String, String)>[];
  Future<void> say(String text) async {
    if (!h.input.isListening) talk.micPressed().ignore();
    await settle();
    expect(h.input.isListening, isTrue, reason: text);
    h.input.say(text);
    await Future<void>.delayed(const Duration(milliseconds: 60));
  }

  Future<void> open([String? heard]) async {
    newOrders.clear();
    moved.clear();
    talk = await h.app.newAssistant(
      onNewOrder: newOrders.add,
      onChangeDate: (o, heard) => moved.add((o.id, heard)),
    );
    addTearDown(talk.dispose);
    talk.start(heard: heard).ignore();
    await settle();
  }

  test('what is due today, late, ready and unpaid', () async {
    await add('లక్ష్మి', 0, price: 500);
    await add('రమ', 0, garment: 1);
    final late = await add('సతి', -2, price: 300);
    await h.app.orders.setStatus(late, OrderStatus.ready);
    await open();
    await say('ఈరోజు ఏమి ఇవ్వాలి');
    expect(talk.shown.map((o) => o.customer.name), ['లక్ష్మి', 'రమ']);
    expect(h.output.spoken.last, contains('లక్ష్మి, బ్లౌజ్'));
    await say('ఆలస్యం అయినవి ఏంటి');
    expect(talk.shown.single.customer.name, 'సతి');
    await say('రెడీ అయినవి చూపించు');
    expect(talk.shown.single.customer.name, 'సతి');
    await say('ఎవరెవరు డబ్బులు ఇవ్వాలి');
    expect(talk.shown, hasLength(2));
    expect(h.output.spoken.last, contains('800'));
    await say('రేపు ఏమి ఇవ్వాలి');
    expect(talk.shown, isEmpty);
  });

  test('a question about one customer, written in English letters', () async {
    await add('Lakshmi', 1, price: 850, waist: 28);
    await open();
    await say('లక్ష్మి ఆర్డర్ ఎప్పుడు');
    expect(talk.step, AssistantStep.answer);
    expect(h.output.spoken.last, contains('శనివారం, 26 డిసెంబర్'));
    await say('లక్ష్మి ఎంత ఇవ్వాలి');
    expect(h.output.spoken.last, contains('850'));
    await say('లక్ష్మి కొలతలు చెప్పు');
    expect(h.output.spoken.last, contains('ఇరవై ఎనిమిది'));
  });

  test('money, ready and delivered are written only after a yes', () async {
    final id = await add('లక్ష్మి', 1, price: 850);
    await open();
    await say('లక్ష్మి 500 ఇచ్చింది');
    expect(talk.step, AssistantStep.confirm);
    expect((await order(id))!.balance, 850);
    await say('కాదు');
    expect((await order(id))!.balance, 850);
    await say('లక్ష్మి 500 ఇచ్చింది');
    await say('సరే');
    expect((await order(id))!.balance, 350);
    expect((await order(id))!.payments.single.method, PayMethod.cash);
    await say('లక్ష్మి 400 ఇచ్చింది');
    expect(talk.step, AssistantStep.answer, reason: 'more than is owed');
    expect((await order(id))!.balance, 350);

    await say('లక్ష్మి బ్లౌజ్ రెడీ అయింది');
    await say('సరే');
    expect((await order(id))!.summary.status, OrderStatus.ready);
    expect(talk.tellCustomer, isTrue);
    await say('లక్ష్మి బ్లౌజ్ రెడీ');
    expect(talk.prompt, T.alreadyDone);
    await say('లక్ష్మి బ్లౌజ్ తీసుకెళ్ళింది');
    await say('సరే');
    expect((await order(id))!.summary.status, OrderStatus.delivered);
  });

  test('delete by voice: which one, then a yes', () async {
    final blouse = await add('లక్ష్మి', 1);
    final customer = (await order(blouse))!.summary.customer.id;
    final dress = await add('లక్ష్మి', 2, garment: 1, customerId: customer);
    final other = await add('రమ', 2);
    final photo = File('${photos.path}/a.jpg')..writeAsStringSync('x');
    await h.app.orders.addPhoto(dress, PhotoKind.cloth, 'a.jpg');
    await open();
    await say('లక్ష్మి ఆర్డర్ తీసేయ్');
    expect(talk.step, AssistantStep.choose);
    await say('పంజాబీ డ్రెస్');
    expect(talk.step, AssistantStep.confirm);
    expect(await order(dress), isNotNull);
    await say('సరే');
    expect(await order(dress), isNull);
    expect(photo.existsSync(), isFalse);
    expect(await order(blouse), isNotNull);
    expect(await order(other), isNotNull);
  });

  test('a name nobody has changes nothing', () async {
    final id = await add('లక్ష్మి', 1);
    await open();
    await say('సుజాత ఆర్డర్ తీసేయ్');
    expect(talk.step, AssistantStep.ask);
    expect(h.output.spoken.last, contains('సుజాత'));
    expect(await order(id), isNotNull);
    await say('ఏదో ఒకటి');
    expect(h.output.spoken.last, contains(T.askHelp.of(Lang.te)));
  });

  test('a new order and a new date go to their own pages', () async {
    final id = await add('లక్ష్మి', 1);
    await open();
    await say('సుజాత బ్లౌజ్ నడుము 28 చాతీ 36 రేపు');
    expect(newOrders.single, startsWith('సుజాత'));
    await say('లక్ష్మి డేట్ ఆదివారానికి మార్చు');
    expect(moved.single.$1, id);
  });

  group('said where a new name was expected:', () {
    Future<(OrderFlowController, List<String>)> flow(String text) async {
      final requests = <String>[];
      final f = await h.app.newOrderFlow(onRequest: requests.add);
      addTearDown(f.dispose);
      f.start().ignore();
      await settle();
      h.input.say(text);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await settle();
      return (f, requests);
    }

    for (final text in [
      'లక్ష్మి ఆర్డర్ ఎప్పుడు ఇవ్వాలి',
      'ఈరోజు ఏమి ఇవ్వాలి',
      'లక్ష్మి ఆర్డర్ తీసేయ్',
    ]) {
      test('$text is a request', () async {
        final (f, requests) = await flow(text);
        expect(requests, [text]);
        expect(f.draft.name, isEmpty);
      });
    }
    for (final (text, name) in const [
      ('లక్ష్మి గారు వచ్చారు', 'లక్ష్మి'),
      ('లక్ష్మి బ్లౌజ్ నడుము 28 చాతీ 36 రేపు ఇవ్వాలి', 'లక్ష్మి'),
      ('సాయి కుమారి', 'సాయి కుమారి'),
    ]) {
      test('$text is an order', () async {
        final (f, requests) = await flow(text);
        expect(requests, isEmpty);
        expect(f.draft.name, name);
      });
    }
  });

  test('two blouses are noted and read back', () async {
    final f = await h.app.newOrderFlow();
    addTearDown(f.dispose);
    f
        .start(
          heard:
              'లక్ష్మి రెండు బ్లౌజులు నడుము 28 చాతీ 36 పొడవు 15 భుజం 14 '
              'చేయి పొడవు 10 రేపు 500 రూపాయలు కన్ఫర్మ్',
        )
        .ignore();
    await settle();
    expect(f.step, OrderStep.review);
    expect(h.output.spoken.last, contains('2 × బ్లౌజ్'));
  });

  group('deleting', () {
    test('an order takes its own things and leaves the rest', () async {
      final id = await add('లక్ష్మి', 1, price: 500, waist: 28);
      await h.app.orders.addPayment(id, 100, PayMethod.cash, today);
      await h.app.orders.changeDate(id, today.addDays(3));
      final other = await add('రమ', 1, waist: 30);
      for (final o in [id, other]) {
        await h.app.orders.addPhoto(o, PhotoKind.cloth, 'shared.jpg');
      }
      await h.app.orders.addPhoto(id, PhotoKind.cloth, 'own.jpg');
      expect(await h.app.orders.delete(id), ['own.jpg']);
      for (final table in [
        'order_measurements',
        'payments',
        'order_photos',
        'delivery_date_history',
      ]) {
        final left = await h.db.db.query(
          table,
          where: 'order_id = ?',
          whereArgs: [id],
        );
        expect(left, isEmpty, reason: table);
      }
      expect((await order(other))!.values, hasLength(1));
      // The customer and the number stay for the next order.
      expect(await h.app.customers.search('లక్ష్మి'), hasLength(1));
    });

    test('one photo', () async {
      final id = await add('లక్ష్మి', 1);
      await h.app.orders.addPhoto(id, PhotoKind.cloth, 'a.jpg');
      await h.app.orders.addPhoto(id, PhotoKind.cloth, 'b.jpg');
      final first = (await order(id))!.photos.first;
      expect(await h.app.orders.deletePhoto(first.id), [first.fileName]);
      expect((await order(id))!.photos, hasLength(1));
    });

    test('a customer with all orders, then a half order for them', () async {
      final id = await add('లక్ష్మి', 1);
      final c = (await order(id))!.summary.customer;
      await add('లక్ష్మి', 2, customerId: c.id);
      final other = await add('రమ', 1);
      await h.app.customers.delete(c.id);
      expect(await h.app.customers.byId(c.id), isNull);
      expect((await h.app.orders.open()).map((o) => o.id), [other]);
      // The unfinished order still knew the deleted customer.
      final again = await add('లక్ష్మి', 3, customerId: c.id);
      expect((await order(again))!.summary.customer.name, 'లక్ష్మి');
    });

    test('a missing photo file is no problem', () async {
      await h.app.photoStore.remove(['gone.jpg']);
    });
  });

  test('typing Lakshmi finds లక్ష్మి', () async {
    await add('లక్ష్మి', 1);
    await add('రమ', 1);
    expect((await h.app.customers.search('Lakshmi')).single.name, 'లక్ష్మి');
    expect(await h.app.customers.search('Sujatha'), isEmpty);
  });
}
