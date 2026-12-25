import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/data/repositories/repositories.dart';
import 'package:mana_tailor/flow/order_draft.dart';
import 'package:mana_tailor/flow/order_flow_controller.dart';
import 'package:mana_tailor/l10n/texts.dart';
import 'package:mana_tailor/services/voice.dart';

import '../support/fakes.dart';

const allBlouse =
    'పొడవు 15 చాతీ ముప్పై ఆరున్నర నడుము ఇరవై ఎనిమిది భుజం 14 '
    'చేయి పొడవు 10 చేయి చుట్టు 12 చంక 16 ముందు మెడ 7 వెనుక మెడ 8';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Harness h;
  late OrderFlowController flow;
  var savedCalls = 0;

  Future<void> settle() async {
    for (var i = 0; i < 60; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
  }

  Future<OrderFlowController> open({OrderDraft? resume}) async {
    final f = OrderFlowController(
      orders: h.app.orders,
      customers: h.app.customers,
      dictionary: h.app.dictionary,
      settings: h.app.settings,
      garments: await h.app.catalog.garments(),
      words: await h.app.dictionary.words(),
      input: h.input,
      output: h.output,
      listenReadiness: h.app.listen!,
      now: h.app.now,
      onSaved: () => savedCalls++,
      pauseBeforeListening: Duration.zero,
      resume: resume,
    );
    f.start();
    await settle();
    return f;
  }

  Future<void> say(Object o) async {
    expect(h.input.isListening, isTrue, reason: 'mic should be open for "$o"');
    h.input.say(o);
    await settle();
  }

  Future<void> toReview([String measures = allBlouse]) async {
    await say('లక్ష్మి');
    await say('బ్లౌజ్');
    await say(measures);
  }

  MeasureField field(String code) => flow.draft.garment!.field(code)!;
  Future<OrderDetails> only() async {
    final all = await h.app.orders.recent();
    return (await h.app.orders.details(all.single.id))!;
  }

  setUp(() async {
    savedCalls = 0;
    h = await Harness.create();
    flow = await open();
  });
  tearDown(() async {
    flow.dispose();
    await h.db.close();
  });

  test('a whole order by voice, with nothing touched', () async {
    await toReview();
    expect(flow.step, OrderStep.review);
    final read = h.output.spoken.last;
    for (final part in [
      'లక్ష్మి',
      'బ్లౌజ్',
      'చాతీ, ముప్పై ఆరున్నర',
      'నడుము, ఇరవై ఎనిమిది',
      'వెనుక మెడ, ఎనిమిది',
      'సరేనా?',
    ]) {
      expect(read, contains(part));
    }
    await say('సరే');
    expect(flow.step, OrderStep.delivery);
    expect(h.output.spoken.last, 'డెలివరీ ఎప్పుడు ఇవ్వాలి?');
    await say('3 రోజులు');
    expect(h.output.spoken.last, contains('సోమవారం, 28 డిసెంబర్ 2026'));
    expect(await h.app.orders.recent(), isEmpty, reason: 'not yet confirmed');
    await say('సరే');
    expect(flow.step, OrderStep.saved);
    expect(savedCalls, 1);
    expect(h.output.spoken.last, startsWith('సేవ్ అయింది'));
    expect(h.output.spoken.last, contains('28 డిసెంబర్ 2026'));

    final d = await only();
    expect(d.values['chest']!.eighths, 292);
    expect(d.values['chest']!.source, ValueSource.voice);
    expect(d.values.length, 9);
    expect(d.transcripts.map((t) => t.text), [
      'లక్ష్మి',
      'బ్లౌజ్',
      allBlouse,
      'సరే',
      '3 రోజులు',
      'సరే',
    ]);
    expect(await h.app.settings.read(SettingKeys.orderDraft), isNull);
  });

  test('two possible dates: choosing one saves at once', () async {
    await toReview();
    await say('సరే');
    await say('సోమవారం');
    expect(flow.dateOptions.map((d) => d.toIso()), [
      '2026-12-28',
      '2027-01-04',
    ]);
    await say('రెండోది');
    expect((await only()).summary.deliveryDate.toIso(), '2027-01-04');
  });

  test('rejecting the date asks again', () async {
    await toReview();
    await say('సరే');
    await say('రేపు');
    await say('కాదు');
    expect(flow.dateOptions, isEmpty);
    await say('ఎల్లుండి');
    await say('సరే');
    expect((await only()).summary.deliveryDate.toIso(), '2026-12-27');
  });

  test('correction by voice: name the field, then the value', () async {
    await toReview();
    await say('కాదు');
    expect(flow.step, OrderStep.correct);
    expect(flow.prompt, T.askWhatToChange);
    await say('నడుము');
    expect(flow.prompt.te, 'నడుము ఎంత?');
    await say('ముప్పై');
    expect(flow.step, OrderStep.review);
    expect(h.output.spoken.last, contains('నడుము, ముప్పై.'));
    expect(
      h.output.spoken.last,
      contains('చాతీ, ముప్పై ఆరున్నర'),
      reason: 'everything is read back again',
    );
    await say('సరే');
    expect(flow.step, OrderStep.delivery);
  });

  test('correction in one sentence, and by touch', () async {
    await toReview();
    await say('కాదు నడుము 30');
    expect(flow.draft.values['waist']!.eighths, 240);
    flow.setByTouch(field('chest'), 300);
    await settle();
    expect(flow.step, OrderStep.review);
    expect(flow.draft.values['chest']!.source, ValueSource.touch);
    expect(h.output.spoken.last, contains('చాతీ, ముప్పై ఏడున్నర'));
  });

  test('correcting the name and the garment', () async {
    await toReview();
    await say('కాదు');
    await say('పేరు');
    expect(flow.step, OrderStep.name);
    await say('సరిత');
    expect(flow.step, OrderStep.review);
    expect(flow.draft.name, 'సరిత');
    await say('కాదు');
    await say('పంజాబీ డ్రెస్');
    expect(flow.step, OrderStep.measure);
    expect(flow.draft.values, isEmpty, reason: 'nothing is carried over');
  });

  test('missing measurements are asked one by one', () async {
    await toReview('నడుము 28');
    expect(flow.prompt.te, 'పొడవు ఎంత?');
    await say('పదిహేను');
    expect(flow.draft.values['length']!.eighths, 120);
    expect(flow.prompt.te, 'చాతీ ఎంత?');
    await say('చాతీ 36 భుజం 14');
    expect(flow.prompt.te, 'చేయి పొడవు ఎంత?');
  });

  test('unclear words store nothing and are asked again', () async {
    await toReview('నడుము 28 30');
    expect(flow.draft.values, isEmpty);
    expect(flow.notice, T.notUnderstood);
    expect(flow.prompt.te, 'నడుము ఎంత?');
    await say('28.3');
    expect(flow.draft.values, isEmpty);
    await say('28');
    expect(flow.draft.values.keys, ['waist']);
  });

  test('out of range needs a touch; voice cannot confirm it', () async {
    await toReview('నడుము 90');
    expect(flow.rangeQuestion!.eighths, 720);
    expect(flow.draft.values, isEmpty);
    expect(h.input.isListening, isFalse, reason: 'mic stays closed');
    flow.rejectRange();
    await settle();
    expect(flow.prompt.te, 'నడుము ఎంత?');
  });

  test('confirming an unusual value is remembered', () async {
    await toReview(allBlouse.replaceFirst('ఇరవై ఎనిమిది', '19'));
    expect(flow.rangeQuestion!.field.code, 'waist');
    flow.confirmRange();
    await settle();
    expect(flow.step, OrderStep.review);
    await say('సరే');
    await say('రేపు');
    await say('సరే');
    expect((await only()).values['waist']!.rangeConfirmed, isTrue);
  });

  test('an unknown word is taught by touch and then understood', () async {
    await toReview('చతి 36');
    expect(flow.unknownWord!.word, 'చతి');
    expect(flow.draft.values, isEmpty);
    flow.teachUnknown(field('chest'));
    await settle();
    expect(flow.draft.values['chest']!.eighths, 288);
    await say('చతి 37');
    expect(flow.draft.values['chest']!.eighths, 296);
    expect(
      (await h.app.dictionary.words()).any((w) => w.spoken == 'చతి'),
      isTrue,
    );
  });

  test('silence: asks once more, then waits', () async {
    final before = h.input.listens;
    await say(ListenFailure.nothingHeard);
    expect(flow.notice, T.notHeard);
    await say(ListenFailure.nothingHeard);
    expect(flow.notice, T.useTouch);
    expect(flow.phase, VoicePhase.idle);
    expect(h.input.listens, before + 1);
  });

  test('stops asking after three unclear answers', () async {
    await say('లక్ష్మి');
    for (var i = 0; i < 3; i++) {
      await say('ఏమో');
    }
    expect(h.input.isListening, isFalse);
    expect(h.output.spoken.last, contains('చేత్తో'));
  });

  test('no internet: explains and touch finishes the order', () async {
    await say(ListenFailure.noInternet);
    expect(flow.notice, T.noInternet);
    final listens = h.input.listens;
    flow.submitName('సరిత');
    await settle();
    flow.chooseGarment(flow.garments.last);
    await settle();
    for (final f in flow.draft.garment!.fields.take(3)) {
      flow.setByTouch(f, f.minEighths);
    }
    await settle();
    flow.skipMissing();
    await settle();
    expect(h.output.spoken.last, contains('ఇవ్వని కొలతలు'));
    flow.approve();
    await settle();
    flow.pickDate(flow.today.addDays(2));
    await settle();
    flow.chooseDate(flow.dateOptions.single);
    await settle();
    expect(flow.step, OrderStep.saved);
    expect((await only()).values.length, 3);
    expect(h.input.listens, listens, reason: 'the problem is explained once');
    flow.micPressed();
    await settle();
    expect(h.input.isListening, isTrue, reason: 'the mic button tries again');
  });

  test('microphone refused: touch only, never asks to listen', () async {
    flow.dispose();
    h.input.readiness = ListenReadiness.needsPermission;
    h.input.afterRequest = ListenReadiness.permissionBlocked;
    await h.app.checkVoice();
    h.input.listens = 0;
    flow = await open();
    expect(flow.phase, VoicePhase.idle);
    await flow.micPressed();
    expect(flow.notice, T.micNotAllowed);
    expect(h.input.listens, 0);
  });

  test('same name: shows the old customer and can reuse or add', () async {
    await toReview();
    await say('సరే');
    await say('రేపు');
    await say('సరే');
    flow.dispose();
    flow = await open();
    await say('లక్ష్మి');
    expect(flow.step, OrderStep.customerMatch);
    expect(flow.matches.single.lastOrderDate!.toIso(), '2026-12-26');
    await say('అవును');
    expect(flow.draft.customer, isNotNull);
    await say('బ్లౌజ్');
    await say(allBlouse);
    await say('సరే');
    await say('రేపు');
    await say('సరే');
    expect((await h.app.customers.withName('లక్ష్మి')).length, 1);
    expect((await h.app.orders.recent()).length, 2);
  });

  test('extra details by voice', () async {
    await toReview();
    await say('సరే');
    await say('రేపు');
    await say('సరే');
    await say('అవును');
    expect(flow.step, OrderStep.mobile);
    await say('98480 22338');
    expect(h.output.spoken.last, contains('తొమ్మిది ఎనిమిది నాలుగు'));
    await say('సరే');
    expect(flow.step, OrderStep.design);
    await say('వద్దు');
    expect(flow.step, OrderStep.price);
    await say('పన్నెండు వందలు');
    await say('సరే');
    expect(flow.step, OrderStep.advance);
    await say('రెండు వేలు');
    expect(flow.notice, T.advanceTooBig);
    await say('అయిదు వందలు');
    await say('సరే');
    expect(flow.step, OrderStep.photos);
    flow.finish();
    final d = await only();
    expect(d.summary.customer.mobile, '9848022338');
    expect((d.priceRupees, d.paidRupees.single, d.balance), (1200, 500, 700));
    expect(d.designNote, isNull);
  });

  test('changing a saved order updates it and keeps date history', () async {
    await toReview();
    await say('సరే');
    await say('రేపు');
    await say('సరే');
    await say(ListenFailure.nothingHeard);
    flow.changeSaved();
    await settle();
    await say('తేదీ');
    expect(flow.step, OrderStep.delivery);
    await say('3 రోజులు');
    await say('సరే');
    expect(flow.step, OrderStep.saved);
    expect((await only()).summary.deliveryDate.toIso(), '2026-12-28');
    expect((await h.db.db.query('delivery_date_history')).length, 2);
    flow.changeSaved();
    await settle();
    await say('నడుము 31');
    expect(h.output.spoken.last, contains('డెలివరీ, సోమవారం'));
    await say('సరే');
    expect((await only()).values['waist']!.eighths, 248);
  });

  test('a half-taken order survives the app being closed', () async {
    await toReview('నడుము 28');
    flow.dispose();
    final draft = (await h.app.unfinishedOrder())!;
    flow = await open(resume: draft);
    expect(flow.step, OrderStep.measure);
    expect(flow.draft.name, 'లక్ష్మి');
    expect(flow.draft.values['waist']!.eighths, 224);
    expect(flow.draft.transcripts.length, 3);
  });

  test('a broken draft is ignored', () async {
    await h.app.settings.write(SettingKeys.orderDraft, '{"name": 5');
    expect(await h.app.unfinishedOrder(), isNull);
  });

  test('a failed save says so and can be tried again', () async {
    final errors = <Object>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d.exception);
    addTearDown(() => FlutterError.onError = old);
    await toReview();
    await say('సరే');
    await say('రేపు');
    await h.db.db.execute(
      "CREATE TRIGGER broken BEFORE INSERT ON orders BEGIN SELECT RAISE(ABORT, 'disk'); END",
    );
    await say('సరే');
    expect(flow.saveFailed, isTrue);
    expect(savedCalls, 0);
    expect(errors, hasLength(1));
    expect(await h.app.unfinishedOrder(), isNotNull);
    await h.db.db.execute('DROP TRIGGER broken');
    flow.retrySave();
    await settle();
    expect(flow.step, OrderStep.saved);
    await only();
  });

  test('double tap on the date saves one order', () async {
    await toReview();
    await say('సరే');
    await say('రేపు');
    final d = flow.dateOptions.single;
    flow
      ..chooseDate(d)
      ..chooseDate(d);
    await settle();
    await only();
  });

  test('a touch while the app is talking silences it', () async {
    await toReview();
    flow.quiet();
    await settle();
    expect(flow.phase, VoicePhase.idle);
    expect(h.input.isListening, isFalse);
  });

  test('recogniser hints use only words of this garment', () async {
    await say('లక్ష్మి');
    expect(h.input.lastHints, contains('జాకెట్'));
    await say('బ్లౌజ్');
    expect(h.input.lastHints, contains('నడుము'));
    expect(h.input.lastHints, isNot(contains('ప్యాంటు పొడవు')));
  });

  test('photos are copied, and one lost by Android is recovered', () async {
    final dir = Directory.systemTemp.createTempSync('photos');
    addTearDown(() => dir.deleteSync(recursive: true));
    flow.dispose();
    await h.db.close();
    h = await Harness.create(photoFolder: Directory('${dir.path}/kept'));
    flow = await open();
    await toReview();
    await say('సరే');
    await say('రేపు');
    await say('సరే');
    final id = flow.orderId!;
    final source = File('${dir.path}/camera.jpg')..writeAsBytesSync([1, 2, 3]);

    expect(
      await h.app.addPhoto(id, PhotoKind.cloth, camera: true),
      isNull,
      reason: 'the person pressed back',
    );
    h.photos.next = source.path;
    final name = await h.app.addPhoto(id, PhotoKind.cloth, camera: true);
    expect(File('${dir.path}/kept/$name').readAsBytesSync(), [1, 2, 3]);
    expect(await h.app.settings.read(SettingKeys.pendingPhoto), isNull);

    // Android closed the app while the camera was open.
    await h.app.settings.write(SettingKeys.pendingPhoto, '$id|slip');
    h.photos.lost = source.path;
    await h.app.load();
    expect((await only()).photos.map((p) => p.kind), [
      PhotoKind.cloth,
      PhotoKind.slip,
    ]);
    await h.app.load();
    expect((await only()).photos.length, 2, reason: 'only recovered once');
  });
}
