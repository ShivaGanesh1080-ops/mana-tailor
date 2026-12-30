import 'package:mana_tailor/l10n/lang.dart';

import '../support/assistant_walk.dart';
import '../support/pump.dart';

void main() {
  for (final lang in Lang.values) {
    assistantWalk(devices[3], lang);
  }
}
