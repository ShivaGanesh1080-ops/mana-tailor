import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/l10n/msg.dart';
import 'package:mana_tailor/l10n/texts.dart';
import 'package:mana_tailor/ui/theme/app_theme.dart';
import 'package:mana_tailor/ui/widgets/buttons.dart';
import 'package:mana_tailor/ui/widgets/cloth_chip.dart';
import 'package:mana_tailor/ui/widgets/fabric.dart';
import 'package:mana_tailor/ui/widgets/measure_label.dart';
import 'package:mana_tailor/ui/widgets/page_frame.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'pump.dart';

/// What a person says in each language.
typedef Words = ({
  String name,
  String blouse,
  String unknown,
  String tooBig,
  String mostMeasures,
  String no,
  String yes,
  String monday,
  String dayAfter,
});

const words = <Lang, Words>{
  Lang.te: (
    name: 'లక్ష్మి',
    blouse: 'బ్లౌజ్',
    unknown: 'చతి 36',
    tooBig: 'నడుము 90',
    mostMeasures:
        'పొడవు 15 చాతీ ముప్పై ఆరున్నర నడుము ఇరవై ఎనిమిది భుజం 14 '
        'చేయి పొడవు 10 చేయి చుట్టు 12 చంక 16 ముందు మెడ 7',
    no: 'కాదు',
    yes: 'సరే',
    monday: 'సోమవారం',
    dayAfter: 'ఎల్లుండి',
  ),
  Lang.hi: (
    name: 'लक्ष्मी',
    blouse: 'ब्लाउज़',
    unknown: 'सिना 36',
    tooBig: 'कमर 90',
    mostMeasures:
        'लंबाई 15 सीना साढ़े छत्तीस कमर अट्ठाईस कंधा 14 '
        'बाजू की लंबाई 10 बाजू की गोलाई 12 मुड्ढा 16 आगे का गला 7',
    no: 'नहीं',
    yes: 'ठीक है',
    monday: 'सोमवार को',
    dayAfter: 'परसों',
  ),
  Lang.ta: (
    name: 'லட்சுமி',
    blouse: 'பிளவுஸ்',
    unknown: 'மார்ப 36',
    tooBig: 'இடுப்பு 90',
    mostMeasures:
        'நீளம் 15 மார்பு முப்பத்தி ஆறரை இடுப்பு இருபத்தி எட்டு தோள் 14 '
        'கை நீளம் 10 கை சுற்று 12 அக்குள் 16 முன் கழுத்து 7',
    no: 'இல்லை',
    yes: 'சரி',
    monday: 'திங்கட்கிழமை',
    dayAfter: 'நாளை மறுநாள்',
  ),
  Lang.en: (
    name: 'Lakshmi',
    blouse: 'blouse',
    unknown: 'chess 36',
    tooBig: 'waist 90',
    mostMeasures:
        'length 15 chest thirty six and a half waist twenty eight '
        'shoulder 14 sleeve length 10 sleeve round 12 armhole 16 front neck 7',
    no: 'no',
    yes: 'okay',
    monday: 'monday',
    dayAfter: 'day after tomorrow',
  ),
};

/// Every visible text is 20sp or more, every tappable thing 64dp or more, and
/// no text is wider than the screen. Overflows fail the test by themselves.
void checkEase(WidgetTester tester) {
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  for (final e in find.byType(RichText).evaluate()) {
    final w = e.widget as RichText;
    if (w.text.toPlainText().trim().isEmpty) continue;
    final size = w.text.style?.fontSize;
    final isIcon = w.text.style?.fontFamily == 'MaterialIcons';
    if (size != null && !isIcon) {
      expect(
        size,
        greaterThanOrEqualTo(Sizes.body),
        reason: 'text "${w.text.toPlainText()}"',
      );
    }
    final box = tester.getRect(find.byWidget(w));
    expect(box.left, greaterThanOrEqualTo(-0.5), reason: w.text.toPlainText());
    expect(
      box.right,
      lessThanOrEqualTo(width + 0.5),
      reason: w.text.toPlainText(),
    );
    if (isIcon || w.softWrap == false) continue;
    for (final word in w.text.toPlainText().split(RegExp(r'\s+'))) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: w.text.style),
        textDirection: TextDirection.ltr,
        textScaler: w.textScaler,
      )..layout();
      expect(
        painter.width,
        lessThanOrEqualTo(e.size!.width + 1),
        reason: 'broken word "$word" of "${w.text.toPlainText()}"',
      );
      painter.dispose();
    }
  }
  for (final type in [
    TailorButton,
    MicButton,
    HeaderButton,
    MeasureLabel,
    ClothChip,
  ]) {
    for (final e in find.byType(type).evaluate()) {
      final s = e.size!;
      expect(
        s.height,
        greaterThanOrEqualTo(Sizes.touch),
        reason: '${e.widget}',
      );
      expect(s.width, greaterThanOrEqualTo(Sizes.touch), reason: '${e.widget}');
    }
  }
  for (final e in find.byType(FabricCard).evaluate()) {
    if ((e.widget as FabricCard).onTap != null) {
      expect(e.size!.height, greaterThanOrEqualTo(Sizes.touch));
    }
  }
}

/// Walks through every screen on one device.
void screenWalk(Device device, [Lang lang = Lang.te]) {
  final w = words[lang]!;
  setUpAll(loadFonts);

  {
    testWidgets('all screens fit: ${device.name} ${lang.name}', (tester) async {
      final h = await Harness.create(introSeen: false, lang: lang);
      addTearDown(h.db.close);
      final garments = await h.app.catalog.garments();
      await h.app.designs.save(name: 'Peacock', garment: garments.first);
      await h.app.designs.save(name: 'Other', garment: garments.last);
      Future<void> look(String name) async {
        checkEase(tester);
        await tester.shot('${device.name}_${lang.name}_$name');
      }

      await tester.openApp(h, device: device);
      await look('00_voice_check');
      await tester.touch(find.byIcon(Icons.arrow_back_rounded));
      await look('01_home_empty');
      await tester.homeTop();

      await tester.touch(find.byType(MicButton));
      await look('02_name');
      await tester.hear(h, w.name);
      await look('03_garment');
      await tester.hear(h, w.blouse);
      await look('04_measure_empty');
      await tester.hear(h, w.unknown);
      await look('05_unknown_word');
      await tester.touch(tester.button(T.noneOfThese));
      await tester.hear(h, w.tooBig);
      await look('06_range');
      await tester.touch(tester.button(T.change));
      await tester.touch(find.byType(MeasureLabel).at(1));
      await look('07_tape_empty');
      await tester.touch(find.text('+ 1'));
      await tester.touch(find.text('1/2'));
      await look('08_tape');
      await tester.touch(tester.button(T.useValue));
      await tester.touch(find.byType(MicButton));
      await tester.hear(h, w.mostMeasures);
      await look('09_measure_filled');
      await tester.hear(h, '8');
      await look('09b_first_price');
      await tester.touch(find.text(T.priceLater.of(lang)));
      await look('10_review');
      await tester.hear(h, w.no);
      await look('11_correct');
      await tester.touch(tester.button(T.readAgain));
      await tester.hear(h, w.yes);
      await look('12_delivery');
      await tester.touch(tester.button(T.calendar));
      await look('13_calendar');
      await tester.touch(find.byIcon(Icons.arrow_back_rounded));
      await tester.touch(find.byType(MicButton));
      await tester.hear(h, w.monday);
      await look('14_two_dates');
      await tester.hear(h, w.dayAfter);
      await look('15_one_date');
      await tester.hear(h, w.yes);
      await look('16_saved');
      await tester.touch(tester.button(T.addMore));
      await look('17_mobile');
      await tester.hear(h, '98480 22338');
      await look('18_mobile_heard');
      await tester.hear(h, w.yes);
      await look('19_design');
      await tester.touch(tester.button(T.fromDesigns));
      await look('19_pick_design');
      await tester.touch(find.text('Peacock'));
      await look('20_price');
      await tester.hear(h, '1200');
      await tester.hear(h, w.yes);
      await tester.touch(find.text('5'));
      await tester.touch(find.text('0').last);
      await tester.touch(find.text('0').last);
      await look('21_advance');
      await tester.touch(tester.button(T.save));
      await look('22_photos');
      await tester.touch(tester.button(T.finished));
      await look('23_home');
      await tester.touchOnHome(find.text(w.name));
      await look('24_order');
      await tester.touch(find.byIcon(Icons.arrow_back_rounded));

      // The same name again.
      await tester.homeTop();
      await tester.touch(find.byType(MicButton));
      await tester.hear(h, w.name);
      await look('25_same_name');
      await tester.touch(find.byIcon(Icons.arrow_back_rounded));
      await tester.touch(find.byIcon(Icons.arrow_back_rounded));
      await look('26_home_draft');
      await tester.homeTop();

      await tester.touch(find.byIcon(Icons.settings_rounded));
      await look('27_settings');
      await tester.touch(tester.button(T.teachMe));
      await look('27b_lessons');
      await tester.touch(tester.button(T.teachWords));
      await look('28_dictionary');
      await tester.touch(find.byType(FabricCard).first);
      await look('29_words');
      await tester.touch(tester.button(T.deleteWord).first);
      await look('30_dialog');
      await tester.touch(tester.button(T.keep));
      await tester.goBack();
      await tester.goBack();
      await tester.goBack();
      // Another language changes the screen, the mic and the voice at once.
      final other = lang == Lang.te ? Lang.hi : Lang.te;
      await tester.touch(tester.button(Msg.same(other.ownName)));
      expect(find.text(T.settings.of(other)), findsOneWidget);
      await look('31_settings_other');
    });
  }
}
