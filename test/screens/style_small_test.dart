import 'package:mana_tailor/l10n/lang.dart';

import '../support/pump.dart';
import '../support/style_walk.dart';

void main() {
  styleWalk(devices[1], Lang.te);
  styleWalk(devices[1], Lang.hi);
  styleWalk(devices[1], Lang.ta);
  styleWalk(devices[1], Lang.en);
}
