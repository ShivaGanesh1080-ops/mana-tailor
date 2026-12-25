import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/calendar_date.dart';
import '../../l10n/msg.dart';
import '../../l10n/texts.dart';
import '../../services/backup.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/measure_label.dart';
import '../widgets/page_frame.dart';
import '../widgets/words.dart';

/// One file with everything: make it and send it, or bring it back.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  /// What is running now; no button works meanwhile.
  Msg? _busy;
  Msg? _problem;
  Msg? _done;

  /// The finished file, until the person says it is kept safe.
  File? _file;
  CheckedBackup? _checked;
  var _fromBefore = false;

  Future<void> _run(Msg busy, Msg failed, Future<void> Function() work) async {
    setState(() {
      _busy = busy;
      _problem = _done = null;
    });
    Msg? problem;
    try {
      await work();
    } on BackupException catch (e) {
      problem = switch (e.problem) {
        BackupProblem.notOurs => T.fileNotOurs,
        BackupProblem.damaged => T.fileDamaged,
        BackupProblem.newer => T.fileNewer,
      };
    } on Object catch (e, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack));
      problem = failed;
    }
    if (mounted) {
      setState(() {
        _busy = null;
        _problem = problem;
      });
    }
  }

  Future<void> _make() => _run(T.makingBackup, T.backupFailed, () async {
    final app = AppScope.read(context);
    final file = await app.backup.create();
    if (!await app.files.share(file.path)) {
      throw StateError('nothing to share with');
    }
    _file = file;
  });

  Future<void> _sendAgain() => _run(T.makingBackup, T.backupFailed, () async {
    if (!await AppScope.read(context).files.share(_file!.path)) {
      throw StateError('nothing to share with');
    }
  });

  Future<void> _kept() async {
    await AppScope.read(context).markBackupDone();
    unawaited(HapticFeedback.lightImpact());
    if (mounted) {
      setState(() {
        _file = null;
        _done = T.backupDone;
      });
    }
  }

  Future<void> _choose() => _run(T.readingBackup, T.restoreFailed, () async {
    final app = AppScope.read(context);
    final path = await app.files.pick();
    if (path == null) return;
    _checked = await app.backup.check(File(path));
    _fromBefore = false;
  });

  Future<void> _before() => _run(T.readingBackup, T.restoreFailed, () async {
    final backup = AppScope.read(context).backup;
    _checked = await backup.check(backup.beforeRestore);
    _fromBefore = true;
  });

  Future<void> _restore() => _run(T.restoring, T.restoreFailed, () async {
    final app = AppScope.read(context);
    final data = _checked!;
    _checked = null;
    await app.restoreBackup(data, isBackup: !_fromBefore);
    unawaited(HapticFeedback.lightImpact());
    _done = T.restored;
  });

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final busy = _busy;
    final checked = _checked;
    return PopScope(
      canPop: busy == null,
      child: PageFrame(
        body: [
          Heading(
            context.t(
              busy == null && checked != null ? T.restoreQuestion : T.backup,
            ),
          ),
          if (_problem case final p?) NoticeCard(context.t(p)),
          if (_done case final d? when busy == null)
            NoticeCard(context.t(d), kind: NoticeKind.info),
          if (busy != null) ...[
            Words(context.t(busy), style: AppText.label),
            const Center(
              child: SizedBox.square(
                dimension: 64,
                child: CircularProgressIndicator(color: AppColors.maroon),
              ),
            ),
          ] else if (checked != null)
            ..._question(checked)
          else if (_file != null) ...[
            Words(context.t(T.backupSaved), style: AppText.label),
            Words(context.t(T.backupPrivate), style: AppText.body),
          ] else ...[
            Words(context.t(T.backupHelp), style: AppText.body),
            Words(context.t(T.backupPrivate), style: AppText.body),
            InfoLabel(
              icon: Icons.event_available_rounded,
              label: context.t(T.lastBackupLabel),
              value:
                  app.lastBackup?.full(context.lang) ?? context.t(T.noBackup),
            ),
            TailorButton(
              icon: Icons.settings_backup_restore_rounded,
              label: context.t(T.restore),
              look: ButtonLook.plain,
              onPressed: _choose,
            ),
            if (app.backup.hasBefore)
              TailorButton(
                icon: Icons.undo_rounded,
                label: context.t(T.beforeRestore),
                look: ButtonLook.plain,
                onPressed: _before,
              ),
          ],
        ],
        bottom: [
          if (busy != null)
            const SizedBox.shrink()
          else if (checked != null) ...[
            TailorButton(
              icon: Icons.settings_backup_restore_rounded,
              label: context.t(T.restoreYes),
              look: ButtonLook.primary,
              onPressed: _restore,
            ),
            TailorButton(
              icon: Icons.close_rounded,
              label: context.t(T.restoreNo),
              onPressed: () => setState(() => _checked = null),
            ),
          ] else if (_file != null) ...[
            TailorButton(
              icon: Icons.check_rounded,
              label: context.t(T.backupYes),
              look: ButtonLook.primary,
              onPressed: _kept,
            ),
            TailorButton(
              icon: Icons.share_rounded,
              label: context.t(T.backupAgain),
              onPressed: _sendAgain,
            ),
          ] else
            TailorButton(
              icon: Icons.save_rounded,
              label: context.t(T.makeBackup),
              look: ButtonLook.primary,
              onPressed: _make,
            ),
        ],
      ),
    );
  }

  List<Widget> _question(CheckedBackup b) => [
    InfoLabel(
      icon: Icons.event_available_rounded,
      label: context.t(_fromBefore ? T.beforeRestore : T.backup),
      value: CalendarDate.fromDateTime(b.createdAt).full(context.lang),
    ),
    InfoLabel(
      icon: Icons.storefront_rounded,
      label: context.t(T.shopNameLabel),
      value: b.shopName,
    ),
    InfoLabel(
      icon: Icons.checkroom_rounded,
      label: context.t(T.orders),
      value: '${b.orders}',
    ),
    InfoLabel(
      icon: Icons.people_alt_rounded,
      label: context.t(T.customers),
      value: '${b.customers}',
    ),
    InfoLabel(
      icon: Icons.photo_library_rounded,
      label: context.t(T.photosLabel),
      value: '${b.photos.length}',
    ),
    NoticeCard(context.t(T.restoreWarning)),
  ];
}
