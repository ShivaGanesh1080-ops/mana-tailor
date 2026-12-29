import 'package:mana_tailor/l10n/lang.dart';

import '../support/pump.dart';
import '../support/style_walk.dart';

void main() {
  styleWalk(devices[0], Lang.te);
  styleWalk(devices[0], Lang.hi);
  styleWalk(devices[0], Lang.ta);
  styleWalk(devices[0], Lang.en);
}
