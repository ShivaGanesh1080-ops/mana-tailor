import 'dart:convert';

import '../core/calendar_date.dart';
import '../core/voice/styles.dart';
import '../data/models.dart';
import '../l10n/msg.dart';

/// An order that is still being taken. It is written to the database after
/// every answer, so a phone call or a flat battery loses nothing.
class OrderDraft {
  String name = '';
  Customer? customer;
  Garment? garment;
  final Map<String, MeasuredValue> values = {};
  final Set<String> skipped = {};
  final List<Transcript> transcripts = [];
  CalendarDate? deliveryDate;

  /// The two dates a weekday can mean, until one is chosen.
  List<CalendarDate> dateChoices = const [];
  String? mobile;

  /// "రౌండ్ నెక్": said together with the garment. Empty means none.
  String? styleName;

  /// The price question was already put, so it is not repeated.
  bool priceAsked = false;
  String? designNote;
  String? designId;
  int? price;
  int? advance;

  /// Style and garment together, once the garment is known.
  Msg? get title => switch (garment) {
    final g? => StyleBook.title(styleName, g.names),
    null => null,
  };

  bool get isEmpty => name.isEmpty && garment == null && values.isEmpty;

  /// Fields that have neither a value nor an explicit "not needed".
  List<MeasureField> get missing => [
    for (final f in garment?.fields ?? const <MeasureField>[])
      if (!values.containsKey(f.code) && !skipped.contains(f.code)) f,
  ];

  String toJson() => jsonEncode({
    'name': name,
    if (customer case final c?)
      'customer': {'id': c.id, 'name': c.name, 'mobile': c.mobile},
    'garment': garment?.code,
    'values': {
      for (final e in values.entries)
        e.key: [e.value.eighths, e.value.source.name, e.value.rangeConfirmed],
    },
    'skipped': skipped.toList(),
    'date': deliveryDate?.toIso(),
    'dates': [for (final d in dateChoices) d.toIso()],
    'mobile': mobile,
    'style': styleName,
    'priceAsked': priceAsked,
    'design': designNote,
    'designId': designId,
    'price': price,
    'advance': advance,
    'transcripts': [
      for (final t in transcripts)
        {
          'step': t.step,
          'text': t.text,
          'others': t.otherGuesses,
          'at': t.heardAt.toUtc().toIso8601String(),
        },
    ],
  });

  /// Null when the saved text cannot be read, so a bad draft never blocks
  /// the app.
  static OrderDraft? fromJson(String text, List<Garment> garments) {
    try {
      final json = jsonDecode(text) as Map<String, Object?>;
      final draft = OrderDraft()..name = json['name']! as String;
      if (json['customer'] case final Map<String, Object?> c) {
        draft.customer = Customer(
          id: c['id']! as String,
          name: c['name']! as String,
          mobile: c['mobile'] as String?,
        );
      }
      draft.garment = garments
          .where((g) => g.code == json['garment'])
          .firstOrNull;
      final garment = draft.garment;
      (json['values']! as Map<String, Object?>).forEach((code, v) {
        if (garment?.field(code) == null) return;
        final [eighths as int, source as String, confirmed as bool] =
            v! as List<Object?>;
        draft.values[code] = MeasuredValue(
          eighths: eighths,
          source: ValueSource.values.byName(source),
          rangeConfirmed: confirmed,
        );
      });
      draft.skipped.addAll((json['skipped']! as List).cast<String>());
      if (json['date'] case final String d) {
        draft.deliveryDate = CalendarDate.parse(d);
      }
      draft
        ..dateChoices = [
          for (final d in (json['dates'] as List? ?? const []).cast<String>())
            CalendarDate.parse(d),
        ]
        ..mobile = json['mobile'] as String?
        ..styleName = json['style'] as String?
        ..priceAsked = json['priceAsked'] as bool? ?? false
        ..designNote = json['design'] as String?
        ..designId = json['designId'] as String?
        ..price = json['price'] as int?
        ..advance = json['advance'] as int?;
      for (final t in (json['transcripts']! as List).cast<Map>()) {
        draft.transcripts.add(
          Transcript(
            step: t['step'] as String,
            text: t['text'] as String,
            otherGuesses: (t['others'] as List).cast(),
            heardAt: DateTime.parse(t['at'] as String),
          ),
        );
      }
      return draft;
    } on Object {
      return null;
    }
  }
}
