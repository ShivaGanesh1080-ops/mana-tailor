import '../../core/calendar_date.dart';
import '../../l10n/lang.dart';
import '../models.dart';

/// The app talks only to these interfaces, never to SQLite directly, so the
/// storage behind them can be replaced or synced later.

abstract interface class CatalogRepository {
  /// Garments in display order, each with its active measurement fields.
  Future<List<Garment>> garments();

  /// The shop's name, used under messages to customers.
  Future<String> shopName();
  Future<void> setShopName(String name);

  /// The same, with the switched-off fields too, for Settings.
  Future<List<Garment>> allGarments();
  Future<void> renameField(String fieldId, String name, Lang lang);
  Future<void> setFieldRange(String fieldId, int minEighths, int maxEighths);
  Future<void> setFieldActive(String fieldId, {required bool active});

  /// Swaps a field with the one above it.
  Future<void> moveFieldUp(Garment garment, MeasureField field);
  Future<void> addField(Garment garment, String name);

  /// Adds a kind of garment with copies of [fields]. Its name is also the word
  /// that means it.
  Future<Garment> addGarment(String name, List<MeasureField> fields);
  Future<void> renameGarment(String garmentId, String name, Lang lang);
  Future<void> setGarmentActive(String garmentId, {required bool active});
}

abstract interface class DesignRepository {
  /// Newest first.
  Future<List<Design>> all();

  /// Adds a design, or changes the one with [id].
  Future<void> save({
    required String name,
    required Garment garment,
    int? priceRupees,
    String? fileName,
    String? id,
  });
  Future<void> delete(String id);
}

/// What stopped a new word from being saved.
enum TeachProblem { empty, isNumber, usedElsewhere }

abstract interface class DictionaryRepository {
  Future<List<DictionaryWord>> words();

  /// Saves a word taught by a person (stored as verified). If the word
  /// already means something else it is only moved when [replace] is true.
  Future<TeachProblem?> teach({
    required WordKind kind,
    required String target,
    required String spoken,
    bool replace = false,
  });

  Future<void> markVerified(String id);
  Future<void> delete(String id);
}

abstract interface class CustomerRepository {
  /// Customers with exactly this name (ignoring spaces and case).
  Future<List<Customer>> withName(String name);
  Future<void> setMobile(String customerId, String mobile);
  Future<void> setName(String customerId, String name);
  Future<Customer?> byId(String id);

  /// Part of a name or of a mobile number. Empty text lists everybody, the
  /// most recently used first.
  Future<List<Customer>> search(String text);

  /// Removes the customer with all their orders. Returns the names of the
  /// photo files that nothing uses any more.
  Future<List<String>> delete(String customerId);
}

abstract interface class OrderRepository {
  /// Saves customer, order, measurements and transcripts together, or
  /// nothing at all.
  Future<String> create(OrderInput input, List<Transcript> transcripts);

  /// Same all-or-nothing rule. A changed date is added to the date history.
  Future<void> update(
    String orderId,
    OrderInput input,
    List<Transcript> newTranscripts,
  );

  /// Everything not yet delivered, earliest delivery date first.
  Future<List<OrderSummary>> open();
  Future<List<OrderSummary>> ofCustomer(String customerId);
  Future<void> setStatus(String orderId, OrderStatus status);

  /// Removes the order with its sizes, payments and photos; the customer
  /// stays. Returns the names of the photo files that nothing uses any more.
  Future<List<String>> delete(String orderId);

  /// Returns the photo file when nothing uses it any more.
  Future<List<String>> deletePhoto(String photoId);

  /// Changes the date and adds the change to the date history.
  Future<void> changeDate(String orderId, CalendarDate date);
  Future<void> addPayment(
    String orderId,
    int rupees,
    PayMethod method,
    CalendarDate paidOn,
  );
  Future<void> deletePayment(String paymentId);

  /// A null [value] means "not given".
  Future<void> setMeasurement(
    String orderId,
    MeasureField field,
    MeasuredValue? value,
  );
  Future<void> setStyle(String orderId, GarmentStyle style);
  Future<void> setDesign(String orderId, Design design);

  /// The newest values taken for this customer and garment, by field code.
  Future<Map<String, MeasuredValue>> lastMeasures(
    String customerId,
    String garmentId,
  );

  /// Delivered orders, the latest first.
  Future<List<OrderSummary>> delivered({int limit = 100});

  /// Orders for [day] that are not yet delivered.
  Future<int> openOn(CalendarDate day, {String? except});

  Future<void> addTranscripts(String orderId, List<Transcript> transcripts);
  Future<void> setDesignNote(String orderId, String note);
  Future<void> setPrice(String orderId, int rupees);

  /// Style and price of every order that has one of them, the newest first.
  Future<List<StyleUse>> styleUses();

  /// Replaces the advance recorded for the order.
  Future<void> setAdvance(String orderId, int rupees, CalendarDate paidOn);
  Future<void> addPhoto(String orderId, PhotoKind kind, String fileName);
  Future<OrderDetails?> details(String orderId);

  /// Newest first.
  Future<List<OrderSummary>> recent({int limit = 50});
}

abstract interface class SettingsRepository {
  Future<String?> read(String key);

  /// A null [value] removes the key.
  Future<void> write(String key, String? value);
}

abstract final class SettingKeys {
  static const language = 'language';
  static const voiceIntroSeen = 'voice_intro_seen';
  static const fractionStyle = 'fraction_style';
  static const dayLimit = 'day_limit';

  /// Languages heard with a voice file instead of the phone's recogniser.
  static const voiceFiles = 'voice_files';
  static const reminderOn = 'reminder_on';
  static const reminderTime = 'reminder_time';
  static const lastMorning = 'last_morning';

  /// Day of the last backup; [backupSince] is the first day of use.
  static const lastBackup = 'last_backup';
  static const backupSince = 'backup_since';
  static const upiId = 'upi_id';
  static const orderDraft = 'order_draft';
  static const pendingPhoto = 'pending_photo';
}
