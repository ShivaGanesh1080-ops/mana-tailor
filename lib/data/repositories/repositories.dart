import '../../core/calendar_date.dart';
import '../models.dart';

/// The app talks only to these interfaces, never to SQLite directly, so the
/// storage behind them can be replaced or synced later.

abstract interface class CatalogRepository {
  /// Garments in display order, each with its active measurement fields.
  Future<List<Garment>> garments();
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

  /// Orders for [day] that are not yet delivered.
  Future<int> openOn(CalendarDate day, {String? except});

  Future<void> addTranscripts(String orderId, List<Transcript> transcripts);
  Future<void> setDesignNote(String orderId, String note);
  Future<void> setPrice(String orderId, int rupees);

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
  static const orderDraft = 'order_draft';
  static const pendingPhoto = 'pending_photo';
}
