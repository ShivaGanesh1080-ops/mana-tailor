import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/app/app.dart';
import 'package:mana_tailor/app/app_state.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/l10n/msg.dart';
import 'package:mana_tailor/ui/widgets/buttons.dart';

import 'package:material_ui/material_ui.dart' show ListView, Scaffold;

import 'fakes.dart';

/// Real fonts, so text takes its real space.
Future<void> loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(
        Future.value(File(f).readAsBytesSync().buffer.asByteData()),
      );
    }
    await loader.load();
  }

  await load('AnekTelugu', [
    'assets/fonts/AnekTelugu-500.ttf',
    'assets/fonts/AnekTelugu-700.ttf',
  ]);
  await load('TiroTelugu', ['assets/fonts/TiroTelugu-Regular.ttf']);
  for (final n in ['Hindi', 'Tamil']) {
    await load('Anek$n', [
      'assets/fonts/Anek$n-500.ttf',
      'assets/fonts/Anek$n-700.ttf',
    ]);
    await load('Tiro$n', ['assets/fonts/Tiro$n-Regular.ttf']);
  }
  final flutter = Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter';
  final icons = File(
    '$flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) await load('MaterialIcons', [icons.path]);
}

class Device {
  const Device(
    this.name,
    this.size, {
    this.textScale = 1,
    this.reduceMotion = false,
  });
  final String name;
  final Size size;
  final double textScale;
  final bool reduceMotion;
}

const phone = Device('phone', Size(360, 760));
const devices = [
  phone,
  Device('small', Size(320, 568)),
  Device(
    'phone_largest_font',
    Size(360, 760),
    textScale: 2,
    reduceMotion: true,
  ),
  Device('small_largest_font', Size(320, 568), textScale: 2),
];

extension AppTester on WidgetTester {
  Future<void> openApp(Harness h, {Device device = phone}) async {
    view.devicePixelRatio = 2;
    view.physicalSize = device.size * 2;
    platformDispatcher.textScaleFactorTestValue = device.textScale;
    platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: device.reduceMotion);
    addTearDown(() {
      view.reset();
      platformDispatcher
        ..clearTextScaleFactorTestValue()
        ..clearAccessibilityFeaturesTestValue();
    });
    await pumpWidget(TailorApp(state: h.app));
    await wait();
  }

  /// Lets database work, page changes and short animations finish. The live
  /// voice thread never stops, so pumpAndSettle cannot be used.
  Future<void> wait([int steps = 14]) async {
    for (var i = 0; i < steps; i++) {
      await pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> hear(Harness h, Object text) async {
    expect(
      h.input.isListening,
      isTrue,
      reason: 'mic should be open for "$text"',
    );
    h.input.say(text);
    await wait();
  }

  Finder button(Msg label) => find.byWidgetPredicate(
    (w) => w is TailorButton && w.label == label.of(_lang),
  );
  Lang get _lang => AppScope.read(element(find.byType(Scaffold).first)).lang;

  /// Scrolls to and presses something exactly as a finger would.
  Future<void> touch(Finder f) async {
    await ensureVisible(f);
    await pump();
    await tap(f);
    await wait();
  }

  /// The phone's own Back.
  Future<void> goBack() async {
    await binding.handlePopRoute();
    await wait();
  }

  /// The home list only builds what is near the screen.
  Future<void> homeTop() async {
    for (var i = 0; i < 3; i++) {
      await drag(find.byType(ListView), const Offset(0, 9000));
      await pump(const Duration(milliseconds: 100));
    }
    await wait();
  }

  /// Scrolls down the home list until [f] is built, then presses it.
  Future<void> touchOnHome(Finder f) async {
    await homeTop();
    for (var i = 0; i < 70 && f.evaluate().isEmpty; i++) {
      await drag(find.byType(ListView), const Offset(0, -200));
      await pump(const Duration(milliseconds: 100));
    }
    await touch(f.first);
  }

  Future<void> shot(String name) async {
    final folder = Platform.environment['SHOTS'];
    if (folder == null) return;
    final boundary = renderObject<RenderBox>(find.byType(TailorApp));
    RenderObject node = boundary;
    while (!node.isRepaintBoundary) {
      node = node.parent!;
    }
    // ignore: invalid_use_of_protected_member
    final layer = node.layer! as OffsetLayer;
    await runAsync(() async {
      final image = await layer.toImage(Offset.zero & view.physicalSize);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$folder/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      image.dispose();
    });
  }
}
