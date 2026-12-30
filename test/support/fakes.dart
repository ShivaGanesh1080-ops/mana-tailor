import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:mana_tailor/app/app_state.dart';
import 'package:mana_tailor/data/db/app_database.dart';
import 'package:mana_tailor/data/repositories/sqlite_repositories.dart';
import 'package:mana_tailor/data/repositories/repositories.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/services/backup.dart';
import 'package:mana_tailor/services/files.dart';
import 'package:mana_tailor/services/pay_picture.dart';
import 'package:mana_tailor/services/phone.dart';
import 'package:mana_tailor/services/photo_store.dart';
import 'package:mana_tailor/services/offline_voice.dart';
import 'package:mana_tailor/services/recognizer.dart';
import 'package:mana_tailor/services/voice.dart';
import 'package:mana_tailor/services/voice_packs.dart';
import 'package:mana_tailor/ui/widgets/pay_card.dart';

import 'test_db.dart';

/// A recogniser that "hears" prepared sentences. With nothing prepared it
/// keeps listening until it is stopped, like a silent room.
class FakeInput implements SpeechInput {
  ListenReadiness readiness = ListenReadiness.ready;
  ListenReadiness? afterRequest;
  final Queue<Object> script = Queue();
  Completer<Heard>? _open;
  void Function(String)? _onPartial;
  List<String> lastHints = const [];
  Lang? lastLang;
  var listens = 0;

  bool get isListening => _open != null;

  /// Answers now if listening, otherwise at the next chance.
  void say(Object textOrFailure) {
    final open = _open;
    if (open == null) {
      script.add(textOrFailure);
    } else {
      _open = null;
      open.complete(_heard(textOrFailure));
    }
  }

  /// Words recognised while the person is still speaking.
  void hearSoFar(String text) => _onPartial?.call(text);

  Heard _heard(Object o) =>
      o is ListenFailure ? Heard.failed(o) : Heard(o as String);

  @override
  Future<Heard> listen(
    Lang lang, {
    required List<String> hints,
    required Duration silence,
    void Function(String text)? onPartial,
    void Function(double level)? onLevel,
  }) {
    listens++;
    lastHints = hints;
    lastLang = lang;
    _onPartial = onPartial;
    if (script.isNotEmpty) return Future.value(_heard(script.removeFirst()));
    return (_open = Completer()).future;
  }

  @override
  Future<void> cancel() async {
    final open = _open;
    _open = null;
    open?.complete(const Heard.failed(ListenFailure.cancelled));
  }

  @override
  Future<void> stop() async {
    final open = _open;
    _open = null;
    open?.complete(const Heard.failed(ListenFailure.nothingHeard));
  }

  @override
  Future<ListenReadiness> check(Lang lang) async => readiness;
  @override
  Future<ListenReadiness> requestPermission(Lang lang) async =>
      readiness = afterRequest ?? readiness;
  @override
  Future<void> openAppPermissions() async {}
  @override
  Future<void> openMicSettings() async {}
  @override
  Future<void> openVoiceApp() async {}
}

class FakeRecorder implements Recorder {
  StreamController<Float32List>? _sound;
  var starts = 0;
  bool get isOn => _sound != null;

  void send(Float32List samples) => _sound?.add(samples);
  void fail(ListenFailure why) => _sound?.addError(why);

  @override
  Stream<Float32List> start() {
    starts++;
    return (_sound = StreamController()).stream;
  }

  @override
  Future<void> stop() async {
    final sound = _sound;
    _sound = null;
    unawaited(sound?.close());
  }
}

/// Understands whatever [answer] says about the sound it is given.
class FakeRecognizer implements Recognizer {
  String Function(Float32List sound) answer = (_) => '';
  VoicePack? pack;
  var fails = false;
  final lengths = <int>[];

  @override
  Future<void> prepare(VoicePack pack) async {
    if (fails) throw StateError('no model');
    this.pack = pack;
  }

  @override
  Future<String> read(Float32List samples) async {
    if (pack == null) throw StateError('no model');
    lengths.add(samples.length);
    return answer(samples);
  }

  @override
  Future<void> close() async => pack = null;
}

class FakeOutput implements SpeechOutput {
  SpeakReadiness readiness = SpeakReadiness.ready;
  final spoken = <String>[];
  final languages = <Lang>{};

  @override
  Future<SpeakReadiness> check(Lang lang) async => readiness;
  @override
  Future<void> speak(Lang lang, String text) async {
    languages.add(lang);
    spoken.add(text);
  }

  @override
  Future<void> stop() async {}
  @override
  Future<void> openSpeechSettings() async {}
}

class FakePhotos implements PhotoSource {
  String? next;
  String? lost;
  @override
  Future<String?> pick({required bool camera}) async => next;
  @override
  Future<String?> recoverLost() async => lost;
}

class FakePhone implements PhoneLinks {
  var hasWhatsApp = true;
  var takesPictures = true;

  /// "whatsApp 9848022338 text"
  final opened = <String>[];
  @override
  Future<bool> call(String mobile) async {
    opened.add('call $mobile');
    return true;
  }

  @override
  Future<bool> whatsApp(String mobile, String text) async {
    if (hasWhatsApp) opened.add('whatsApp $mobile $text');
    return hasWhatsApp;
  }

  @override
  Future<bool> whatsAppPicture(String mobile, String text, String path) async {
    if (hasWhatsApp && takesPictures) {
      opened.add('picture $path $mobile $text');
    }
    return hasWhatsApp && takesPictures;
  }

  @override
  Future<bool> sms(String mobile, String text) async {
    opened.add('sms $mobile $text');
    return true;
  }
}

/// Remembers what each picture was for.
class FakePayPictures implements PayPictures {
  @override
  Future<String?> make(PayCardPainter card) async =>
      '${card.upiId}:${card.rupees}';
}

class FakeReminders implements Reminders {
  var isAllowed = true;
  bool? afterRequest;
  var tapped = false;
  bool? on;
  int? minute;
  Map<String, DayNote> notes = const {};
  @override
  Future<void> plan({
    required bool on,
    required int minuteOfDay,
    required Map<String, DayNote> notes,
  }) async {
    this.on = on;
    minute = minuteOfDay;
    this.notes = notes;
  }

  @override
  Future<bool> allowed() async => isAllowed;
  @override
  Future<bool> request() async => isAllowed = afterRequest ?? isAllowed;
  @override
  Future<bool> openedByTap() async {
    final t = tapped;
    tapped = false;
    return t;
  }
}

class FakeFiles implements FileExchange {
  var canShare = true;
  final shared = <String>[];
  Object? next;
  @override
  Future<bool> share(String path) async {
    if (canShare) shared.add(path);
    return canShare;
  }

  @override
  Future<String?> pick() async {
    final n = next;
    if (n is Exception) throw n;
    return n as String?;
  }
}

class Harness {
  Harness._(
    this.db,
    this.app,
    this.input,
    this.output,
    this.photos,
    this.phone,
    this.reminders,
    this.files,
    this.recorder,
    this.recognizer,
  );
  final FakeRecorder recorder;
  final FakeRecognizer recognizer;
  final FakeFiles files;
  final FakePhone phone;
  final FakeReminders reminders;
  final AppDatabase db;
  final AppState app;
  final FakeInput input;
  final FakeOutput output;
  final FakePhotos photos;

  /// Friday 25 December 2026, mid-morning.
  static DateTime today = DateTime(2026, 12, 25, 10);

  static Future<Harness> create({
    ListenReadiness listen = ListenReadiness.ready,
    SpeakReadiness speak = SpeakReadiness.ready,
    bool introSeen = true,
    Lang lang = Lang.te,
    Directory? photoFolder,
    Directory? voiceFolder,
  }) async {
    final db = await openTestDatabase();
    final input = FakeInput()..readiness = listen;
    final output = FakeOutput()..readiness = speak;
    final photos = FakePhotos();
    final phone = FakePhone();
    final reminders = FakeReminders();
    final files = FakeFiles();
    final recorder = FakeRecorder();
    final recognizer = FakeRecognizer();
    final packs = VoicePacks(voiceFolder ?? Directory('unused_voices'));
    await packs.load();
    final store = PhotoStore(photoFolder ?? Directory('unused'));
    final app = AppState(
      waitForMore: Duration.zero, // tests of single answers go on at once
      catalog: SqliteCatalogRepository(db),
      dictionary: SqliteDictionaryRepository(db),
      customers: SqliteCustomerRepository(db),
      orders: SqliteOrderRepository(db),
      settings: SqliteSettingsRepository(db),
      speechInput: ChosenVoice(
        phone: input,
        offline: OfflineVoice(
          packs: packs,
          recorder: recorder,
          recognizer: recognizer,
        ),
        microphone: () async => null,
      ),
      speechOutput: output,
      photoSource: photos,
      photoStore: store,
      designs: SqliteDesignRepository(db),
      phone: phone,
      payPictures: FakePayPictures(),
      reminders: reminders,
      files: files,
      backup: BackupService(
        db: db,
        photos: store,
        workFolder: Directory('${store.directory.path}_work'),
        now: () => today,
      ),
      now: () => today,
    );
    db.onWrite = (table) {
      if (table == 'orders' || table == 'customers') app.ordersChanged();
    };
    if (introSeen) await app.markVoiceIntroSeen();
    await app.settings.write(SettingKeys.language, lang.name);
    await app.load();
    await app.checkVoice();
    return Harness._(
      db,
      app,
      input,
      output,
      photos,
      phone,
      reminders,
      files,
      recorder,
      recognizer,
    );
  }
}
