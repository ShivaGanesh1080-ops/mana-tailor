import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../core/calendar_date.dart';
import '../../core/voice/number_parser.dart';
import '../../core/voice/tokenizer.dart';
import '../db/app_database.dart';
import '../../l10n/msg.dart';
import '../models.dart';
import 'repositories.dart';

Msg _names(Map<String, Object?> row) => Msg(
  row['name_te']! as String,
  row['name_en']! as String,
  row['name_hi']! as String,
  row['name_ta']! as String,
);

class SqliteCatalogRepository implements CatalogRepository {
  SqliteCatalogRepository(this._app);
  final AppDatabase _app;

  @override
  Future<List<Garment>> garments() => _loadGarments(_app, activeOnly: true);
}

/// Old orders may use a garment or field that was later switched off, so
/// reading orders loads everything.
Future<List<Garment>> _loadGarments(
  AppDatabase app, {
  required bool activeOnly,
}) async {
  final active = activeOnly ? ' AND active = 1' : '';
  final garments = await app.db.query(
    'garment_types',
    where: 'shop_id = ?$active',
    whereArgs: [app.shopId],
    orderBy: 'sort_order',
  );
  final fields = await app.db.query(
    'measurement_fields',
    where: 'shop_id = ?$active',
    whereArgs: [app.shopId],
    orderBy: 'sort_order',
  );
  return [
    for (final g in garments)
      Garment(
        id: g['id']! as String,
        code: g['code']! as String,
        names: _names(g),
        fields: [
          for (final f in fields)
            if (f['garment_type_id'] == g['id'])
              MeasureField(
                id: f['id']! as String,
                code: f['code']! as String,
                names: _names(f),
                minEighths: f['min_eighths']! as int,
                maxEighths: f['max_eighths']! as int,
              ),
        ],
      ),
  ];
}

class SqliteDictionaryRepository implements DictionaryRepository {
  SqliteDictionaryRepository(this._app);
  final AppDatabase _app;

  @override
  Future<List<DictionaryWord>> words() async {
    final rows = await _app.db.query(
      'dictionary_words',
      where: 'shop_id = ?',
      whereArgs: [_app.shopId],
      orderBy: 'rowid',
    );
    return [
      for (final r in rows)
        DictionaryWord(
          id: r['id']! as String,
          kind: WordKind.values.byName(r['kind']! as String),
          target: r['target']! as String,
          spoken: r['spoken']! as String,
          verified: r['verified'] == 1,
        ),
    ];
  }

  @override
  Future<TeachProblem?> teach({
    required WordKind kind,
    required String target,
    required String spoken,
    bool replace = false,
  }) async {
    final tokens = Tokenizer.tokens(spoken);
    final key = tokens.join();
    if (key.isEmpty) return TeachProblem.empty;
    for (var i = 0; i < tokens.length; i++) {
      if (NumberParser.isNumberStart(tokens, i)) return TeachProblem.isNumber;
    }
    return _app.db.transaction((tx) async {
      final old = await tx.query(
        'dictionary_words',
        where: 'shop_id = ? AND kind = ? AND spoken_key = ?',
        whereArgs: [_app.shopId, kind.name, key],
      );
      if (old.isEmpty) {
        await _app.insert(tx, 'dictionary_words', {
          'kind': kind.name,
          'target': target,
          'spoken': tokens.join(' '),
          'spoken_key': key,
          'verified': 1,
        });
        return null;
      }
      if (old.single['target'] != target && !replace) {
        return TeachProblem.usedElsewhere;
      }
      await _app.update(tx, 'dictionary_words', old.single['id']! as String, {
        'target': target,
        'verified': 1,
      });
      return null;
    });
  }

  @override
  Future<void> markVerified(String id) =>
      _app.update(_app.db, 'dictionary_words', id, {'verified': 1});

  @override
  Future<void> delete(String id) => _app.db.delete(
    'dictionary_words',
    where: 'id = ? AND shop_id = ?',
    whereArgs: [id, _app.shopId],
  );
}

class SqliteCustomerRepository implements CustomerRepository {
  SqliteCustomerRepository(this._app);
  final AppDatabase _app;

  @override
  Future<List<Customer>> withName(String name) async {
    final rows = await _app.db.rawQuery(
      '''
SELECT c.*, o.delivery_date, o.garment_type_id
FROM customers c
LEFT JOIN orders o ON o.id = (
  SELECT id FROM orders WHERE customer_id = c.id
  ORDER BY created_at DESC LIMIT 1)
WHERE c.shop_id = ? AND c.name_key = ?
ORDER BY c.updated_at DESC''',
      [_app.shopId, customerNameKey(name)],
    );
    if (rows.isEmpty) return const [];
    final garments = await _loadGarments(_app, activeOnly: false);
    return [
      for (final r in rows)
        Customer(
          id: r['id']! as String,
          name: r['name']! as String,
          mobile: r['mobile'] as String?,
          lastOrderDate: r['delivery_date'] == null
              ? null
              : CalendarDate.parse(r['delivery_date']! as String),
          lastGarment: garments
              .where((g) => g.id == r['garment_type_id'])
              .firstOrNull,
        ),
    ];
  }

  @override
  Future<void> setMobile(String customerId, String mobile) =>
      _app.update(_app.db, 'customers', customerId, {'mobile': mobile});
}

String customerNameKey(String name) {
  final key = Tokenizer.key(name);
  return key.isEmpty ? name.trim().toLowerCase() : key;
}

class SqliteOrderRepository implements OrderRepository {
  SqliteOrderRepository(this._app);
  final AppDatabase _app;

  @override
  Future<String> create(OrderInput input, List<Transcript> transcripts) =>
      _app.db.transaction((tx) async {
        final customerId =
            input.customerId ?? await _newCustomer(tx, input.customerName);
        final date = input.deliveryDate.toIso();
        final orderId = await _app.insert(tx, 'orders', {
          'customer_id': customerId,
          'garment_type_id': input.garment.id,
          'status': OrderStatus.pending.name,
          'delivery_date': date,
        });
        await _writeMeasurements(tx, orderId, input);
        await _writeExtras(tx, orderId, customerId, input);
        await _writeTranscripts(tx, orderId, transcripts);
        await _app.insert(tx, 'delivery_date_history', {
          'order_id': orderId,
          'old_date': null,
          'new_date': date,
        });
        return orderId;
      });

  @override
  Future<void> update(
    String orderId,
    OrderInput input,
    List<Transcript> newTranscripts,
  ) => _app.db.transaction((tx) async {
    final old = (await tx.query(
      'orders',
      where: 'id = ? AND shop_id = ?',
      whereArgs: [orderId, _app.shopId],
    )).single;
    final customerId =
        input.customerId ??
        await _renamedCustomer(
          tx,
          old['customer_id']! as String,
          input.customerName,
        );
    final date = input.deliveryDate.toIso();
    await _app.update(tx, 'orders', orderId, {
      'customer_id': customerId,
      'garment_type_id': input.garment.id,
      'delivery_date': date,
    });
    if (old['customer_id'] != customerId) {
      await _dropUnusedCustomer(tx, old['customer_id']! as String);
    }
    await _writeMeasurements(tx, orderId, input);
    await _writeExtras(tx, orderId, customerId, input);
    await _writeTranscripts(tx, orderId, newTranscripts);
    if (old['delivery_date'] != date) {
      await _app.insert(tx, 'delivery_date_history', {
        'order_id': orderId,
        'old_date': old['delivery_date'],
        'new_date': date,
      });
    }
  });

  Future<String> _newCustomer(DatabaseExecutor tx, String name) => _app.insert(
    tx,
    'customers',
    {'name': name.trim(), 'name_key': customerNameKey(name)},
  );

  Future<int> _orderCount(DatabaseExecutor tx, String customerId) async =>
      Sqflite.firstIntValue(
        await tx.rawQuery('SELECT COUNT(*) FROM orders WHERE customer_id = ?', [
          customerId,
        ]),
      )!;

  /// Correcting the name on a customer's only order renames that customer.
  /// A customer with other orders is never renamed; a new one is made.
  Future<String> _renamedCustomer(
    DatabaseExecutor tx,
    String customerId,
    String name,
  ) async {
    if (await _orderCount(tx, customerId) > 1) return _newCustomer(tx, name);
    await _app.update(tx, 'customers', customerId, {
      'name': name.trim(),
      'name_key': customerNameKey(name),
    });
    return customerId;
  }

  Future<void> _dropUnusedCustomer(DatabaseExecutor tx, String id) async {
    if (await _orderCount(tx, id) == 0) {
      await tx.delete('customers', where: 'id = ?', whereArgs: [id]);
    }
  }

  Future<void> _writeMeasurements(
    DatabaseExecutor tx,
    String orderId,
    OrderInput input,
  ) async {
    final rows = await tx.query(
      'order_measurements',
      where: 'order_id = ?',
      whereArgs: [orderId],
    );
    final existing = {
      for (final r in rows) r['field_id']! as String: r['id']! as String,
    };
    for (final entry in input.values.entries) {
      final field = input.garment.field(entry.key)!;
      final values = {
        'value_eighths': entry.value.eighths,
        'source': entry.value.source.name,
        'range_confirmed': entry.value.rangeConfirmed ? 1 : 0,
      };
      final id = existing.remove(field.id);
      if (id == null) {
        await _app.insert(tx, 'order_measurements', {
          'order_id': orderId,
          'field_id': field.id,
          ...values,
        });
      } else {
        await _app.update(tx, 'order_measurements', id, values);
      }
    }
    for (final id in existing.values) {
      await tx.delete('order_measurements', where: 'id = ?', whereArgs: [id]);
    }
  }

  Future<void> _writeExtras(
    DatabaseExecutor tx,
    String orderId,
    String customerId,
    OrderInput input,
  ) async {
    if (input.mobile case final m?) {
      await _app.update(tx, 'customers', customerId, {'mobile': m});
    }
    if (input.price != null || input.designNote != null) {
      await _app.update(tx, 'orders', orderId, {
        'price_rupees': ?input.price,
        'design_note': ?input.designNote,
      });
    }
    if (input.advance case final a?) {
      await _writeAdvance(tx, orderId, a, input.advancePaidOn!);
    }
  }

  @override
  Future<int> openOn(CalendarDate day, {String? except}) async =>
      Sqflite.firstIntValue(
        await _app.db.rawQuery(
          "SELECT COUNT(*) FROM orders WHERE shop_id = ? AND "
          "delivery_date = ? AND status != 'delivered' AND id != ?",
          [_app.shopId, day.toIso(), except ?? ''],
        ),
      )!;

  Future<void> _writeTranscripts(
    DatabaseExecutor tx,
    String orderId,
    List<Transcript> transcripts,
  ) async {
    for (final t in transcripts) {
      await _app.insert(tx, 'order_transcripts', {
        'order_id': orderId,
        'step': t.step,
        'heard_text': t.text,
        'other_guesses': jsonEncode(t.otherGuesses),
        'heard_at': t.heardAt.toUtc().toIso8601String(),
      });
    }
  }

  @override
  Future<void> addTranscripts(String orderId, List<Transcript> transcripts) =>
      _app.db.transaction((tx) => _writeTranscripts(tx, orderId, transcripts));

  @override
  Future<void> setDesignNote(String orderId, String note) =>
      _app.update(_app.db, 'orders', orderId, {'design_note': note});

  @override
  Future<void> setPrice(String orderId, int rupees) =>
      _app.update(_app.db, 'orders', orderId, {'price_rupees': rupees});

  @override
  Future<void> setAdvance(String orderId, int rupees, CalendarDate paidOn) =>
      _app.db.transaction((tx) => _writeAdvance(tx, orderId, rupees, paidOn));

  Future<void> _writeAdvance(
    DatabaseExecutor tx,
    String orderId,
    int rupees,
    CalendarDate paidOn,
  ) async {
    final old = await tx.query(
      'payments',
      where: "order_id = ? AND kind = 'advance'",
      whereArgs: [orderId],
    );
    final values = {'amount_rupees': rupees, 'paid_on': paidOn.toIso()};
    if (old.isEmpty) {
      await _app.insert(tx, 'payments', {
        'order_id': orderId,
        'kind': 'advance',
        ...values,
      });
    } else if (old.single['amount_rupees'] != rupees) {
      await _app.update(tx, 'payments', old.single['id']! as String, values);
    }
  }

  @override
  Future<void> addPhoto(String orderId, PhotoKind kind, String fileName) =>
      _app.insert(_app.db, 'order_photos', {
        'order_id': orderId,
        'kind': kind.name,
        'file_name': fileName,
      });

  static const _summarySql = '''
SELECT o.*, c.name AS customer_name, c.mobile AS customer_mobile
FROM orders o JOIN customers c ON c.id = o.customer_id
WHERE o.shop_id = ?''';

  OrderSummary _summary(Row r, List<Garment> garments) => OrderSummary(
    id: r['id']! as String,
    customer: Customer(
      id: r['customer_id']! as String,
      name: r['customer_name']! as String,
      mobile: r['customer_mobile'] as String?,
    ),
    garment: garments.firstWhere((g) => g.id == r['garment_type_id']),
    deliveryDate: CalendarDate.parse(r['delivery_date']! as String),
    status: OrderStatus.values.byName(r['status']! as String),
  );

  @override
  Future<List<OrderSummary>> recent({int limit = 50}) async {
    final rows = await _app.db.rawQuery(
      '$_summarySql ORDER BY o.created_at DESC LIMIT ?',
      [_app.shopId, limit],
    );
    final garments = await _loadGarments(_app, activeOnly: false);
    return [for (final r in rows) _summary(r, garments)];
  }

  @override
  Future<OrderDetails?> details(String orderId) async {
    final rows = await _app.db.rawQuery('$_summarySql AND o.id = ?', [
      _app.shopId,
      orderId,
    ]);
    if (rows.isEmpty) return null;
    Future<List<Row>> children(String table, String orderBy) => _app.db.query(
      table,
      where: 'order_id = ?',
      whereArgs: [orderId],
      orderBy: orderBy,
    );
    final row = rows.single;
    final summary = _summary(row, await _loadGarments(_app, activeOnly: false));
    final codes = {for (final f in summary.garment.fields) f.id: f.code};
    final measurements = await children('order_measurements', 'created_at');
    final transcripts = await children('order_transcripts', 'heard_at');
    final photos = await children('order_photos', 'created_at');
    final payments = await children('payments', 'created_at');
    return OrderDetails(
      summary: summary,
      values: {
        for (final m in measurements)
          codes[m['field_id']]!: MeasuredValue(
            eighths: m['value_eighths']! as int,
            source: ValueSource.values.byName(m['source']! as String),
            rangeConfirmed: m['range_confirmed'] == 1,
          ),
      },
      transcripts: [
        for (final t in transcripts)
          Transcript(
            step: t['step']! as String,
            text: t['heard_text']! as String,
            otherGuesses: (jsonDecode(t['other_guesses']! as String) as List)
                .cast(),
            heardAt: DateTime.parse(t['heard_at']! as String),
          ),
      ],
      photos: [
        for (final p in photos)
          OrderPhoto(
            id: p['id']! as String,
            kind: PhotoKind.values.byName(p['kind']! as String),
            fileName: p['file_name']! as String,
          ),
      ],
      paidRupees: [for (final p in payments) p['amount_rupees']! as int],
      priceRupees: row['price_rupees'] as int?,
      designNote: row['design_note'] as String?,
    );
  }
}

class SqliteSettingsRepository implements SettingsRepository {
  SqliteSettingsRepository(this._app);
  final AppDatabase _app;

  @override
  Future<String?> read(String key) async {
    final rows = await _app.db.query(
      'settings',
      where: 'shop_id = ? AND key = ?',
      whereArgs: [_app.shopId, key],
    );
    return rows.isEmpty ? null : rows.single['value']! as String;
  }

  @override
  Future<void> write(String key, String? value) =>
      _app.db.transaction((tx) async {
        final rows = await tx.query(
          'settings',
          columns: ['id'],
          where: 'shop_id = ? AND key = ?',
          whereArgs: [_app.shopId, key],
        );
        final id = rows.isEmpty ? null : rows.single['id']! as String;
        if (value == null) {
          if (id != null) {
            await tx.delete('settings', where: 'id = ?', whereArgs: [id]);
          }
        } else if (id == null) {
          await _app.insert(tx, 'settings', {'key': key, 'value': value});
        } else {
          await _app.update(tx, 'settings', id, {'value': value});
        }
      });
}
