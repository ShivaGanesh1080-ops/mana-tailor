import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/data/db/schema.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/data/repositories/repositories.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/services/backup.dart';

import '../support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late Harness old;
  late Harness fresh;
  late String orderId;

  Future<Map<String, Object?>> dump(Harness h) async => {
    for (final t in allTables)
      t: await h.db.db.query(
        t,
        where: t == 'settings' ? "key = 'day_limit'" : null,
        orderBy: 'id',
      ),
  };
  Matcher backupProblem(BackupProblem p) =>
      throwsA(isA<BackupException>().having((e) => e.problem, 'problem', p));

  /// The same zip with some entries changed or left out.
  File changed(File zip, Map<String, List<int>?> changes) {
    final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
    final next = Archive();
    for (final f in archive.files) {
      final bytes = changes.containsKey(f.name)
          ? changes[f.name]
          : f.readBytes()!;
      if (bytes != null) next.addFile(ArchiveFile.bytes(f.name, bytes));
    }
    return File('${root.path}/changed.zip')
      ..writeAsBytesSync(ZipEncoder().encodeBytes(next));
  }

  Map<String, Object?> manifestOf(File zip) => jsonDecode(
    utf8.decode(
      ZipDecoder()
          .decodeBytes(zip.readAsBytesSync())
          .findFile('manifest.json')!
          .readBytes()!,
    ),
  ) as Map<String, Object?>;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('backup');
    old = await Harness.create(photoFolder: Directory('${root.path}/old'));
    fresh = await Harness.create(photoFolder: Directory('${root.path}/new'));
    final app = old.app;
    final g = (await app.catalog.garments()).first;
    final picture = File('${root.path}/pic.jpg')
      ..writeAsBytesSync(List.generate(200000, (i) => i * 7 % 251));
    final design = await app.photoStore.add(picture.path);
    await app.designs.save(
      name: 'నెమలి',
      garment: g,
      priceRupees: 650,
      fileName: design,
    );
    orderId = await app.orders.create(
      OrderInput(
        customerName: 'సత్యవతి',
        mobile: '9848022338',
        garment: g,
        values: {
          'chest': const MeasuredValue(eighths: 289, source: ValueSource.voice),
        },
        deliveryDate: CalendarDate(2026, 12, 30),
        price: 800,
        advance: 300,
        advancePaidOn: CalendarDate(2026, 12, 25),
      ),
      const [],
    );
    await app.orders.addPhoto(
      orderId,
      PhotoKind.values.first,
      await app.photoStore.add(picture.path),
    );
    await app.setDayLimit(7);
    await app.setShopName('సత్య టైలర్స్');
  });
  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 30));
    await old.db.close();
    await fresh.db.close();
    root.deleteSync(recursive: true);
  });

  test('another phone gets every row and photo back', () async {
    final file = await old.app.backup.create();
    expect(file.path, endsWith('mana-tailor-2026-12-25-1000.zip'));
    final checked = await fresh.app.backup.check(file);
    expect((checked.orders, checked.customers), (1, 1));
    expect(checked.photos, hasLength(2));
    expect(checked.shopName, 'సత్య టైలర్స్');
    expect(await fresh.app.orders.open(), isEmpty, reason: 'only looked');

    await fresh.app.restoreBackup(checked, isBackup: true);
    expect(await dump(fresh), await dump(old));
    expect(fresh.app.dayLimit, 7);
    expect(fresh.app.shopName, 'సత్య టైలర్స్');
    expect(fresh.app.lastBackup, CalendarDate(2026, 12, 25));
    final d = (await fresh.app.orders.details(orderId))!;
    expect(d.summary.balance, 500);
    expect(d.values['chest']!.eighths, 289);
    for (final name in checked.photos) {
      expect(
        fresh.app.photoStore.file(name).readAsBytesSync(),
        old.app.photoStore.file(name).readAsBytesSync(),
      );
    }
    expect(fresh.app.backup.hasBefore, isFalse, reason: 'it was empty');
    // The restored shop works on.
    await fresh.app.orders.setStatus(orderId, OrderStatus.ready);
    expect((await fresh.app.orders.open()).single.status, OrderStatus.ready);
  });

  test('what was there before can be brought back', () async {
    final file = await old.app.backup.create();
    final g = (await fresh.app.catalog.garments()).first;
    await fresh.app.orders.create(
      OrderInput(
        customerName: 'Lakshmi',
        garment: g,
        values: const {},
        deliveryDate: CalendarDate(2026, 12, 28),
      ),
      const [],
    );
    final before = await dump(fresh);
    await fresh.app.restoreBackup(
      await fresh.app.backup.check(file),
      isBackup: true,
    );
    expect((await fresh.app.orders.open()).single.customer.name, 'సత్యవతి');
    expect(fresh.app.backup.hasBefore, isTrue);
    await fresh.app.restoreBackup(
      await fresh.app.backup.check(fresh.app.backup.beforeRestore),
      isBackup: false,
    );
    expect(await dump(fresh), before);
  });

  test('a photo that is gone does not stop the backup', () async {
    final photo = (await old.app.orders.details(orderId))!.photos.first;
    old.app.photoStore.file(photo.fileName).deleteSync();
    final checked = await fresh.app.backup.check(await old.app.backup.create());
    expect((checked.photos.length, checked.missingPhotos), (1, 1));
  });

  group('refuses without changing anything:', () {
    late File good;
    late Map<String, Object?> before;
    setUp(() async {
      good = await fresh.app.backup.create();
      before = await dump(old);
    });
    tearDown(() async => expect(await dump(old), before));

    test('a file that is no backup', () async {
      final f = File('${root.path}/x.zip')..writeAsStringSync('hello');
      await expectLater(
        old.app.backup.check(f),
        backupProblem(BackupProblem.notOurs),
      );
      f.writeAsBytesSync(const []);
      await expectLater(
        old.app.backup.check(f),
        backupProblem(BackupProblem.notOurs),
      );
      await expectLater(
        old.app.backup.check(changed(good, {'manifest.json': null})),
        backupProblem(BackupProblem.notOurs),
      );
    });

    test('a file cut short', () async {
      final bytes = good.readAsBytesSync();
      final f = File('${root.path}/cut.zip')
        ..writeAsBytesSync(bytes.sublist(0, bytes.length * 2 ~/ 3));
      await expectLater(
        old.app.backup.check(f),
        throwsA(isA<BackupException>()),
      );
    });

    test('changed data or a changed photo', () async {
      await expectLater(
        old.app.backup.check(changed(good, {'data.json': utf8.encode('{}')})),
        backupProblem(BackupProblem.damaged),
      );
      final full = await old.app.backup.create();
      final photo = (manifestOf(full)['photos']! as Map).keys.first;
      for (final bytes in [
        null,
        [1, 2, 3],
      ]) {
        await expectLater(
          old.app.backup.check(changed(full, {'photos/$photo': bytes})),
          backupProblem(BackupProblem.damaged),
        );
      }
    });

    test('a backup of a newer app', () async {
      final manifest = manifestOf(good)..['schema'] = schemaVersion + 1;
      await expectLater(
        old.app.backup.check(
          changed(good, {'manifest.json': utf8.encode(jsonEncode(manifest))}),
        ),
        backupProblem(BackupProblem.newer),
      );
    });
  });

  test('a backup made by version 2.0 comes back', () async {
    final good = await old.app.backup.create();
    final data = jsonDecode(
      utf8.decode(
        ZipDecoder()
            .decodeBytes(good.readAsBytesSync())
            .findFile('data.json')!
            .readBytes()!,
      ),
    ) as Map<String, Object?>;
    // Version 2.0 had no style of an order.
    for (final row in data['orders']! as List) {
      (row as Map).remove('style_name');
    }
    final bytes = utf8.encode(jsonEncode(data));
    final manifest = manifestOf(good)
      ..['schema'] = 2
      ..['data'] = sha256.convert(bytes).toString();
    final checked = await fresh.app.backup.check(
      changed(good, {
        'data.json': bytes,
        'manifest.json': utf8.encode(jsonEncode(manifest)),
      }),
    );
    await fresh.app.backup.restore(checked);
    expect(await dump(fresh), await dump(old));
  });

  test('a restore that fails half way leaves everything as it was', () async {
    final file = await old.app.backup.create();
    // The last rows cannot be written.
    await fresh.db.db.execute(
      "CREATE TRIGGER fail BEFORE INSERT ON payments "
      "BEGIN SELECT RAISE(ABORT, 'disk'); END",
    );
    final before = await dump(fresh);
    final checked = await fresh.app.backup.check(file);
    await expectLater(
      fresh.app.restoreBackup(checked, isBackup: true),
      throwsA(anything),
    );
    expect(await dump(fresh), before);
    expect(fresh.app.photoStore.directory.listSync(), isEmpty);
    expect(await fresh.app.catalog.garments(), hasLength(2));
  });

  test('the weekly reminder comes after seven days, then weekly', () async {
    final app = fresh.app;
    await app.planReminders();
    expect(app.backupIsDue, isFalse);
    expect(await app.orders.open(), isEmpty);
    expect(fresh.reminders.notes.keys, contains('2027-01-01'));
    expect(fresh.reminders.notes.keys, isNot(contains('2027-01-02')));
    await app.settings.write(SettingKeys.lastBackup, '2026-12-18');
    await app.load();
    expect(app.backupIsDue, isTrue);
    await app.markBackupDone();
    expect(app.backupIsDue, isFalse);
    expect(await app.orders.open(), isEmpty);
    expect(app.lang, Lang.te);
  });
}
