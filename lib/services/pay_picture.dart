import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:path/path.dart' as p;

import '../ui/widgets/pay_card.dart';

/// Makes the picture with the QR code that goes with a WhatsApp message.
abstract interface class PayPictures {
  /// Path of the picture, or null when it could not be made.
  Future<String?> make(PayCardPainter card);
}

class PngPayPictures implements PayPictures {
  PngPayPictures(this.folder);

  /// Private; PhoneBridge.kt lets WhatsApp read one file of it at a time.
  final Directory folder;

  static const _width = 1080.0;

  @override
  Future<String?> make(PayCardPainter card) async {
    try {
      await folder.create(recursive: true);
      // WhatsApp may still be reading a recent one.
      final old = DateTime.now().subtract(const Duration(days: 1));
      await for (final f in folder.list()) {
        if (f is File && (await f.lastModified()).isBefore(old)) {
          await f.delete();
        }
      }
      const size = Size(_width, _width / PayCardPainter.shape);
      final recorder = ui.PictureRecorder();
      card.paint(Canvas(recorder), size);
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        size.width.round(),
        size.height.round(),
      );
      picture.dispose();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (png == null) return null;
      final file = File(
        p.join(folder.path, 'pay-${DateTime.now().microsecondsSinceEpoch}.png'),
      );
      await file.writeAsBytes(png.buffer.asUint8List(), flush: true);
      return file.path;
    } on FileSystemException {
      return null; // a full phone: the message goes without it
    }
  }
}
