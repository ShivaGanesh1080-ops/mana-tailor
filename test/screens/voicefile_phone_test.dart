import 'package:mana_tailor/l10n/lang.dart';

import '../support/pump.dart';
import '../support/voice_walk.dart';

void main() {
  for (final lang in Lang.values) {
    voiceWalk(devices[0], lang);
  }
}
