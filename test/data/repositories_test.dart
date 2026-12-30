import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/data/db/app_database.dart';
import 'package:mana_tailor/data/db/schema.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/data/repositories/repositories.dart';
import 'package:mana_tailor/data/repositories/sqlite_repositories.dart';

import '../support/test_db.dart';

void main() {
  late AppDatabase app;
  late SqliteOrderRepository orders;
  late SqliteCustomerRepository customers;
  late SqliteDictionaryRepository dictionary;
  late List<Garment> garments;
  var clock = DateTime.utc(2026, 12, 25, 5);

  setUp(() async {
    app = await openTestDatabase(
      now: () => clock = clock.add(const Duration(seconds: 1)),
    );
    orders = SqliteOrderRepository(app);
    customers = SqliteCustomerRepository(app);
    dictionary = SqliteDictionaryRepository(app);
    garments = await SqliteCatalogRepository(app).garments();
  });
  tearDown(() => app.close());

  OrderInput input({
    String name = 'లక్ష్మి',
    String? customerId,
    int day = 28,
    Map<String, int> values = const {'waist': 224, 'chest': 292},
    String? style,
  }) => OrderInput(
    styleName: style,
    customerId: customerId,
    customerName: name,
    garment: garments.first,
    values: {
      for (final e in values.entries)
        e.key: MeasuredValue(eighths: e.value, source: ValueSource.voice),
    },
    deliveryDate: CalendarDate(2026, 12, day),
  );

  Future<List<Row>> rows(String table) => app.db.query(table);

  test('all tables carry the common columns and UUIDs', () async {
    await orders.create(input(), [
      Transcript(step: 'name', text: 'లక్ష్మి', heardAt: clock),
    ]);
    final tables = await app.db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' AND name != 'android_metadata'",
    );
    expect(
      tables.map((t) => t['name']).toSet(),
      allTables.toSet(),
      reason: 'every table must be in the backup list',
    );
    for (final t in tables) {
      final cols = (await app.db.rawQuery('PRAGMA table_info(${t['name']})'))
          .map((c) => c['name']);
      expect(cols, containsAll(['id', 'shop_id', 'created_at', 'updated_at']));
      for (final r in await rows(t['name']! as String)) {
        expect(r['id'], matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f-]{27}$')));
        expect(r['shop_id'], app.shopId);
      }
    }
  });

  test('order round trip', () async {
    final id = await orders.create(input(), [
      Transcript(
        step: 'measure',
        text: 'నడుము 28',
        otherGuesses: ['నడుం 28'],
        heardAt: clock,
      ),
    ]);
    final d = (await orders.details(id))!;
    expect(d.summary.customer.name, 'లక్ష్మి');
    expect(d.values['chest']!.eighths, 292);
    expect(d.transcripts.single.text, 'నడుము 28');
    expect(d.transcripts.single.otherGuesses, ['నడుం 28']);
    expect(d.balance, isNull);
    await orders.setPrice(id, 1200);
    await orders.setAdvance(id, 300, CalendarDate(2026, 12, 25));
    await orders.setAdvance(id, 500, CalendarDate(2026, 12, 25));
    expect((await orders.details(id))!.balance, 700);
    expect((await rows('payments')).length, 1);
  });

  test('update changes values, keeps rows and writes date history', () async {
    final id = await orders.create(input(), []);
    await orders.update(
      id,
      input(name: 'లక్ష్మి గారు', day: 30, values: {'waist': 240}),
      [],
    );
    final d = (await orders.details(id))!;
    expect(d.values.keys, ['waist']);
    expect(d.values['waist']!.eighths, 240);
    expect(d.summary.customer.name, 'లక్ష్మి గారు');
    expect((await rows('customers')).length, 1);
    final h = await rows('delivery_date_history');
    expect(h.map((r) => '${r['old_date']}>${r['new_date']}'), [
      'null>2026-12-28',
      '2026-12-28>2026-12-30',
    ]);
  });

  test(
    'correcting a name never renames a customer with other orders',
    () async {
      await orders.create(input(), []);
      final c = (await customers.withName('లక్ష్మి')).single;
      final second = await orders.create(input(customerId: c.id), []);
      await orders.update(second, input(name: 'సరిత'), []);
      expect((await customers.withName('లక్ష్మి')).length, 1);
      expect((await customers.withName('సరిత')).length, 1);
    },
  );

  test('a customer shows the style of the newest order', () async {
    await orders.create(input(style: 'round neck'), []);
    var c = (await customers.withName('లక్ష్మి')).single;
    expect(c.lastTitle!.te, 'రౌండ్ నెక్ బ్లౌజ్');
    await orders.create(input(customerId: c.id, day: 31), []);
    c = (await customers.byId(c.id))!;
    expect(c.lastTitle!.te, 'బ్లౌజ్');
  });

  test('same names stay separate and show their last order', () async {
    await orders.create(input(), []);
    await orders.create(input(day: 31), []);
    final found = await customers.withName(' లక్ష్మి ');
    expect(found.length, 2);
    expect(found.map((c) => c.lastOrderDate!.day).toSet(), {28, 31});
    await customers.setMobile(found.first.id, '9848022338');
    expect(
      (await customers.withName('లక్ష్మి')).map((c) => c.mobile),
      contains('9848022338'),
    );
  });

  test('a failed save leaves nothing behind', () async {
    await expectLater(
      orders.create(input(values: {'waist': 224, 'chest': -1}), []),
      throwsA(anything),
    );
    for (final t in ['customers', 'orders', 'order_measurements']) {
      expect(await rows(t), isEmpty, reason: t);
    }
  });

  test('the database refuses fractions', () async {
    final id = await orders.create(input(), []);
    await expectLater(
      app.db.rawUpdate('UPDATE orders SET price_rupees = 10.5 WHERE id = ?', [
        id,
      ]),
      throwsA(anything),
    );
    await expectLater(
      app.db.rawUpdate('UPDATE order_measurements SET value_eighths = 28.5'),
      throwsA(anything),
    );
  });

  test('starter words are unverified; taught words are verified', () async {
    expect((await dictionary.words()).every((w) => !w.verified), isTrue);
    Future<TeachProblem?> teach(
      String s, {
      String to = 'chest',
      bool replace = false,
    }) => dictionary.teach(
      kind: WordKind.field,
      target: to,
      spoken: s,
      replace: replace,
    );
    expect(await teach('చతి'), isNull);
    expect(await teach('  '), TeachProblem.empty);
    expect(await teach('ఆరు'), TeachProblem.isNumber);
    expect(await teach('నడుము'), TeachProblem.usedElsewhere);
    expect(await teach('నడుము', to: 'waist'), isNull);
    expect(await teach('నడుము', replace: true), isNull);
    final words = await dictionary.words();
    expect(words.singleWhere((w) => w.spoken == 'చతి').verified, isTrue);
    expect(words.singleWhere((w) => w.spoken == 'నడుము').target, 'chest');
  });

  test('starter words never collide with number words', () async {
    for (final w in await dictionary.words()) {
      if (w.kind != WordKind.field) continue;
      expect(
        await dictionary.teach(
          kind: w.kind,
          target: w.target,
          spoken: w.spoken,
        ),
        isNull,
        reason: w.spoken,
      );
    }
  });

  test('settings', () async {
    final s = SqliteSettingsRepository(app);
    expect(await s.read('x'), isNull);
    await s.write('x', '1');
    await s.write('x', '2');
    expect(await s.read('x'), '2');
    await s.write('x', null);
    expect(await s.read('x'), isNull);
  });
}
