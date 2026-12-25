import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../config/app_config.dart';
import '../../core/voice/tokenizer.dart';
import 'schema.dart';
import 'seed.dart';

typedef Row = Map<String, Object?>;

/// Opens the database and adds the columns every record must have.
class AppDatabase {
  AppDatabase._(this.db, this.shopId, this._now);

  final Database db;
  final String shopId;
  final DateTime Function() _now;

  static const _uuid = Uuid();
  static String newId() => _uuid.v4();

  static Future<AppDatabase> open({
    required DatabaseFactory factory,
    required String path,
    DateTime Function() now = DateTime.now,
  }) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          final batch = db.batch();
          schemaV1.forEach(batch.execute);
          _seed(batch, now().toUtc().toIso8601String());
          await batch.commit(noResult: true);
        },
      ),
    );
    final shop = await db.query('shops', columns: ['id'], limit: 1);
    return AppDatabase._(db, shop.single['id']! as String, now);
  }

  static void _seed(Batch batch, String at) {
    final shopId = newId();
    Row row(Row values, [String? id]) => {
      'id': id ?? newId(),
      'shop_id': shopId,
      'created_at': at,
      'updated_at': at,
      ...values,
    };

    batch.insert('shops', row({'name': AppConfig.appName.te}, shopId));
    for (final (gi, g) in seedGarments.indexed) {
      final garmentId = newId();
      batch.insert(
        'garment_types',
        row({
          'code': g.code,
          'name_te': g.name.te,
          'name_en': g.name.en,
          'name_hi': g.name.hi,
          'name_ta': g.name.ta,
          'sort_order': gi,
        }, garmentId),
      );
      for (final (fi, f) in g.fields.indexed) {
        batch.insert(
          'measurement_fields',
          row({
            'garment_type_id': garmentId,
            'code': f.code,
            'name_te': f.name.te,
            'name_en': f.name.en,
            'name_hi': f.name.hi,
            'name_ta': f.name.ta,
            'min_eighths': f.minInches * 8,
            'max_eighths': f.maxInches * 8,
            'sort_order': fi,
          }),
        );
      }
    }
    void words(String kind, Map<String, List<String>> all) {
      all.forEach((target, spoken) {
        for (final s in spoken) {
          batch.insert(
            'dictionary_words',
            row({
              'kind': kind,
              'target': target,
              'spoken': s,
              'spoken_key': Tokenizer.key(s),
              'verified': 0,
            }),
          );
        }
      });
    }

    words('field', seedFieldWords);
    words('garment', seedGarmentWords);
  }

  String timestamp() => _now().toUtc().toIso8601String();

  Future<String> insert(DatabaseExecutor ex, String table, Row values) async {
    final id = newId();
    final at = timestamp();
    await ex.insert(table, {
      'id': id,
      'shop_id': shopId,
      'created_at': at,
      'updated_at': at,
      ...values,
    });
    return id;
  }

  Future<void> update(
    DatabaseExecutor ex,
    String table,
    String id,
    Row values,
  ) async {
    final changed = await ex.update(
      table,
      {...values, 'updated_at': timestamp()},
      where: 'id = ? AND shop_id = ?',
      whereArgs: [id, shopId],
    );
    if (changed != 1) throw StateError('$table row $id was not found');
  }

  Future<void> close() => db.close();
}
