import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'app/app.dart';
import 'app/app_state.dart';
import 'data/db/app_database.dart';
import 'data/repositories/sqlite_repositories.dart';
import 'l10n/texts.dart';
import 'services/backup.dart';
import 'services/files.dart';
import 'services/offline_voice.dart';
import 'services/pay_picture.dart';
import 'services/phone.dart';
import 'services/photo_store.dart';
import 'services/recognizer.dart';
import 'services/voice.dart';
import 'services/voice_packs.dart';
import 'ui/theme/app_theme.dart';
import 'ui/widgets/buttons.dart';
import 'ui/widgets/fabric.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle.dark.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: AppColors.ivory,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  LicenseRegistry.addLicense(() async* {
    for (final (font, file) in const [
      ('Anek Telugu', 'anektelugu-OFL.txt'),
      ('Tiro Telugu', 'tirotelugu-OFL.txt'),
      ('Anek Devanagari', 'anekdevanagari-OFL.txt'),
      ('Anek Tamil', 'anektamil-OFL.txt'),
      ('Tiro Devanagari Hindi', 'tirodevanagarihindi-OFL.txt'),
      ('Tiro Tamil', 'tirotamil-OFL.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        font,
      ], await rootBundle.loadString('assets/licenses/$file'));
    }
  });
  runApp(const _Start());
}

Future<AppState> _open() async {
  await FabricArt.prepare();
  final db = await AppDatabase.open(
    factory: databaseFactory,
    path: p.join(await getDatabasesPath(), 'mana_tailor.db'),
  );
  final documents = await getApplicationDocumentsDirectory();
  final private = await getApplicationSupportDirectory();
  final photos = PhotoStore(Directory(p.join(documents.path, 'photos')));
  final voice = AndroidVoice();
  final packs = VoicePacks(Directory(p.join(private.path, 'voices')));
  await packs.load();
  final state = AppState(
    catalog: SqliteCatalogRepository(db),
    dictionary: SqliteDictionaryRepository(db),
    customers: SqliteCustomerRepository(db),
    orders: SqliteOrderRepository(db),
    settings: SqliteSettingsRepository(db),
    speechInput: ChosenVoice(
      phone: voice,
      offline: OfflineVoice(
        packs: packs,
        recorder: AndroidRecorder(),
        recognizer: SherpaRecognizer(),
      ),
      microphone: microphoneProblem,
    ),
    speechOutput: voice.output,
    photoSource: DevicePhotoSource(),
    photoStore: photos,
    designs: SqliteDesignRepository(db),
    phone: AndroidPhone(),
    payPictures: PngPayPictures(
      Directory(p.join((await getTemporaryDirectory()).path, 'pay')),
    ),
    reminders: AndroidReminders(),
    files: AndroidFiles(),
    backup: BackupService(
      db: db,
      photos: photos,
      workFolder: Directory(p.join(private.path, 'backup')),
    ),
  );
  db.onWrite = (table) {
    if (table == 'orders' || table == 'customers') state.ordersChanged();
  };
  await state.load();
  return state;
}

/// Opens the database, and says so clearly if that fails.
class _Start extends StatefulWidget {
  const _Start();

  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> {
  AppState? _state;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final state = await _open();
      if (mounted) setState(() => _state = state);
    } on Object catch (e, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack));
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state != null) return TailorApp(state: state);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: Scaffold(
        body: _failed
            ? SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Text(T.loadFailed.te, style: AppText.label),
                        const SizedBox(height: 24),
                        TailorButton(
                          icon: Icons.refresh_rounded,
                          label: T.tryAgain.te,
                          look: ButtonLook.primary,
                          onPressed: () {
                            setState(() => _failed = false);
                            _load();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}
