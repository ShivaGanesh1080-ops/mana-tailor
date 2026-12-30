import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/upi.dart';
import 'package:mana_tailor/data/repositories/repositories.dart';
import 'package:mana_tailor/services/pay_picture.dart';
import 'package:mana_tailor/ui/widgets/pay_card.dart';

import '../support/fakes.dart';
import '../support/pump.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a UPI ID is tidied, and refused when it cannot be right', () {
    expect(Upi.clean(' 98480 22338@YBL '), '9848022338@ybl');
    expect(Upi.clean('ram.tailor-1@okhdfcbank'), 'ram.tailor-1@okhdfcbank');
    for (final bad in [
      '',
      '9848022338',
      'a@b@ybl',
      '@ybl',
      'ram@gmail.com',
      'ram@',
      'రామ్@ybl',
      'x&am=1@ybl',
    ]) {
      expect(Upi.clean(bad), isNull, reason: bad);
    }
  });

  test('the link names the ID, the shop and the exact amount', () {
    expect(
      Upi.link('ram@ybl', shop: 'Mana Tailor', rupees: 700),
      'upi://pay?pa=ram@ybl&pn=Mana%20Tailor&am=700.00&cu=INR',
    );
    expect(
      Upi.link('ram@ybl', shop: 'మన టైలర్'),
      'upi://pay?pa=ram@ybl&pn=Tailor&cu=INR',
    );
  });

  test('the ID stays after a restart and can be removed', () async {
    final h = await Harness.create();
    addTearDown(h.db.close);
    await h.app.setUpiId('ram@ybl');
    await h.app.load();
    expect(h.app.upiId, 'ram@ybl');
    await h.app.setUpiId(null);
    expect(await h.app.settings.read(SettingKeys.upiId), isNull);
  });

  test('the picture is a real file, and old ones are cleared', () async {
    await loadFonts();
    final folder = Directory.systemTemp.createTempSync('pay');
    addTearDown(() => folder.deleteSync(recursive: true));
    final old = File('${folder.path}/old.png')
      ..writeAsStringSync('x')
      ..setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));
    final path = await PngPayPictures(folder).make(
      PayCardPainter(
        upiId: 'ram.tailor@okhdfcbank',
        shop: 'మన టైలర్',
        rupees: 12500,
      ),
    );
    final bytes = File(path!).readAsBytesSync();
    expect(bytes.sublist(1, 4), 'PNG'.codeUnits);
    expect(old.existsSync(), isFalse);
    if (Platform.environment['SHOTS'] case final shots?) {
      File('$shots/pay_card.png').writeAsBytesSync(bytes);
    }
  });
}
