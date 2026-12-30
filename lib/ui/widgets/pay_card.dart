import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import '../../core/rupees.dart';
import '../../core/upi.dart';
import '../theme/app_theme.dart';

/// The shop's name, a QR code to pay, the amount and the UPI ID. The same
/// drawing is shown on the screen and sent as a picture.
class PayCardPainter extends CustomPainter {
  PayCardPainter({required this.upiId, required this.shop, this.rupees});
  final String upiId;
  final String shop;
  final int? rupees;

  /// Width divided by height.
  static const shape = 4 / 5;

  late final _qr = QrImage(
    QrCode(
      payload: QrPayload.fromString(
        Upi.link(upiId, shop: shop, rupees: rupees),
      ),
      errorCorrectLevel: QrErrorCorrectLevel.medium,
    ),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);

    void write(String text, double top, double height, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: style.copyWith(fontSize: height * .62, height: 1.4),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      // A long name is made smaller, never cut.
      final fit = [
        1.0,
        w * .9 / painter.width,
        height / painter.height,
      ].reduce((a, b) => a < b ? a : b);
      canvas
        ..save()
        ..translate(
          (w - painter.width * fit) / 2,
          top + (height - painter.height * fit) / 2,
        )
        ..scale(fit);
      painter.paint(canvas, Offset.zero);
      canvas.restore();
      painter.dispose();
    }

    final bold = AppText.label.copyWith(color: AppColors.maroon);
    write(shop, w * .03, w * .13, bold);

    // Whole pixels, so that no light lines run between the squares. White
    // stays around the code, which scanners need.
    final n = _qr.moduleCount;
    final cell = (w * .74 / n).floorToDouble().clamp(1.0, double.infinity);
    final left = ((w - cell * n) / 2).roundToDouble();
    final top = (w * .2).roundToDouble();
    final dark = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (_qr.isDark(y, x)) {
          canvas.drawRect(
            Rect.fromLTWH(left + x * cell, top + y * cell, cell, cell),
            dark,
          );
        }
      }
    }
    if (rupees case final r?) {
      write(Rupees.format(r), w * .97, w * .15, bold);
    }
    write(upiId, w * 1.12, w * .1, AppText.body.copyWith(color: Colors.black));
  }

  @override
  bool shouldRepaint(PayCardPainter old) =>
      old.upiId != upiId || old.shop != shop || old.rupees != rupees;
}
