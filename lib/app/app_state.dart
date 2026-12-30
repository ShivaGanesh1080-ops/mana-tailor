import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';

import '../config/app_config.dart';
import '../core/calendar_date.dart';
import '../core/eighths.dart';
import '../core/voice/phrase_dictionary.dart';
import '../core/voice/spoken.dart';
import '../core/voice/styles.dart';
import '../data/models.dart';
import '../data/repositories/repositories.dart';
import '../flow/assistant_controller.dart';
import '../flow/date_change_controller.dart';
import '../flow/lesson_controller.dart';
import '../flow/morning_controller.dart';
import '../flow/order_draft.dart';
import '../flow/reminder_notes.dart';
import '../flow/order_flow_controller.dart';
import '../l10n/lang.dart';
import '../l10n/msg.dart';
import '../services/backup.dart';
import '../services/files.dart';
import '../services/phone.dart';
import '../services/photo_store.dart';
import '../services/offline_voice.dart';
import '../services/voice.dart';
import '../services/pay_picture.dart';
import '../services/voice_packs.dart';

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
    required this.designs,
    required this.phone,
    required this.payPictures,
    required this.reminders,
    required this.files,
    required this.backup,
    this.now = DateTime.now,
    this.waitForMore = const Duration(seconds: 4),
  });

  /// How long a pause in a long spoken order may be.
  final Duration waitForMore;

  final CatalogRepository catalog;
  final DictionaryRepository dictionary;
  final CustomerRepository customers;
  final OrderRepository orders;
  final SettingsRepository settings;
  final ChosenVoice speechInput;
  final SpeechOutput speechOutput;
  final PhotoSource photoSource;
  final PhotoStore photoStore;
  final DesignRepository designs;
  final PhoneLinks phone;
  final PayPictures payPictures;
  final Reminders reminders;
  final FileExchange files;
  final BackupService backup;
  final DateTime Function() now;

  /// Language of the screen and of the voice.
  Lang lang = Lang.te;
  FractionStyle fractionStyle = FractionStyle.words;
  int dayLimit = AppConfig.defaultDayLimit;
  Spoken get spoken => Spoken(lang, fractionStyle);
  bool voiceIntroSeen = false;
  bool reminderOn = true;

  /// Minutes after midnight.
  int reminderMinute = AppConfig.defaultReminderMinute;

  /// Null until the phone has answered.
  bool? reminderAllowed;
  String shopName = '';

  /// Where customers can pay, or null when none was entered.
  String? upiId;

  /// Day of the last backup, or null when there was none yet.
  CalendarDate? lastBackup;
  late CalendarDate _backupSince;

  /// The day the next backup is due.
  CalendarDate get backupDue =>
      (lastBackup ?? _backupSince).addDays(AppConfig.backupEvery);
  bool get backupIsDue => !today.isBefore(backupDue);
  CalendarDate get today => CalendarDate.fromDateTime(now());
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
    reminderOn = await settings.read(SettingKeys.reminderOn) != '0';
    reminderMinute =
        int.tryParse(await settings.read(SettingKeys.reminderTime) ?? '') ??
        AppConfig.defaultReminderMinute;
    final files = await settings.read(SettingKeys.voiceFiles) ?? '';
    for (final l in Lang.values) {
      speechInput.choose(l, file: files.split(',').contains(l.name));
    }
    shopName = await catalog.shopName();
    upiId = await settings.read(SettingKeys.upiId);
    lastBackup = await _readDay(SettingKeys.lastBackup);
    final since = await _readDay(SettingKeys.backupSince);
    if (since == null) {
      await settings.write(SettingKeys.backupSince, today.toIso());
    }
    _backupSince = since ?? today;
    await _recoverPhoto();
    unawaited(planReminders());
  }

  Future<CalendarDate?> _readDay(String key) async {
    final day = await settings.read(key);
    return day == null ? null : CalendarDate.parse(day);
  }

  // ---------------------------------------------------------------- backup

  Future<void> markBackupDone() async {
    lastBackup = today;
    notifyListeners();
    await settings.write(SettingKeys.lastBackup, today.toIso());
    await planReminders();
  }

  /// Replaces everything and then reads the settings again.
  /// With [isBackup] the file counts as the last backup, from its own day.
  Future<void> restoreBackup(
    CheckedBackup data, {
    required bool isBackup,
  }) async {
    await backup.restore(data);
    if (isBackup) {
      await settings.write(
        SettingKeys.lastBackup,
        CalendarDate.fromDateTime(data.createdAt).toIso(),
      );
    }
    await settings.write(SettingKeys.pendingPhoto, null);
    await load();
    notifyListeners();
    await checkVoice();
  }

  // -------------------------------------------------------------- reminder

  var _planning = false;

  /// Called whenever an order or a customer changed: the phone is told again
  /// what each coming morning's reminder says.
  void ordersChanged() {
    if (_planning) return;
    _planning = true;
    // After the running save has finished.
    unawaited(
      Future(() {
        _planning = false;
        return planReminders();
      }),
    );
  }

  Future<void> planReminders() async {
    try {
      await reminders.plan(
        on: reminderOn,
        minuteOfDay: reminderMinute,
        notes: reminderNotes(
          await orders.open(),
          today,
          lang,
          backupDue: backupDue,
        ),
      );
      final allowed = await reminders.allowed();
      if (allowed != reminderAllowed) {
        reminderAllowed = allowed;
        notifyListeners();
      }
    } on Object catch (e, stack) {
      // An order must never fail because of its reminder.
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack));
    }
  }

  Future<void> askReminderPermission() async {
    reminderAllowed = await reminders.request();
    notifyListeners();
    await planReminders();
  }

  Future<void> setReminder({bool? on, int? minute}) async {
    reminderOn = on ?? reminderOn;
    reminderMinute = minute ?? reminderMinute;
    notifyListeners();
    await settings.write(SettingKeys.reminderOn, reminderOn ? '1' : '0');
    await settings.write(SettingKeys.reminderTime, '$reminderMinute');
    await planReminders();
  }

  /// True when the morning page should open by itself: the reminder was
  /// tapped, or this is the first time today and something is due.
  Future<bool> morningIsDue() async {
    final tapped = await reminders.openedByTap();
    final day = today.toIso();
    final first = await settings.read(SettingKeys.lastMorning) != day;
    if (first) await settings.write(SettingKeys.lastMorning, day);
    if (!tapped && !first) return false;
    final open = await orders.open();
    return open.any((o) => MorningController.concerns(o, today));
  }

  Future<void> setShopName(String name) async {
    if (name.trim().isEmpty) return;
    shopName = name.trim();
    notifyListeners();
    await catalog.setShopName(shopName);
  }

  Future<void> setUpiId(String? id) async {
    upiId = id;
    notifyListeners();
    await settings.write(SettingKeys.upiId, id);
  }

  Future<DateChangeController> newDateChange({VoidCallback? onSaved}) async =>
      DateChangeController(
        orders: orders,
        garments: PhraseDictionary({
          for (final w in await dictionary.words())
            if (w.kind == WordKind.garment) w.spoken: w.target,
        }),
        now: now,
        input: speechInput,
        output: speechOutput,
        listenReadiness: listen ?? ListenReadiness.notInstalled,
        lang: lang,
        fractionStyle: fractionStyle,
        dayLimit: dayLimit,
        onSaved: onSaved,
      );

  Future<AssistantController> newAssistant({
    required void Function(String heard) onNewOrder,
    required void Function(OrderSummary order, String heard) onChangeDate,
    VoidCallback? onSaved,
  }) async {
    final words = await dictionary.words();
    PhraseDictionary of(WordKind kind) => PhraseDictionary({
      for (final w in words)
        if (w.kind == kind) w.spoken: w.target,
    });
    return AssistantController(
      orders: orders,
      garments: of(WordKind.garment),
      fields: of(WordKind.field),
      now: now,
      removeFiles: photoStore.remove,
      onNewOrder: onNewOrder,
      onChangeDate: onChangeDate,
      onSaved: () {
        onSaved?.call();
        unawaited(planReminders());
      },
      input: speechInput,
      output: speechOutput,
      listenReadiness: listen ?? ListenReadiness.notInstalled,
      lang: lang,
      fractionStyle: fractionStyle,
    );
  }

  MorningController newMorning({
    required Future<void> Function(OrderSummary, String) onMove,
    required Future<void> Function(OrderSummary) onWhatsApp,
    VoidCallback? onSaved,
  }) => MorningController(
    orders: orders,
    today: today,
    onMove: onMove,
    onWhatsApp: onWhatsApp,
    onSaved: onSaved,
    input: speechInput,
    output: speechOutput,
    listenReadiness: listen ?? ListenReadiness.notInstalled,
    lang: lang,
    fractionStyle: fractionStyle,
  );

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

  /// Listens to the present language with its voice file, or with the phone.
  Future<void> useVoiceFile(bool file, {Lang? of}) async {
    speechInput.choose(of ?? lang, file: file);
    await settings.write(
      SettingKeys.voiceFiles,
      speechInput.chosen.map((l) => l.name).join(','),
    );
    await checkVoice();
  }

  Future<VoicePack> addVoiceFile(String path) async {
    final VoicePack pack;
    try {
      pack = await speechInput.offline.add(path);
    } finally {
      final copy = File(path); // large, and only a copy
      if (copy.existsSync()) await copy.delete();
    }
    await useVoiceFile(true, of: pack.lang);
    return pack;
  }

  Future<void> removeVoiceFile() async {
    await speechInput.offline.remove(lang);
    await useVoiceFile(false);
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
    unawaited(planReminders());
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
    void Function(String heard)? onRequest,
  }) async => OrderFlowController(
    onRequest: onRequest,
    orders: orders,
    customers: customers,
    dictionary: dictionary,
    settings: settings,
    catalog: catalog,
    garments: await catalog.garments(),
    words: await dictionary.words(),
    styleUses: await orders.styleUses(),
    input: speechInput,
    output: speechOutput,
    listenReadiness: listen ?? ListenReadiness.notInstalled,
    now: now,
    waitForMore: waitForMore,
    lang: lang,
    fractionStyle: fractionStyle,
    dayLimit: dayLimit,
    resume: resume,
    onSaved: onSaved,
  );

  /// The words of one lesson on the "learn my voice" page.
  Future<List<LessonWord>> lesson(WordKind kind) async {
    final garments = await catalog.garments();
    switch (kind) {
      case WordKind.field:
        final names = <String, Msg>{};
        for (final f in garments.expand((g) => g.fields)) {
          names[f.code] ??= f.names;
        }
        return [
          for (final e in names.entries)
            (kind: kind, target: e.key, name: e.value),
        ];
      case WordKind.garment:
        return [
          for (final g in garments) (kind: kind, target: g.code, name: g.names),
        ];
      case WordKind.style:
        return [
          for (final s in seedStyles)
            (kind: kind, target: s.code, name: s.name),
        ];
      case WordKind.number:
        return [
          for (var e = 1; e < Eighths.perInch; e++)
            (
              kind: kind,
              target: Eighths.format(e),
              name: Msg.build((l) => Spoken(l, fractionStyle).measurement(e)),
            ),
        ];
    }
  }

  Future<LessonController> newLesson(WordKind kind) async => LessonController(
    words: await lesson(kind),
    dictionary: dictionary,
    known: await dictionary.words(),
    input: speechInput,
    output: speechOutput,
    listenReadiness: listen ?? ListenReadiness.notInstalled,
    lang: lang,
    fractionStyle: fractionStyle,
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
