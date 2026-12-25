import 'package:mana_tailor/data/db/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A fresh, real SQLite database in memory with the real schema and seed.
Future<AppDatabase> openTestDatabase({DateTime Function()? now}) {
  sqfliteFfiInit();
  return AppDatabase.open(
    factory: databaseFactoryFfiNoIsolate,
    path: inMemoryDatabasePath,
    now: now ?? DateTime.now,
    shared: false,
  );
}
