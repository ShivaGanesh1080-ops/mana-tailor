import 'package:flutter/widgets.dart';

import '../config/app_config.dart';
import '../core/voice/spoken.dart';
import '../data/models.dart';
import '../data/repositories/repositories.dart';
import '../flow/order_draft.dart';
import '../flow/order_flow_controller.dart';
import '../l10n/lang.dart';
import '../l10n/msg.dart';
import '../services/photo_store.dart';
import '../services/voice.dart';

/// Everything the screens need. Built once at start-up; tests build it with
/// their own voice and photo parts.
class AppState extends ChangeNotifier {
  AppState({
    required this.catalog,
    required this.dictionary,
    required this.customers,
    required this.orders,
    required this.settings,
    required this.speechInput,
    required this.speechOutput,
    required this.photoSource,
    required this.photoStore,
    this.now = DateTime.now,
  });

  final CatalogRepository catalog;
  final DictionaryRepository dictionary;
  final CustomerRepository customers;
  final OrderRepository orders;
  final SettingsRepository settings;
  final SpeechInput speechInput;
  final SpeechOutput speechOutput;
  final PhotoSource photoSource;
  final PhotoStore photoStore;
  final DateTime Function() now;

  /// Language of the screen and of the voice.
  Lang lang = Lang.te;
  FractionStyle fractionStyle = FractionStyle.words;
  int dayLimit = AppConfig.defaultDayLimit;
  Spoken get spoken => Spoken(lang, fractionStyle);
  bool voiceIntroSeen = false;
  ListenReadiness? listen;
  SpeakReadiness? speak;

  bool get voiceReady =>
      (listen?.canTry ?? false) && speak == SpeakReadiness.ready;

  Future<void> load() async {
    lang = Lang.fromCode(await settings.read(SettingKeys.language));
    fractionStyle = FractionStyle.fromCode(
      await settings.read(SettingKeys.fractionStyle),
    );
    dayLimit =
        int.tryParse(await settings.read(SettingKeys.dayLimit) ?? '') ??
        AppConfig.defaultDayLimit;
    voiceIntroSeen = await settings.read(SettingKeys.voiceIntroSeen) == '1';
    await _recoverPhoto();
  }

  /// Asks the phone whether listening and speaking work in the chosen
  /// language. Never
  /// throws: if the check itself fails, the voice counts as missing and touch
  /// carries on.
  Future<void> checkVoice() async {
    final asked = lang;
    ListenReadiness l;
    SpeakReadiness s;
    try {
      l = await speechInput.check(asked);
    } on Object {
      l = ListenReadiness.notInstalled;
    }
    try {
      s = await speechOutput.check(asked);
    } on Object {
      s = SpeakReadiness.notInstalled;
    }
    if (asked != lang) return; // a newer check is on its way
    // A mic that was blocked for good still reads as "not allowed yet".
    if (l == ListenReadiness.needsPermission &&
        listen == ListenReadiness.permissionBlocked) {
      l = ListenReadiness.permissionBlocked;
    }
    listen = l;
    speak = s;
    notifyListeners();
  }

  void setListen(ListenReadiness value) {
    if (listen == value) return;
    listen = value;
    notifyListeners();
  }

  Future<void> setLang(Lang value) async {
    if (value == lang) return;
    lang = value;
    notifyListeners();
    await settings.write(SettingKeys.language, value.name);
    await checkVoice();
  }

  Future<void> setFractionStyle(FractionStyle value) async {
    fractionStyle = value;
    notifyListeners();
    await settings.write(SettingKeys.fractionStyle, value.name);
  }

  Future<void> setDayLimit(int value) async {
    dayLimit = value.clamp(1, 99);
    notifyListeners();
    await settings.write(SettingKeys.dayLimit, '$dayLimit');
  }

  Future<void> markVoiceIntroSeen() async {
    voiceIntroSeen = true;
    await settings.write(SettingKeys.voiceIntroSeen, '1');
  }

  Future<OrderDraft?> unfinishedOrder() async {
    final json = await settings.read(SettingKeys.orderDraft);
    if (json == null) return null;
    final draft = OrderDraft.fromJson(json, await catalog.garments());
    return draft == null || draft.isEmpty ? null : draft;
  }

  Future<void> discardUnfinished() =>
      settings.write(SettingKeys.orderDraft, null);

  Future<OrderFlowController> newOrderFlow({
    OrderDraft? resume,
    VoidCallback? onSaved,
  }) async => OrderFlowController(
    orders: orders,
    customers: customers,
    dictionary: dictionary,
    settings: settings,
    garments: await catalog.garments(),
    words: await dictionary.words(),
    input: speechInput,
    output: speechOutput,
    listenReadiness: listen ?? ListenReadiness.notInstalled,
    now: now,
    lang: lang,
    fractionStyle: fractionStyle,
    dayLimit: dayLimit,
    resume: resume,
    onSaved: onSaved,
  );

  /// Takes or picks a picture and stores it with the order. Returns its file
  /// name, or null if the person went back.
  Future<String?> addPhoto(
    String orderId,
    PhotoKind kind, {
    required bool camera,
  }) async {
    // Android may close the app while the camera is open; remember where the
    // picture belongs.
    await settings.write(SettingKeys.pendingPhoto, '$orderId|${kind.name}');
    try {
      final path = await photoSource.pick(camera: camera);
      if (path == null) return null;
      final name = await photoStore.add(path);
      await orders.addPhoto(orderId, kind, name);
      return name;
    } finally {
      await settings.write(SettingKeys.pendingPhoto, null);
    }
  }

  Future<void> _recoverPhoto() async {
    final pending = await settings.read(SettingKeys.pendingPhoto);
    if (pending == null) return;
    try {
      final path = await photoSource.recoverLost();
      if (path != null) {
        final [orderId, kind] = pending.split('|');
        await orders.addPhoto(
          orderId,
          PhotoKind.values.byName(kind),
          await photoStore.add(path),
        );
      }
    } on Object catch (e, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack));
    }
    await settings.write(SettingKeys.pendingPhoto, null);
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

extension AppContext on BuildContext {
  Lang get lang => AppScope.of(this).lang;
  String t(Msg message) => message.of(lang);
  Spoken get spoken => AppScope.of(this).spoken;
}
