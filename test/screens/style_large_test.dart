import 'package:mana_tailor/l10n/lang.dart';

import '../support/pump.dart';
import '../support/style_walk.dart';

void main() {
  styleWalk(devices[2], Lang.te);
  styleWalk(devices[2], Lang.hi);
  styleWalk(devices[2], Lang.ta);
  styleWalk(devices[2], Lang.en);
}
