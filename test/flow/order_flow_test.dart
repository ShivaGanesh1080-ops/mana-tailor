import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/data/repositories/repositories.dart';
import 'package:mana_tailor/flow/conversation.dart';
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

  Future<OrderFlowController> open({
    OrderDraft? resume,
    Duration waitForMore = Duration.zero,
  }) async {
    final f = OrderFlowController(
      orders: h.app.orders,
      customers: h.app.customers,
      dictionary: h.app.dictionary,
      settings: h.app.settings,
      catalog: h.app.catalog,
      styleUses: await h.app.orders.styleUses(),
      garments: await h.app.catalog.garments(),
      words: await h.app.dictionary.words(),
      input: h.input,
      output: h.output,
      listenReadiness: h.app.listen!,
      now: h.app.now,
      onSaved: () => savedCalls++,
      pauseBeforeListening: Duration.zero,
      waitForMore: waitForMore,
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
    if (flow.step == OrderStep.price) await say('వద్దు');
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

  group('an order said with pauses', () {
    const wait = Duration(milliseconds: 400);
    Future<void> pause() async {
      await Future<void>.delayed(wait * 1.5);
      await settle();
    }

    setUp(() async {
      flow.dispose();
      flow = await open(waitForMore: wait);
    });

    test('is listened to in silence, then read back', () async {
      final before = h.output.spoken.length;
      await say('లక్ష్మి గారి బ్లౌజ్');
      await say('పొడవు 15 చాతీ ముప్పై');
      expect(flow.partial.value, 'లక్ష్మి గారి బ్లౌజ్ పొడవు 15 చాతీ ముప్పై');
      await say('ఆరు నడుము 28');
      await say('భుజం 14 చేయి పొడవు 10');
      expect(h.output.spoken.length, before, reason: 'not a word meanwhile');
      expect(flow.phase, VoicePhase.listening);
      await pause();
      expect(h.output.spoken.length, before + 1);
      expect(flow.draft.name, 'లక్ష్మి');
      expect(flow.draft.values['chest']!.eighths, 36 * 8);
      expect(flow.draft.values['waist']!.eighths, 28 * 8);
      expect(flow.draft.values['sleeve_length']!.eighths, 80);
    });

    test('does not cut off someone who is still speaking', () async {
      await say('లక్ష్మి గారి బ్లౌజ్');
      h.input.hearSoFar('నడుము');
      expect(flow.partial.value, 'లక్ష్మి గారి బ్లౌజ్ నడుము');
      await pause();
      expect(flow.phase, VoicePhase.listening);
      await say('నడుము 28');
      await pause();
      expect(flow.draft.values['waist']!.eighths, 28 * 8);
    });

    test('"that is all" and "confirm" end it at once', () async {
      for (final end in ['అంతే', 'కన్ఫర్మ్ చెయ్యి']) {
        flow.dispose();
        flow = await open(waitForMore: const Duration(minutes: 1));
        await say('లక్ష్మి గారి బ్లౌజ్ నడుము 28');
        await say(end);
        expect(flow.draft.name, 'లక్ష్మి');
        expect(flow.step, OrderStep.price, reason: end);
        expect(flow.draft.values.keys, ['waist']);
      }
    });

    test('the button ends it, and a lost connection keeps the words', () async {
      flow.dispose();
      flow = await open(waitForMore: const Duration(minutes: 1));
      await say('లక్ష్మి');
      expect(flow.step, OrderStep.name);
      await flow.micPressed();
      await settle();
      expect(flow.step, OrderStep.garment);
      await say('బ్లౌజ్');
      expect(flow.step, OrderStep.measure, reason: 'a short answer: no wait');
      await say('నడుము 28');
      await say(ListenFailure.noInternet);
      expect(flow.draft.values['waist']!.eighths, 28 * 8);
    });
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
      'కన్ఫర్మ్ చేయాలా?',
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
      'వద్దు',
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
    await say('వద్దు');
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
    expect(flow.step, OrderStep.price);
    flow.skipExtra();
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
    await say('వద్దు');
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
    expect(
      (d.priceRupees, d.payments.single.rupees, d.balance),
      (1200, 500, 700),
    );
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

  group('everything in one go:', () {
    const all =
        'సతి వాళ్ళ బ్లౌజ్ కొలతలు పొడవు 15 చాతీ ముప్పై ఆరున్నర నడుము 28 1/8 '
        'రేపు ఇవ్వాలి ఫోన్ 98480 22338 ధర 500 అడ్వాన్స్ 200 కన్ఫర్మ్ చెయ్యి';

    test('one sentence, one yes, saved', () async {
      await say(all);
      expect(flow.step, OrderStep.review);
      final read = h.output.spoken.last;
      for (final part in [
        'సతి',
        'బ్లౌజ్',
        'పొడవు, పదిహేను',
        'చాతీ, ముప్పై ఆరున్నర',
        'నడుము, ఇరవై ఎనిమిది, అరపావు',
        'ఇవ్వని కొలతలు: భుజం',
        'డెలివరీ, శనివారం, 26 డిసెంబర్ 2026',
        'ఫోన్ నంబర్, తొమ్మిది ఎనిమిది',
        'ధర, 500 రూపాయలు',
        'అడ్వాన్స్, 200 రూపాయలు',
        'కన్ఫర్మ్ చేయాలా?',
      ]) {
        expect(read, contains(part));
      }
      expect(await h.app.orders.recent(), isEmpty);
      await say('అవును');
      expect(flow.step, OrderStep.saved);
      final done = h.output.spoken.last;
      expect(done, startsWith('సేవ్ అయింది'));
      expect(done, contains('26 డిసెంబర్'));
      expect(
        done,
        contains('ఫోన్ నంబర్, తొమ్మిది ఎనిమిది నాలుగు ఎనిమిది సున్నా'),
      );

      final d = await only();
      expect(d.summary.customer.name, 'సతి');
      expect(d.summary.customer.mobile, '9848022338');
      expect(d.values.map((k, v) => MapEntry(k, v.eighths)), {
        'length': 120,
        'chest': 292,
        'waist': 225,
      });
      expect((d.priceRupees, d.balance), (500, 300));
      expect(d.transcripts.first.text, all);
    });

    test('yes with a change reads it all again before saving', () async {
      await say(all);
      await say('అవును, నడుము 30');
      expect(flow.step, OrderStep.review);
      expect(h.output.spoken.last, contains('నడుము, ముప్పై.'));
      await say('ఫోన్ నంబర్ 90000 11111, ఎల్లుండి ఇవ్వాలి');
      expect(flow.step, OrderStep.review);
      expect(h.output.spoken.last, contains('27 డిసెంబర్'));
      await say('మార్పులు ఏమీ లేవు');
      final d = await only();
      expect(d.values['waist']!.eighths, 240);
      expect(d.summary.customer.mobile, '9000011111');
      expect(d.summary.deliveryDate.toIso(), '2026-12-27');
    });

    test('no, then the wrong thing is named', () async {
      await say(all);
      await say('కాదు');
      await say('ధర 600');
      expect(flow.step, OrderStep.review);
      await say('కాదు');
      await say('ఫోన్ నంబర్');
      expect(flow.step, OrderStep.mobile);
      await say('90000 22222');
      await say('సరే');
      expect(flow.step, OrderStep.review);
      await say('కాదు');
      await say('తేదీ');
      expect(flow.step, OrderStep.delivery);
      await say('3 రోజులు');
      await say('సరే');
      expect(flow.step, OrderStep.review, reason: 'read again before saving');
      await say('కన్ఫర్మ్ చెయ్యి');
      final d = await only();
      expect((d.priceRupees, d.summary.customer.mobile), (600, '9000022222'));
      expect(d.summary.deliveryDate.toIso(), '2026-12-28');
    });

    test('what was not said is asked', () async {
      await say('సతి నడుము 28 చాతీ 36 కన్ఫర్మ్');
      expect(flow.step, OrderStep.garment);
      await say('బ్లౌజ్');
      expect(flow.step, OrderStep.price);
      await say('450');
      expect(flow.step, OrderStep.review);
      expect(flow.draft.price, 450);
      expect(flow.draft.values.length, 2);
      await say('సరే');
      expect(flow.step, OrderStep.delivery);
      await say('రేపు');
      await say('సరే');
      expect(flow.step, OrderStep.saved);
      expect(h.output.spoken.last, contains('ఫోన్ నంబర్ లేదు'));
    });

    test('a weekday is chosen after the yes', () async {
      await say('సతి బ్లౌజ్ నడుము 28 ధర 500 సోమవారం కన్ఫర్మ్');
      expect(h.output.spoken.last, contains('లేదా సోమవారం, 4 జనవరి 2027'));
      await say('సరే');
      expect(flow.dateOptions.length, 2);
      await say('రెండోది');
      expect((await only()).summary.deliveryDate.toIso(), '2027-01-04');
    });

    test('unusual and unknown parts still need a finger', () async {
      await say('సతి బ్లౌజ్ నడుము 90 చతి 36 ధర 500 రేపు కన్ఫర్మ్');
      expect(flow.rangeQuestion?.field.code, 'waist');
      await flow.confirmRange();
      await settle();
      expect(flow.unknownWord?.word, 'చతి');
      flow.teachUnknown(field('chest')).ignore();
      await settle();
      expect(flow.step, OrderStep.review);
      expect(flow.draft.values['chest']!.eighths, 288);
      expect(flow.draft.values['waist']!.rangeConfirmed, isTrue);
    });

    test('an unclear phone is said to be unclear', () async {
      await say('సతి బ్లౌజ్ నడుము 28 ధర 500 ఫోన్ 98480 కన్ఫర్మ్');
      expect(h.output.spoken.last, startsWith('ఫోన్ నంబర్ సరిగ్గా'));
      expect(flow.mobile, isNull);
    });

    test('the same name and number is the same customer', () async {
      await say(all);
      await say('సరే');
      flow.dispose();
      flow = await open();
      await say(all);
      expect(flow.step, OrderStep.review, reason: 'no need to ask who it is');
      await say('సరే');
      final both = await h.app.orders.recent();
      expect(both.map((o) => o.customer.id).toSet(), hasLength(1));
    });

    test('a half-taken order keeps all of it', () async {
      await say(all);
      final saved = OrderDraft.fromJson(
        (await h.app.settings.read(SettingKeys.orderDraft))!,
        flow.garments,
      )!;
      expect(saved.mobile, '9848022338');
      expect(saved.deliveryDate!.toIso(), '2026-12-26');
      expect((saved.price, saved.advance), (500, 200));
    });

    test('a full day is mentioned', () async {
      for (var i = 0; i < 5; i++) {
        await h.app.orders.create(
          OrderInput(
            customerName: 'పేరు $i',
            garment: flow.garments.first,
            values: const {},
            deliveryDate: CalendarDate(2026, 12, 26),
          ),
          const [],
        );
      }
      await say(all);
      expect(h.output.spoken.last, contains('ఇప్పటికే 5 ఆర్డర్లు'));
    });
  });
}
