import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../config/app_config.dart';
import '../../core/calendar_date.dart';
import '../../core/eighths.dart';
import '../../core/voice/name_sound.dart';
import '../../core/voice/number_parser.dart';
import '../../core/voice/styles.dart';
import '../../core/voice/tokenizer.dart';
import '../db/app_database.dart';
import '../../l10n/lang.dart';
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

  @override
  Future<String> shopName() async =>
      (await _app.db.query(
            'shops',
            where: 'id = ?',
            whereArgs: [_app.shopId],
          )).single['name']!
          as String;

  @override
  Future<void> setShopName(String name) =>
      _app.update(_app.db, 'shops', _app.shopId, {'name': name.trim()});

  @override
  Future<List<Garment>> allGarments() => _loadGarments(_app, activeOnly: false);

  @override
  Future<void> renameField(String fieldId, String name, Lang lang) =>
      _app.update(_app.db, 'measurement_fields', fieldId, {
        'name_${lang.name}': name.trim(),
      });

  @override
  Future<void> setFieldRange(String fieldId, int min, int max) => _app.update(
    _app.db,
    'measurement_fields',
    fieldId,
    {'min_eighths': min, 'max_eighths': max},
  );

  @override
  Future<void> setFieldActive(String fieldId, {required bool active}) =>
      _app.update(_app.db, 'measurement_fields', fieldId, {
        'active': active ? 1 : 0,
      });

  @override
  Future<void> moveFieldUp(Garment garment, MeasureField field) =>
      _app.db.transaction((tx) async {
        final order = [for (final f in garment.fields) f.id];
        final at = order.indexOf(field.id);
        if (at <= 0) return;
        order
          ..removeAt(at)
          ..insert(at - 1, field.id);
        for (final (i, id) in order.indexed) {
          await _app.update(tx, 'measurement_fields', id, {'sort_order': i});
        }
      });

  @override
  Future<void> addField(Garment garment, String name) =>
      _app.db.transaction((tx) async {
        final text = name.trim();
        final code = 'own_${AppDatabase.newId()}';
        await _app.insert(tx, 'measurement_fields', {
          'garment_type_id': garment.id,
          'code': code,
          for (final l in Lang.values) 'name_${l.name}': text,
          'min_eighths': 1,
          'max_eighths': AppConfig.tapeMaxInches * Eighths.perInch,
          'sort_order': garment.fields.length,
        });
        await _nameIsWord(tx, WordKind.field, code, text);
      });

  /// Its name is also the word that means it, if that word is free.
  Future<void> _nameIsWord(
    DatabaseExecutor tx,
    WordKind kind,
    String code,
    String name,
  ) async {
    final tokens = Tokenizer.tokens(name);
    final taken = await tx.query(
      'dictionary_words',
      where: 'shop_id = ? AND kind = ? AND spoken_key = ?',
      whereArgs: [_app.shopId, kind.name, tokens.join()],
    );
    if (tokens.isEmpty || taken.isNotEmpty) return;
    await _app.insert(tx, 'dictionary_words', {
      'kind': kind.name,
      'target': code,
      'spoken': tokens.join(' '),
      'spoken_key': tokens.join(),
      'verified': 1,
    });
  }

  @override
  Future<Garment> addGarment(String name, List<MeasureField> fields) async {
    final text = name.trim();
    final code = 'own_${AppDatabase.newId()}';
    await _app.db.transaction((tx) async {
      final last = await tx.rawQuery(
        'SELECT MAX(sort_order) AS n FROM garment_types WHERE shop_id = ?',
        [_app.shopId],
      );
      final id = await _app.insert(tx, 'garment_types', {
        'code': code,
        for (final l in Lang.values) 'name_${l.name}': text,
        'sort_order': (last.single['n'] as int? ?? -1) + 1,
      });
      for (final (i, f) in fields.indexed) {
        await _app.insert(tx, 'measurement_fields', {
          'garment_type_id': id,
          'code': f.code,
          for (final l in Lang.values) 'name_${l.name}': f.name(l),
          'min_eighths': f.minEighths,
          'max_eighths': f.maxEighths,
          'sort_order': i,
        });
      }
      await _nameIsWord(tx, WordKind.garment, code, text);
    });
    return (await garments()).firstWhere((g) => g.code == code);
  }

  @override
  Future<void> renameGarment(String garmentId, String name, Lang lang) =>
      _app.update(_app.db, 'garment_types', garmentId, {
        'name_${lang.name}': name.trim(),
      });

  @override
  Future<void> setGarmentActive(String garmentId, {required bool active}) =>
      _app.update(_app.db, 'garment_types', garmentId, {
        'active': active ? 1 : 0,
      });
}

class SqliteDesignRepository implements DesignRepository {
  SqliteDesignRepository(this._app);
  final AppDatabase _app;

  @override
  Future<List<Design>> all() async {
    final rows = await _app.db.query(
      'designs',
      where: 'shop_id = ?',
      whereArgs: [_app.shopId],
      orderBy: 'created_at DESC, rowid DESC',
    );
    final garments = await _loadGarments(_app, activeOnly: false);
    return [
      for (final r in rows)
        Design(
          id: r['id']! as String,
          name: r['name']! as String,
          garment: garments.firstWhere((g) => g.id == r['garment_type_id']),
          priceRupees: r['price_rupees'] as int?,
          fileName: r['file_name'] as String?,
        ),
    ];
  }

  @override
  Future<void> save({
    required String name,
    required Garment garment,
    int? priceRupees,
    String? fileName,
    String? id,
  }) async {
    final values = {
      'name': name.trim(),
      'garment_type_id': garment.id,
      'price_rupees': priceRupees,
      'file_name': fileName,
    };
    if (id == null) {
      await _app.insert(_app.db, 'designs', values);
    } else {
      await _app.update(_app.db, 'designs', id, values);
    }
  }

  @override
  Future<void> delete(String id) => _app.db.delete(
    'designs',
    where: 'id = ? AND shop_id = ?',
    whereArgs: [id, _app.shopId],
  );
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
    orderBy: 'sort_order, rowid',
  );
  return [
    for (final g in garments)
      Garment(
        id: g['id']! as String,
        code: g['code']! as String,
        names: _names(g),
        active: g['active'] == 1,
        fields: [
          for (final f in fields)
            if (f['garment_type_id'] == g['id'])
              MeasureField(
                id: f['id']! as String,
                code: f['code']! as String,
                names: _names(f),
                minEighths: f['min_eighths']! as int,
                maxEighths: f['max_eighths']! as int,
                active: f['active'] == 1,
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
    if (kind == WordKind.number) {
      // It must not change what is already a number or another word.
      if (NumberParser.matchAt(tokens, 0)?.end == tokens.length ||
          tokens.any((t) => t.contains(RegExp(r'\d')))) {
        return TeachProblem.isNumber;
      }
      final other = await _app.db.query(
        'dictionary_words',
        where: 'shop_id = ? AND kind != ? AND spoken_key = ?',
        whereArgs: [_app.shopId, kind.name, key],
      );
      if (other.isNotEmpty) return TeachProblem.usedElsewhere;
    } else {
      for (var i = 0; i < tokens.length; i++) {
        if (NumberParser.isNumberStart(tokens, i)) return TeachProblem.isNumber;
      }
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
  Future<List<Customer>> withName(String name) =>
      _find('c.name_key = ?', [customerNameKey(name)]);

  @override
  Future<Customer?> byId(String id) async =>
      (await _find('c.id = ?', [id])).firstOrNull;

  @override
  Future<List<Customer>> search(String text) async {
    final digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 3) return _find('instr(c.mobile, ?) > 0', [digits]);
    final key = Tokenizer.key(text);
    if (key.isEmpty) return _find('1 = 1', const []);
    final found = await _find('instr(c.name_key, ?) > 0', [key]);
    if (found.isNotEmpty) return found;
    // "Lakshmi" also finds లక్ష్మి.
    final said = Tokenizer.tokens(text);
    final alike = [
      for (final r in await _app.db.query(
        'customers',
        columns: ['id', 'name'],
        where: 'shop_id = ?',
        whereArgs: [_app.shopId],
      ))
        if (NameSound.match(said, r['name']! as String) > 0) r['id']! as String,
    ].take(200).toList();
    if (alike.isEmpty) return const [];
    return _find(
      'c.id IN (${List.filled(alike.length, '?').join(', ')})',
      alike,
    );
  }

  Future<List<Customer>> _find(String where, List<Object?> args) async {
    final rows = await _app.db.rawQuery(
      '''
SELECT c.*, o.delivery_date, o.garment_type_id, o.style_name,
  (SELECT COUNT(*) FROM orders WHERE customer_id = c.id) AS order_count
FROM customers c
LEFT JOIN orders o ON o.id = (
  SELECT id FROM orders WHERE customer_id = c.id
  ORDER BY created_at DESC LIMIT 1)
WHERE c.shop_id = ? AND $where
ORDER BY COALESCE(o.created_at, c.updated_at) DESC
LIMIT 200''',
      [_app.shopId, ...args],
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
          lastStyle: r['style_name'] as String?,
          orderCount: r['order_count']! as int,
        ),
    ];
  }

  @override
  Future<void> setName(String customerId, String name) => _app.update(
    _app.db,
    'customers',
    customerId,
    {'name': name.trim(), 'name_key': customerNameKey(name)},
  );

  @override
  Future<void> setMobile(String customerId, String mobile) =>
      _app.update(_app.db, 'customers', customerId, {'mobile': mobile});

  @override
  Future<List<String>> delete(String customerId) =>
      _app.db.transaction((tx) async {
        final files = await _photoFiles(
          tx,
          'order_id IN (SELECT id FROM orders WHERE customer_id = ?)',
          customerId,
        );
        final args = [customerId, _app.shopId];
        await tx.delete(
          'orders',
          where: 'customer_id = ? AND shop_id = ?',
          whereArgs: args,
        );
        await tx.delete(
          'customers',
          where: 'id = ? AND shop_id = ?',
          whereArgs: args,
        );
        return _unused(tx, files);
      });
}

Future<List<String>> _photoFiles(
  DatabaseExecutor tx,
  String where,
  String id,
) async => [
  for (final r in await tx.query(
    'order_photos',
    columns: ['file_name'],
    where: where,
    whereArgs: [id],
  ))
    r['file_name']! as String,
];

/// Those of [files] that no order and no design shows.
Future<List<String>> _unused(DatabaseExecutor tx, List<String> files) async {
  final unused = <String>[];
  for (final f in files.toSet()) {
    final used = Sqflite.firstIntValue(
      await tx.rawQuery(
        'SELECT (SELECT COUNT(*) FROM order_photos WHERE file_name = ?) + '
        '(SELECT COUNT(*) FROM designs WHERE file_name = ?)',
        [f, f],
      ),
    )!;
    if (used == 0) unused.add(f);
  }
  return unused;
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
        // A half-finished order may name a customer deleted meanwhile.
        final known = await tx.query(
          'customers',
          columns: ['id'],
          where: 'id = ? AND shop_id = ?',
          whereArgs: [input.customerId ?? '', _app.shopId],
        );
        final customerId = known.isEmpty
            ? await _newCustomer(tx, input.customerName)
            : input.customerId!;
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
    if (input.price != null ||
        input.designNote != null ||
        input.styleName != null ||
        input.designId != null) {
      await _app.update(tx, 'orders', orderId, {
        'price_rupees': ?input.price,
        'design_note': ?input.designNote,
        'design_id': ?input.designId,
        if (input.styleName case final s?)
          'style_name': s.trim().isEmpty ? null : s.trim(),
      });
    }
    if (input.advance case final a?) {
      await _writeAdvance(tx, orderId, a, input.advancePaidOn!);
    }
  }

  @override
  Future<List<OrderSummary>> open() => _list(
    "AND o.status != 'delivered' ORDER BY o.delivery_date, o.created_at",
  );

  @override
  Future<List<OrderSummary>> ofCustomer(String customerId) =>
      _list('AND o.customer_id = ? ORDER BY o.created_at DESC', [customerId]);

  @override
  Future<List<OrderSummary>> delivered({int limit = 100}) => _list(
    "AND o.status = 'delivered' ORDER BY o.updated_at DESC LIMIT ?",
    [limit],
  );

  @override
  Future<Map<String, MeasuredValue>> lastMeasures(
    String customerId,
    String garmentId,
  ) async {
    final rows = await _app.db.rawQuery(
      '''
SELECT f.code, m.value_eighths, m.source, m.range_confirmed
FROM order_measurements m
JOIN measurement_fields f ON f.id = m.field_id AND f.active = 1
WHERE m.order_id = (
  SELECT id FROM orders
  WHERE customer_id = ? AND garment_type_id = ? AND shop_id = ?
    AND EXISTS (SELECT 1 FROM order_measurements WHERE order_id = orders.id)
  ORDER BY created_at DESC LIMIT 1)''',
      [customerId, garmentId, _app.shopId],
    );
    return {
      for (final r in rows)
        r['code']! as String: MeasuredValue(
          eighths: r['value_eighths']! as int,
          source: ValueSource.values.byName(r['source']! as String),
          rangeConfirmed: r['range_confirmed'] == 1,
        ),
    };
  }

  @override
  Future<List<String>> delete(String orderId) =>
      _app.db.transaction((tx) async {
        final files = await _photoFiles(tx, 'order_id = ?', orderId);
        await tx.delete(
          'orders',
          where: 'id = ? AND shop_id = ?',
          whereArgs: [orderId, _app.shopId],
        );
        return _unused(tx, files);
      });

  @override
  Future<List<String>> deletePhoto(String photoId) =>
      _app.db.transaction((tx) async {
        final files = await _photoFiles(tx, 'id = ?', photoId);
        await tx.delete(
          'order_photos',
          where: 'id = ? AND shop_id = ?',
          whereArgs: [photoId, _app.shopId],
        );
        return _unused(tx, files);
      });

  @override
  Future<void> setStatus(String orderId, OrderStatus status) =>
      _app.update(_app.db, 'orders', orderId, {'status': status.name});

  @override
  Future<void> changeDate(String orderId, CalendarDate date) =>
      _app.db.transaction((tx) async {
        final old = await tx.query(
          'orders',
          columns: ['delivery_date'],
          where: 'id = ? AND shop_id = ?',
          whereArgs: [orderId, _app.shopId],
        );
        final before = old.single['delivery_date']! as String;
        if (before == date.toIso()) return;
        await _app.update(tx, 'orders', orderId, {
          'delivery_date': date.toIso(),
        });
        await _app.insert(tx, 'delivery_date_history', {
          'order_id': orderId,
          'old_date': before,
          'new_date': date.toIso(),
        });
      });

  @override
  Future<void> addPayment(
    String orderId,
    int rupees,
    PayMethod method,
    CalendarDate paidOn,
  ) => _app.insert(_app.db, 'payments', {
    'order_id': orderId,
    'kind': 'balance',
    'amount_rupees': rupees,
    'method': method.name,
    'paid_on': paidOn.toIso(),
  });

  @override
  Future<void> deletePayment(String paymentId) => _app.db.delete(
    'payments',
    where: 'id = ? AND shop_id = ?',
    whereArgs: [paymentId, _app.shopId],
  );

  @override
  Future<void> setMeasurement(
    String orderId,
    MeasureField field,
    MeasuredValue? value,
  ) => _app.db.transaction((tx) async {
    final old = await tx.query(
      'order_measurements',
      columns: ['id'],
      where: 'order_id = ? AND field_id = ?',
      whereArgs: [orderId, field.id],
    );
    final id = old.isEmpty ? null : old.single['id']! as String;
    if (value == null) {
      if (id != null) {
        await tx.delete('order_measurements', where: 'id = ?', whereArgs: [id]);
      }
      return;
    }
    final row = {
      'value_eighths': value.eighths,
      'source': value.source.name,
      'range_confirmed': value.rangeConfirmed ? 1 : 0,
    };
    if (id == null) {
      await _app.insert(tx, 'order_measurements', {
        'order_id': orderId,
        'field_id': field.id,
        ...row,
      });
    } else {
      await _app.update(tx, 'order_measurements', id, row);
    }
  });

  @override
  Future<void> setStyle(String orderId, GarmentStyle style) =>
      _app.update(_app.db, 'orders', orderId, {
        'neck_front': style.neckFront,
        'neck_back': style.neckBack,
        'sleeve': style.sleeve,
      });

  @override
  Future<void> setDesign(String orderId, Design design) => _app.update(
    _app.db,
    'orders',
    orderId,
    {'design_id': design.id, 'design_note': design.name},
  );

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
  Future<List<StyleUse>> styleUses() async => [
    for (final r in await _app.db.query(
      'orders',
      columns: ['garment_type_id', 'style_name', 'price_rupees'],
      where:
          'shop_id = ? AND '
          '(style_name IS NOT NULL OR price_rupees IS NOT NULL)',
      whereArgs: [_app.shopId],
      orderBy: 'created_at DESC, rowid DESC',
    ))
      (
        garmentId: r['garment_type_id']! as String,
        style: r['style_name'] as String?,
        price: r['price_rupees'] as int?,
      ),
  ];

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
SELECT o.*, c.name AS customer_name, c.mobile AS customer_mobile,
  (SELECT COALESCE(SUM(amount_rupees), 0) FROM payments
    WHERE order_id = o.id) AS paid_total,
  (SELECT file_name FROM designs WHERE id = o.design_id) AS design_file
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
    priceRupees: r['price_rupees'] as int?,
    paidTotal: r['paid_total']! as int,
    styleName: r['style_name'] as String?,
  );

  @override
  Future<List<OrderSummary>> recent({int limit = 50}) =>
      _list('ORDER BY o.created_at DESC LIMIT ?', [limit]);

  Future<List<OrderSummary>> _list(
    String rest, [
    List<Object?> args = const [],
  ]) async {
    final rows = await _app.db.rawQuery('$_summarySql $rest', [
      _app.shopId,
      ...args,
    ]);
    if (rows.isEmpty) return const [];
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
    final shapes = StyleBook.shapes(row['style_name'] as String?);
    final summary = _summary(row, await _loadGarments(_app, activeOnly: false));
    final codes = {for (final f in summary.garment.fields) f.id: f.code};
    final measurements = await children('order_measurements', 'created_at');
    final transcripts = await children('order_transcripts', 'heard_at');
    final photos = await children('order_photos', 'created_at');
    final payments = await children('payments', 'created_at, rowid');
    final dates = await children('delivery_date_history', 'created_at, rowid');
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
      payments: [
        for (final p in payments)
          Payment(
            id: p['id']! as String,
            rupees: p['amount_rupees']! as int,
            paidOn: CalendarDate.parse(p['paid_on']! as String),
            isAdvance: p['kind'] == 'advance',
            method: PayMethod.values.asNameMap()[p['method']],
          ),
      ],
      dateChanges: [
        for (final d in dates)
          if (d['old_date'] case final String old)
            DateChange(
              CalendarDate.parse(old),
              CalendarDate.parse(d['new_date']! as String),
            ),
      ],
      designNote: row['design_note'] as String?,
      designFile: row['design_file'] as String?,
      style: GarmentStyle(
        neckFront: row['neck_front'] as String? ?? shapes.neck,
        neckBack: row['neck_back'] as String?,
        sleeve: row['sleeve'] as String? ?? shapes.sleeve,
      ),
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
