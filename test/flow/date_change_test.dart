import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/flow/date_change_controller.dart';
import 'package:mana_tailor/flow/morning_controller.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/l10n/texts.dart';
import 'package:mana_tailor/services/phone.dart';

import '../support/fakes.dart';

void main() {
  late Harness h;
  late List<Garment> garments;
  final today = CalendarDate(2026, 12, 25);

  setUp(() async {
    h = await Harness.create();
    garments = await h.app.catalog.garments();
  });
  tearDown(() async {
    // Lets the last reminder plan finish first.
    await Future<void>.delayed(const Duration(milliseconds: 30));
    await h.db.close();
  });

  Future<String> add(String name, int inDays, [int garment = 0]) =>
      h.app.orders.create(
        OrderInput(
          customerName: name,
          garment: garments[garment],
          values: const {},
          deliveryDate: today.addDays(inDays),
        ),
        const [],
      );
  Future<OrderDetails> order(String id) async =>
      (await h.app.orders.details(id))!;

  Future<void> settle() async {
    for (var i = 0; i < 60; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      if (h.input.isListening) return;
    }
  }

  Future<void> say(String text) async {
    await settle();
    expect(h.input.isListening, isTrue, reason: text);
    h.input.say(text);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    await settle();
  }

  group('moving a delivery by voice:', () {
    late DateChangeController talk;
    Future<void> open({OrderSummary? about, String? heard}) async {
      talk = await h.app.newDateChange();
      addTearDown(talk.dispose);
      talk.start(about: about, heard: heard).ignore();
    }

    test('the sentence from the shop', () async {
      final id = await add('లక్ష్మి', 0);
      await add('సతి', 0, 1);
      await add('రమ', 3);
      await open();
      await say('ఈరోజు జాకెట్ అవ్వలేదు, రేపు ఇస్తాం');
      expect(talk.step, DateChangeStep.confirm);
      final read = h.output.spoken.last;
      expect(read, contains('లక్ష్మి, బ్లౌజ్'));
      expect(read, contains('శనివారం, 26 డిసెంబర్'));
      // Nothing moves before the yes.
      expect((await order(id)).summary.deliveryDate, today);
      await say('సరే');
      expect(talk.step, DateChangeStep.done);
      final d = await order(id);
      expect(d.summary.deliveryDate, today.addDays(1));
      expect(d.dateChanges.single.from, today);
    });

    test('two blouses today: it asks which', () async {
      await add('లక్ష్మి', 0);
      final sathi = await add('సతి', 0);
      await open();
      await say('ఈరోజు బ్లౌజ్ అవ్వలేదు రేపు');
      expect(talk.step, DateChangeStep.choose);
      expect(talk.candidates, hasLength(2));
      await say('సతి వాళ్ళది');
      expect(talk.step, DateChangeStep.confirm);
      await say('అవును');
      expect((await order(sathi)).summary.deliveryDate, today.addDays(1));
    });

    test('a name with an ending, and a changed mind', () async {
      final id = await add('లక్ష్మి', 2);
      await add('రమ', 2);
      await open();
      await say('లక్ష్మిగారి బ్లౌజ్ ఎల్లుండి');
      expect(h.output.spoken.last, startsWith(T.sameDate.te));
      await say('5 రోజులు');
      expect(talk.step, DateChangeStep.confirm);
      await say('కాదు');
      expect(talk.step, DateChangeStep.date);
      await say('సోమవారం');
      expect(talk.dates, hasLength(2));
      await say('రెండోది');
      expect(talk.step, DateChangeStep.confirm);
      await say('సరే');
      expect((await order(id)).summary.deliveryDate.toIso(), '2027-01-04');
    });

    test('an unknown name is never replaced by the only order', () async {
      await add('లక్ష్మి', 0);
      await open();
      await say('సరిత బ్లౌజ్ రేపు');
      expect(talk.step, DateChangeStep.choose);
      expect(talk.order, isNull);
    });

    test('two dates in one sentence are asked again', () async {
      final id = await add('లక్ష్మి', 0);
      await open(about: (await order(id)).summary);
      await say('రేపు లేదా 3 రోజుల్లో');
      expect(talk.step, DateChangeStep.date);
      expect(talk.dates, isEmpty);
    });

    test('a full day is mentioned', () async {
      final id = await add('లక్ష్మి', 0);
      for (var i = 0; i < 5; i++) {
        await add('పేరు$i', 1);
      }
      await open(about: (await order(id)).summary, heard: 'కాలేదు రేపు ఇస్తాం');
      await settle();
      expect(talk.notice?.te, contains('5 ఆర్డర్లు'));
    });

    test('no open orders', () async {
      await open();
      await settle();
      expect(talk.step, DateChangeStep.nothingOpen);
    });

    test('other languages', () async {
      final id = await add('Lakshmi', 0);
      await h.app.setLang(Lang.en);
      await open();
      await say('Lakshmi blouse not finished today will give tomorrow');
      expect(talk.step, DateChangeStep.confirm);
      expect((await order(id)).summary.deliveryDate, today);
      expect(talk.dates.single, today.addDays(1));
    });
  });

  group('the morning:', () {
    final moved = <String>[];
    final told = <String>[];
    late MorningController talk;
    Future<void> open() async {
      moved.clear();
      told.clear();
      talk = h.app.newMorning(
        onMove: (o, heard) async => moved.add('${o.customer.name}: $heard'),
        onWhatsApp: (o) async => told.add(o.customer.name),
      );
      addTearDown(talk.dispose);
      talk.start().ignore();
    }

    test('reads the names, then asks about each', () async {
      final lakshmi = await add('లక్ష్మి', 0);
      final sathi = await add('సతి', 0, 1);
      final ready = await add('రెడీది', 0);
      await h.app.orders.setStatus(ready, OrderStatus.ready);
      final late = await add('రమ', -2);
      await add('రేపటిది', 1);
      expect(await h.app.morningIsDue(), isTrue);
      expect(await h.app.morningIsDue(), isFalse, reason: 'once a day');
      h.reminders.tapped = true;
      expect(await h.app.morningIsDue(), isTrue, reason: 'reminder tapped');

      await open();
      await settle();
      final read = h.output.spoken.last;
      for (final name in ['లక్ష్మి', 'సతి', 'రెడీది', 'రమ', 'ఆలస్యమైనవి']) {
        expect(read, contains(name));
      }
      expect(read, isNot(contains('రేపటిది')));
      expect(read, endsWith('లక్ష్మి, బ్లౌజ్, అయిపోయిందా?'));
      expect(talk.total, 3, reason: 'the ready one is not asked about');

      await say('అవును');
      expect((await order(lakshmi)).summary.status, OrderStatus.ready);
      expect(talk.step, MorningStep.tell);
      await say('సరే');
      expect(told, ['లక్ష్మి']);
      talk.next().ignore();
      await say('కాలేదు రేపు ఇస్తాం');
      expect(moved, ['సతి: కాలేదు రేపు ఇస్తాం']);
      expect((await order(sathi)).summary.status, OrderStatus.pending);
      talk.next().ignore();
      await say('ఇంకా అవ్వలేదు');
      expect((await order(late)).summary.status, OrderStatus.pending);
      expect(talk.step, MorningStep.end);
    });

    test('nothing due: no page', () async {
      await add('రేపటిది', 1);
      expect(await h.app.morningIsDue(), isFalse);
    });
  });

  test('the reminder follows every change', () async {
    final id = await add('లక్ష్మి', 1);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(h.reminders.notes.keys, contains('2026-12-26'));
    expect(h.reminders.notes.keys, isNot(contains('2026-12-25')));
    expect((h.reminders.on, h.reminders.minute), (true, 450));
    await h.app.orders.setStatus(id, OrderStatus.delivered);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    // Only the weekly word about a backup is left.
    expect(h.reminders.notes.keys.first, '2027-01-01');
    expect(h.reminders.notes.values.map((n) => n.body).toSet(), {
      T.backupReminder.te,
    });
    await h.app.setReminder(on: false, minute: 480);
    expect((h.reminders.on, h.reminders.minute), (false, 480));
  });

  test('messages and numbers', () {
    expect(AndroidPhone.international('9848022338'), '+919848022338');
    final ready = T
        .readyMessage('లక్ష్మి', garments[0].names, 700, 'మన టైలర్')
        .te;
    expect(ready, contains('నమస్తే లక్ష్మి గారు'));
    expect(ready, contains('బ్లౌజ్ రెడీ అయింది'));
    expect(ready, contains('₹700'));
    expect(ready, endsWith('– మన టైలర్'));
    expect(
      T.readyMessage('లక్ష్మి', garments[0].names, 0, 'x').te,
      isNot(contains('₹')),
    );
  });

  test("an old customer's sizes are offered in a new order", () async {
    await h.app.orders.create(
      OrderInput(
        customerName: 'లక్ష్మి',
        garment: garments[0],
        values: const {
          'waist': MeasuredValue(eighths: 225, source: ValueSource.voice),
          'chest': MeasuredValue(eighths: 292, source: ValueSource.voice),
        },
        deliveryDate: today,
      ),
      const [],
    );
    final flow = await h.app.newOrderFlow();
    addTearDown(flow.dispose);
    flow.start().ignore();
    await say('లక్ష్మి');
    flow.chooseCustomer(flow.matches.single).ignore();
    await say('బ్లౌజ్');
    expect(flow.step.name, 'reuse');
    expect(h.output.spoken.last, contains('ఇరవై ఎనిమిది, అరపావు'));
    await say('అవే, నడుము 30');
    expect(flow.step.name, 'price');
    await say('తర్వాత');
    expect(flow.step.name, 'review');
    expect(flow.draft.values['waist']!.eighths, 240);
    expect(flow.draft.values['chest']!.eighths, 292);
  });
}
