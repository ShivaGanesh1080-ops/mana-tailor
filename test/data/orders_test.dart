import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/data/db/app_database.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/data/repositories/sqlite_repositories.dart';
import 'package:mana_tailor/flow/reminder_notes.dart';
import 'package:mana_tailor/l10n/lang.dart';

import '../support/test_db.dart';

void main() {
  late AppDatabase app;
  late SqliteOrderRepository orders;
  late SqliteCustomerRepository customers;
  late List<Garment> garments;
  var clock = DateTime.utc(2026, 12, 25, 5);
  final today = CalendarDate(2026, 12, 25);

  setUp(() async {
    app = await openTestDatabase(
      now: () => clock = clock.add(const Duration(seconds: 1)),
    );
    orders = SqliteOrderRepository(app);
    customers = SqliteCustomerRepository(app);
    garments = await SqliteCatalogRepository(app).garments();
  });
  tearDown(() => app.close());

  Future<String> add(
    String name,
    int inDays, {
    String? customerId,
    String? mobile,
    int garment = 0,
    Map<String, int> values = const {},
    int? price,
    int? advance,
  }) => orders.create(
    OrderInput(
      customerId: customerId,
      customerName: name,
      garment: garments[garment],
      values: {
        for (final e in values.entries)
          e.key: MeasuredValue(eighths: e.value, source: ValueSource.voice),
      },
      deliveryDate: today.addDays(inDays),
      mobile: mobile,
      price: price,
      advance: advance,
      advancePaidOn: today,
    ),
    const [],
  );
  Future<List<String>> names(Future<List<OrderSummary>> list) async => [
    for (final o in await list) o.customer.name,
  ];

  test(
    'open orders are sorted by delivery date, delivered ones leave',
    () async {
      await add('మూడు', 3);
      final one = await add('ఒకటి', 1);
      await add('నిన్న', -1);
      expect(await names(orders.open()), ['నిన్న', 'ఒకటి', 'మూడు']);
      await orders.setStatus(one, OrderStatus.delivered);
      expect(await names(orders.open()), ['నిన్న', 'మూడు']);
      expect(await names(orders.delivered()), ['ఒకటి']);
      expect(await orders.openOn(today.addDays(1)), 0);
      expect(await orders.openOn(today.addDays(3)), 1);
    },
  );

  test('every date change is kept', () async {
    final id = await add('రమ', 0);
    await orders.changeDate(id, today.addDays(1));
    await orders.changeDate(id, today.addDays(1)); // no change, no entry
    await orders.changeDate(id, today.addDays(4));
    final d = (await orders.details(id))!;
    expect(
      [for (final c in d.dateChanges) '${c.from.day}>${c.to.day}'],
      ['25>26', '26>29'],
    );
    expect(d.summary.deliveryDate, today.addDays(4));
  });

  test('payments make the balance, and can be taken back', () async {
    final id = await add('రమ', 0, price: 1200, advance: 500);
    await orders.addPayment(id, 300, PayMethod.upi, today);
    await orders.addPayment(id, 400, PayMethod.cash, today);
    var d = (await orders.details(id))!;
    expect(d.balance, 0);
    expect(d.payments.map((p) => p.method), [
      null,
      PayMethod.upi,
      PayMethod.cash,
    ]);
    expect(d.payments.first.isAdvance, isTrue);
    await orders.deletePayment(d.payments[1].id);
    d = (await orders.details(id))!;
    expect(d.balance, 300);
    expect((await orders.open()).single.balance, 300);
  });

  test('search by part of a name or of a number', () async {
    await add('లక్ష్మి దేవి', 0, mobile: '9848022338');
    await add('సతీష్', 0, mobile: '9000011111');
    Future<List<String>> find(String t) async => [
      for (final c in await customers.search(t)) c.name,
    ];
    expect(await find('లక్ష్మి'), ['లక్ష్మి దేవి']);
    expect(await find('దేవి'), ['లక్ష్మి దేవి']);
    expect(await find('00011'), ['సతీష్']);
    expect(await find('98480 22338'), ['లక్ష్మి దేవి']);
    expect(await find(''), hasLength(2));
    expect(await find('%'), hasLength(2)); // only punctuation: everybody
    expect(await find('రాధ'), isEmpty);
  });

  test("last time's sizes are of the same person and garment", () async {
    await add('రమ', 0, values: {'waist': 224});
    final c = (await customers.withName('రమ')).single;
    await add('రమ', 1, customerId: c.id, values: {'waist': 240});
    await add('రమ', 2, customerId: c.id, garment: 1, values: {'waist': 300});
    await add('రమ', 3, customerId: c.id); // no sizes at all
    await add('రమ', 3, values: {'waist': 400}); // another Rama
    final old = await orders.lastMeasures(c.id, garments[0].id);
    expect(old['waist']!.eighths, 240);
    expect((await customers.byId(c.id))!.orderCount, 4);
  });

  test('one measurement can be changed or removed', () async {
    final id = await add('రమ', 0, values: {'waist': 224});
    final waist = garments[0].field('waist')!;
    final chest = garments[0].field('chest')!;
    const value = MeasuredValue(eighths: 300, source: ValueSource.touch);
    await orders.setMeasurement(id, waist, value);
    await orders.setMeasurement(id, chest, value);
    expect((await orders.details(id))!.values.keys, {'waist', 'chest'});
    await orders.setMeasurement(id, waist, null);
    expect((await orders.details(id))!.values.keys, {'chest'});
  });

  test('fields: rename, range, order, switch off, add', () async {
    final catalog = SqliteCatalogRepository(app);
    final id = await add('రమ', 0, values: {'waist': 224});
    final g = garments[0];
    final waist = g.field('waist')!;
    await catalog.renameField(waist.id, 'నడుం', Lang.te);
    await catalog.setFieldRange(waist.id, 80, 500);
    await catalog.moveFieldUp(g, waist);
    var now = (await catalog.garments())[0];
    expect(now.field('waist')!.name(Lang.te), 'నడుం');
    expect(now.field('waist')!.name(Lang.en), waist.name(Lang.en));
    expect(now.field('waist')!.minEighths, 80);
    expect(
      now.fields.indexWhere((f) => f.code == 'waist'),
      g.fields.indexWhere((f) => f.code == 'waist') - 1,
    );
    await catalog.setFieldActive(waist.id, active: false);
    now = (await catalog.garments())[0];
    expect(now.field('waist'), isNull);
    expect((await catalog.allGarments())[0].field('waist')!.active, isFalse);
    expect((await orders.details(id))!.values['waist']!.eighths, 224);

    await catalog.addField(now, 'కాలర్');
    now = (await catalog.garments())[0];
    final added = now.fields.last;
    expect(added.name(Lang.te), 'కాలర్');
    final words = await SqliteDictionaryRepository(app).words();
    expect(words.singleWhere((w) => w.target == added.code).spoken, 'కాలర్');
  });

  test('the reminder of every coming day', () async {
    await add('ఈరోజు', 0);
    await add('రేపు', 1);
    await add('నిన్న', -1);
    final ready = await add('రెడీ', 1);
    await orders.setStatus(ready, OrderStatus.ready);
    final notes = reminderNotes(await orders.open(), today, Lang.te);
    expect(notes['2026-12-25']!.title, 'ఈరోజు ఇవ్వాల్సినవి: 1');
    expect(notes['2026-12-25']!.body, contains('ఈరోజు – బ్లౌజ్'));
    expect(notes['2026-12-25']!.body, contains('ఆలస్యమైనవి: 1'));
    expect(notes['2026-12-26']!.title, 'ఈరోజు ఇవ్వాల్సినవి: 2');
    expect(notes['2026-12-30']!.title, 'ఆలస్యమైనవి: 4');
    expect(notes['2026-12-24'], isNull);
    expect(reminderNotes(const [], today, Lang.te), isEmpty);
    // Across the end of the year too.
    expect(notes.containsKey('2027-01-02'), isTrue);
  });

  test('styles: kept, changed, removed, and the last price of each', () async {
    OrderInput input(String? style, int? price) => OrderInput(
      customerName: 'రమ',
      garment: garments[0],
      values: const {},
      deliveryDate: today,
      price: price,
      styleName: style,
    );
    final id = await orders.create(input('రౌండ్ నెక్', 500), const []);
    await orders.create(input('కుందన్', 900), const []);
    await orders.create(input(null, 300), const []);
    final uses = await orders.styleUses();
    expect(uses.map((u) => (u.style, u.price)), [
      (null, 300),
      ('కుందన్', 900),
      ('రౌండ్ నెక్', 500),
    ]);
    expect((await orders.details(id))!.summary.title.hi, 'राउंड नेक ब्लाउज़');
    await orders.update(id, input('', 500), const []);
    expect((await orders.details(id))!.summary.styleName ?? '', '');
  });

  test('a new garment: its own sizes, a new name, hidden', () async {
    final catalog = SqliteCatalogRepository(app);
    final fields = garments[0].fields.take(3).toList();
    final g = await catalog.addGarment('లెహంగా', fields);
    expect(g.fields.map((f) => f.code), fields.map((f) => f.code));
    expect(
      garments.expand((x) => x.fields).map((f) => f.id),
      isNot(contains(g.fields.first.id)),
    );
    await catalog.renameGarment(g.id, 'Lehenga', Lang.en);
    final named = (await catalog.garments()).last;
    expect((named.name(Lang.te), named.name(Lang.en)), ('లెహంగా', 'Lehenga'));
    await catalog.setGarmentActive(g.id, active: false);
    expect(await catalog.garments(), hasLength(2));
    expect((await catalog.allGarments()).last.active, isFalse);
  });
}
