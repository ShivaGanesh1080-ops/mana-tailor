import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/data/repositories/repositories.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/l10n/texts.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'pump.dart';
import 'screen_walk.dart';

/// Making a backup, a wrong file, and bringing everything back.
void backupWalk(Device device, [Lang lang = Lang.te]) {
  final w = words[lang]!;
  setUpAll(loadFonts);
  testWidgets('backup fits: ${device.name} ${lang.name}', (tester) async {
    final root = Directory.systemTemp.createTempSync('walk');
    addTearDown(() => root.deleteSync(recursive: true));
    final h = await Harness.create(
      lang: lang,
      photoFolder: Directory('${root.path}/photos')..createSync(),
    );
    addTearDown(h.db.close);
    final g = (await h.app.catalog.garments()).first;
    Future<void> add(String name) => h.app.orders.create(
      OrderInput(
        customerName: name,
        garment: g,
        values: const {},
        deliveryDate: CalendarDate(2026, 12, 27),
      ),
      const [],
    );
    await add(w.name);
    await h.app.settings.write(SettingKeys.lastBackup, '2026-12-01');
    await h.app.load();

    Future<void> look(String name) async {
      checkEase(tester);
      await tester.shot('${device.name}_${lang.name}_$name');
    }

    /// The file work runs in real time, outside the test's clock.
    Future<void> press(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await tester.pump();
      final wheel = find.byType(CircularProgressIndicator);
      for (var i = 0; i < 200; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
        if (wheel.evaluate().isEmpty) break;
      }
      expect(wheel, findsNothing);
      await tester.wait();
    }

    await tester.openApp(h, device: device);
    await look('p01_home_due');
    await tester.touchOnHome(find.text(T.backupReminder.of(lang)));
    await look('p02_backup');

    h.files.canShare = false;
    await press(tester.button(T.makeBackup));
    expect(find.text(T.backupFailed.of(lang)), findsOneWidget);
    expect(tester.takeException(), isNotNull, reason: 'reported');
    h.files.canShare = true;
    await press(tester.button(T.makeBackup));
    expect(h.files.shared, hasLength(1));
    await look('p03_saved');
    final file = File(h.files.shared.single).copySync('${root.path}/keep.zip');
    expect(h.app.backupIsDue, isTrue, reason: 'only after the person says so');
    await tester.touch(tester.button(T.backupYes));
    expect(h.app.backupIsDue, isFalse);

    // A wrong file changes nothing.
    h.files.next = (File('${root.path}/x')..writeAsStringSync('x')).path;
    await press(tester.button(T.restore));
    expect(find.text(T.fileNotOurs.of(lang)), findsOneWidget);
    await look('p04_wrong');
    h.files.next = Exception('no');
    await press(tester.button(T.restore));
    expect(find.text(T.restoreFailed.of(lang)), findsOneWidget);
    expect(tester.takeException(), isNotNull, reason: 'reported');

    await add('Later');
    h.files.next = file.path;
    await press(tester.button(T.restore));
    await look('p05_question');
    expect(await h.app.orders.open(), hasLength(2));
    await press(tester.button(T.restoreYes));
    expect(find.text(T.restored.of(lang)), findsOneWidget);
    await look('p06_restored');
    expect((await h.app.orders.open()).single.customer.name, w.name);
    await press(tester.button(T.beforeRestore));
    await tester.touch(tester.button(T.restoreNo));
    expect(await h.app.orders.open(), hasLength(1));
    await tester.goBack();
  });
}
