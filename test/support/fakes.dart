import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:mana_tailor/app/app_state.dart';
import 'package:mana_tailor/data/db/app_database.dart';
import 'package:mana_tailor/data/repositories/sqlite_repositories.dart';
import 'package:mana_tailor/data/repositories/repositories.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/services/photo_store.dart';
import 'package:mana_tailor/services/voice.dart';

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

class Harness {
  Harness._(this.db, this.app, this.input, this.output, this.photos);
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
  }) async {
    final db = await openTestDatabase();
    final input = FakeInput()..readiness = listen;
    final output = FakeOutput()..readiness = speak;
    final photos = FakePhotos();
    final app = AppState(
      catalog: SqliteCatalogRepository(db),
      dictionary: SqliteDictionaryRepository(db),
      customers: SqliteCustomerRepository(db),
      orders: SqliteOrderRepository(db),
      settings: SqliteSettingsRepository(db),
      speechInput: input,
      speechOutput: output,
      photoSource: photos,
      photoStore: PhotoStore(photoFolder ?? Directory('unused')),
      now: () => today,
    );
    if (introSeen) await app.markVoiceIntroSeen();
    await app.settings.write(SettingKeys.language, lang.name);
    await app.load();
    await app.checkVoice();
    return Harness._(db, app, input, output, photos);
  }
}
