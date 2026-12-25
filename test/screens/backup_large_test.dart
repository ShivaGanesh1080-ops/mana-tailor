import 'package:mana_tailor/l10n/lang.dart';

import '../support/backup_walk.dart';
import '../support/pump.dart';

void main() {
  backupWalk(devices[2], Lang.te);
  backupWalk(devices[2], Lang.ta);
}
