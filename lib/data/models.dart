import '../core/calendar_date.dart';
import '../core/rupees.dart';
import '../l10n/lang.dart';
import '../l10n/msg.dart';

class Garment {
  const Garment({
    required this.id,
    required this.code,
    required this.names,
    required this.fields,
  });
  final String id;
  final String code;
  final Msg names;
  final List<MeasureField> fields;

  String name(Lang lang) => names.of(lang);

  MeasureField? field(String code) {
    for (final f in fields) {
      if (f.code == code) return f;
    }
    return null;
  }
}

class MeasureField {
  const MeasureField({
    required this.id,
    required this.code,
    required this.names,
    required this.minEighths,
    required this.maxEighths,
  });
  final String id;
  final String code;
  final Msg names;
  final int minEighths;
  final int maxEighths;

  String name(Lang lang) => names.of(lang);
  bool inRange(int eighths) => eighths >= minEighths && eighths <= maxEighths;
}

enum WordKind { field, garment }

class DictionaryWord {
  const DictionaryWord({
    required this.id,
    required this.kind,
    required this.target,
    required this.spoken,
    required this.verified,
  });
  final String id;
  final WordKind kind;
  final String target;
  final String spoken;
  final bool verified;
}

class Customer {
  const Customer({
    required this.id,
    required this.name,
    this.mobile,
    this.lastOrderDate,
    this.lastGarment,
  });
  final String id;
  final String name;
  final String? mobile;

  /// Delivery date and garment of the newest order, to tell apart customers
  /// who share a name.
  final CalendarDate? lastOrderDate;
  final Garment? lastGarment;
}

enum ValueSource { voice, touch }

class MeasuredValue {
  const MeasuredValue({
    required this.eighths,
    required this.source,
    this.rangeConfirmed = false,
  });
  final int eighths;
  final ValueSource source;
  final bool rangeConfirmed;
}

/// Exactly what the recogniser returned, kept for every order.
class Transcript {
  const Transcript({
    required this.step,
    required this.text,
    required this.heardAt,
    this.otherGuesses = const [],
  });
  final String step;
  final String text;
  final List<String> otherGuesses;
  final DateTime heardAt;
}

enum PhotoKind { cloth, design, slip }

class OrderPhoto {
  const OrderPhoto({
    required this.id,
    required this.kind,
    required this.fileName,
  });
  final String id;
  final PhotoKind kind;
  final String fileName;
}

enum OrderStatus { pending, stitching, ready, delivered }

/// What is needed to save an order.
class OrderInput {
  const OrderInput({
    required this.customerName,
    required this.garment,
    required this.values,
    required this.deliveryDate,
    this.customerId,
    this.mobile,
    this.price,
    this.advance,
    this.advancePaidOn,
    this.designNote,
  });

  /// An existing customer chosen by touch or voice; null means "new name".
  final String? customerId;
  final String customerName;
  final Garment garment;

  /// field code -> value.
  final Map<String, MeasuredValue> values;
  final CalendarDate deliveryDate;

  /// Null means "not said", never "remove it".
  final String? mobile;
  final int? price;
  final int? advance;
  final CalendarDate? advancePaidOn;
  final String? designNote;
}

class OrderSummary {
  const OrderSummary({
    required this.id,
    required this.customer,
    required this.garment,
    required this.deliveryDate,
    required this.status,
  });
  final String id;
  final Customer customer;
  final Garment garment;
  final CalendarDate deliveryDate;
  final OrderStatus status;
}

class OrderDetails {
  const OrderDetails({
    required this.summary,
    required this.values,
    required this.transcripts,
    required this.photos,
    required this.paidRupees,
    this.priceRupees,
    this.designNote,
  });
  final OrderSummary summary;
  final Map<String, MeasuredValue> values;
  final List<Transcript> transcripts;
  final List<OrderPhoto> photos;
  final List<int> paidRupees;
  final int? priceRupees;
  final String? designNote;

  int? get balance {
    final price = priceRupees;
    return price == null
        ? null
        : Rupees.balance(price: price, paid: paidRupees);
  }
}
