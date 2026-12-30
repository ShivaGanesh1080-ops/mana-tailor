import '../core/calendar_date.dart';
import '../core/rupees.dart';
import '../core/voice/styles.dart';
import '../l10n/lang.dart';
import '../l10n/msg.dart';

class Garment {
  const Garment({
    required this.id,
    required this.code,
    required this.names,
    required this.fields,
    this.active = true,
  });
  final String id;
  final String code;

  /// False when it was hidden in Settings. Old orders still show it.
  final bool active;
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
    this.active = true,
  });
  final String id;
  final String code;
  final Msg names;
  final int minEighths;
  final int maxEighths;

  /// False when it was switched off in Settings. Old orders still show it.
  final bool active;

  String name(Lang lang) => names.of(lang);
  bool inRange(int eighths) => eighths >= minEighths && eighths <= maxEighths;
}

/// What a learned word stands for. For a style the target is its code or its
/// own text; for a number it is the number in digits.
enum WordKind { field, garment, style, number }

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
    this.lastStyle,
    this.orderCount = 0,
  });
  final String id;
  final String name;
  final String? mobile;

  /// Delivery date, garment and style of the newest order, to tell apart customers
  /// who share a name.
  final CalendarDate? lastOrderDate;
  final Garment? lastGarment;
  final String? lastStyle;

  /// "రౌండ్ నెక్ బ్లౌజ్", or null before the first order.
  Msg? get lastTitle => switch (lastGarment) {
    final g? => StyleBook.title(lastStyle, g.names),
    null => null,
  };
  final int orderCount;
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

enum OrderStatus {
  pending,
  stitching,
  ready,
  delivered;

  /// What usually comes after this, or null at the end.
  OrderStatus? get next =>
      this == delivered ? null : OrderStatus.values[index + 1];
}

enum PayMethod { cash, upi }

class Payment {
  const Payment({
    required this.id,
    required this.rupees,
    required this.paidOn,
    required this.isAdvance,
    this.method,
  });
  final String id;
  final int rupees;
  final CalendarDate paidOn;
  final bool isAdvance;

  /// Null when nobody said how it was paid.
  final PayMethod? method;
}

class DateChange {
  const DateChange(this.from, this.to);
  final CalendarDate from;
  final CalendarDate to;
}

/// One entry of the design catalogue.
class Design {
  const Design({
    required this.id,
    required this.name,
    required this.garment,
    this.priceRupees,
    this.fileName,
  });
  final String id;
  final String name;
  final Garment garment;
  final int? priceRupees;
  final String? fileName;
}

/// Shapes chosen for the garment drawing, by code; null means "the usual".
class GarmentStyle {
  const GarmentStyle({this.neckFront, this.neckBack, this.sleeve});
  final String? neckFront;
  final String? neckBack;
  final String? sleeve;
}

/// A style and price used on an earlier order.
typedef StyleUse = ({String garmentId, String? style, int? price});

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
    this.designId,
    this.styleName,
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
  final String? designId;

  /// "రౌండ్ నెక్". Empty removes it.
  final String? styleName;
}

class OrderSummary {
  const OrderSummary({
    required this.id,
    required this.customer,
    required this.garment,
    required this.deliveryDate,
    required this.status,
    this.priceRupees,
    this.paidTotal = 0,
    this.styleName,
  });
  final String id;
  final Customer customer;
  final Garment garment;
  final CalendarDate deliveryDate;
  final OrderStatus status;
  final int? priceRupees;
  final int paidTotal;
  final String? styleName;

  /// Style and garment together: "రౌండ్ నెక్ బ్లౌజ్".
  Msg get title => StyleBook.title(styleName, garment.names);

  /// Null while the price is not known.
  int? get balance => switch (priceRupees) {
    final price? => Rupees.balance(price: price, paid: [paidTotal]),
    null => null,
  };
}

class OrderDetails {
  const OrderDetails({
    required this.summary,
    required this.values,
    required this.transcripts,
    required this.photos,
    required this.payments,
    required this.dateChanges,
    this.designNote,
    this.designFile,
    this.style = const GarmentStyle(),
  });
  final OrderSummary summary;
  final Map<String, MeasuredValue> values;
  final List<Transcript> transcripts;
  final List<OrderPhoto> photos;
  final List<Payment> payments;
  final List<DateChange> dateChanges;
  final String? designNote;

  /// Picture of the catalogue design, if one was chosen.
  final String? designFile;
  final GarmentStyle style;

  int? get priceRupees => summary.priceRupees;
  int? get balance => summary.balance;
}
