import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/data/db/app_database.dart';
import 'package:mana_tailor/data/db/schema.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/data/repositories/sqlite_repositories.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('a phone with version 1 keeps everything', () async {
    sqfliteFfiInit();
    final dir = Directory.systemTemp.createTempSync('v1');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/tailor.db';

    // Exactly what the first version of the app made.
    const at = '2026-12-01T00:00:00.000Z';
    final old = await databaseFactoryFfiNoIsolate.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          for (final sql in schemaV1) {
            await db.execute(sql);
          }
        },
      ),
    );
    Future<void> add(String table, Map<String, Object?> row) => old.insert(
      table,
      {'shop_id': 'shop', 'created_at': at, 'updated_at': at, ...row},
    );
    await add('shops', {'id': 'shop', 'name': 'మన టైలర్'});
    await add('customers', {'id': 'c', 'name': 'రమ', 'name_key': 'రమ'});
    await add('garment_types', {
      'id': 'g',
      'code': 'blouse',
      'name_te': 'బ్లౌజ్',
      'name_en': 'Blouse',
      'name_hi': 'x',
      'name_ta': 'x',
      'sort_order': 0,
    });
    await add('measurement_fields', {
      'id': 'f',
      'garment_type_id': 'g',
      'code': 'waist',
      'name_te': 'నడుము',
      'name_en': 'Waist',
      'name_hi': 'x',
      'name_ta': 'x',
      'min_eighths': 160,
      'max_eighths': 416,
      'sort_order': 0,
    });
    await add('orders', {
      'id': 'o',
      'customer_id': 'c',
      'garment_type_id': 'g',
      'delivery_date': '2026-12-28',
      'status': 'pending',
      'price_rupees': 500,
    });
    await add('order_measurements', {
      'id': 'm',
      'order_id': 'o',
      'field_id': 'f',
      'value_eighths': 225,
      'source': 'voice',
      'range_confirmed': 0,
    });
    await old.close();

    final app = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: path,
    );
    addTearDown(app.close);
    final orders = SqliteOrderRepository(app);
    final d = (await orders.details('o'))!;
    expect(d.summary.customer.name, 'రమ');
    expect(d.values['waist']!.eighths, 225);
    expect(d.balance, 500);
    // The new parts work on the old data.
    final garment = (await SqliteCatalogRepository(app).garments()).single;
    await SqliteDesignRepository(app).save(name: 'నెమలి', garment: garment);
    final design = (await SqliteDesignRepository(app).all()).single;
    await orders.setDesign('o', design);
    await orders.setStyle('o', const GarmentStyle(neckFront: 'round'));
    final changed = (await orders.details('o'))!;
    expect(changed.designNote, 'నెమలి');
    expect(changed.style.neckFront, 'round');

    // An upgraded phone and a new phone have the same tables.
    Future<List<Object?>> shape(Database db) async => [
      for (final t in allTables)
        (await db.rawQuery('PRAGMA table_info($t)')).toString(),
    ];
    final fresh = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    addTearDown(fresh.close);
    expect(await shape(app.db), await shape(fresh.db));
  });

  test(
    'a phone with version 2.0 keeps its words and learns new kinds',
    () async {
      sqfliteFfiInit();
      final dir = Directory.systemTemp.createTempSync('v2');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}/tailor.db';
      const at = '2026-12-01T00:00:00.000Z';
      final old = await databaseFactoryFfiNoIsolate.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, _) async {
            for (final sql in [...schemaV1, ...schemaV2]) {
              await db.execute(sql);
            }
          },
        ),
      );
      Future<void> add(String table, Map<String, Object?> row) => old.insert(
        table,
        {'shop_id': 'shop', 'created_at': at, 'updated_at': at, ...row},
      );
      await add('shops', {'id': 'shop', 'name': 'మన టైలర్'});
      await add('dictionary_words', {
        'id': 'w',
        'kind': 'field',
        'target': 'chest',
        'spoken': 'చతి',
        'spoken_key': 'చతి',
        'verified': 1,
      });
      // Taught by the tailor; a new starter word has the same letters.
      await add('dictionary_words', {
        'id': 'w2',
        'kind': 'field',
        'target': 'hip',
        'spoken': 'waste',
        'spoken_key': 'waste',
        'verified': 1,
      });
      final before = await old.query('dictionary_words');
      await old.close();

      final app = await AppDatabase.open(
        factory: databaseFactoryFfiNoIsolate,
        path: path,
      );
      addTearDown(app.close);
      final after = await app.db.query('dictionary_words');
      expect(after.take(2), before);
      expect(after.where((w) => w['spoken_key'] == 'waste'), hasLength(1));
      final words = SqliteDictionaryRepository(app);
      final count = (await words.words()).length;
      expect(count, after.length);
      expect(after.map((w) => w['spoken']), contains('தோல்'));
      expect(
        await words.teach(
          kind: WordKind.style,
          target: 'round_neck',
          spoken: 'రౌండు నెట్',
        ),
        isNull,
      );
      expect(await words.words(), hasLength(count + 1));
    },
  );
}
