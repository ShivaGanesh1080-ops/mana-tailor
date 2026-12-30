import '../calendar_date.dart';
import 'date_parser.dart';
import 'number_parser.dart';
import 'phrase_dictionary.dart';
import 'small_talk.dart';
import 'tokenizer.dart';

enum RequestKind {
  // Questions
  listDay,
  listLate,
  listReady,
  listUnpaid,
  find,
  measures,
  balance,

  // Things to do, each only after a "yes"
  markStitching,
  markReady,
  markDelivered,
  pay,
  delete,

  // Handled on their own pages
  changeDate,
  newOrder,
}

/// What a person wants from the shop's book: "లక్ష్మి ఆర్డర్ ఎప్పుడు?", "ఈరోజు
/// ఏమి ఇవ్వాలి?", "లక్ష్మి 500 ఇచ్చింది", "రమ ఆర్డర్ తీసేయ్".
class ShopRequest {
  const ShopRequest({
    required this.kind,
    this.words = const [],
    this.garment,
    this.date,
    this.rupees,
    this.byUpi = false,
    this.asks = false,
  });

  /// It is a question: "when", "who", "how much".
  final bool asks;

  /// Null when nothing but perhaps a name was said.
  final RequestKind? kind;

  /// Everything that has no meaning here: usually the customer's name.
  final List<String> words;
  final String? garment;
  final CalendarDate? date;
  final int? rupees;
  final bool byUpi;

  static Set<String> _set(String words) => Tokenizer.words(words.split(' '));

  static final _delete = _set(
    'తీసేయ్ తీసేయి తీసెయ్ తీసెయ్యి తీసేయండి తీసెయ్యండి తీసివేయి తొలగించు '
    'తొలగించండి డిలీట్ డిలిట్ క్యాన్సిల్ క్యాన్సల్ కాన్సిల్ రద్దు delete cancel '
    'remove हटाओ हटा हटाइए रद्द डिलीट कैंसिल कैंसल நீக்கு நீக்குங்க அழி ரத்து '
    'டெலிட் கேன்சல்',
  );
  static final _delivered = _set(
    'ఇచ్చేశాం ఇచ్చేశాను ఇచ్చేసాం ఇచ్చేసాను ఇచ్చేశా ఇచ్చేసినం తీసుకెళ్ళారు '
    'తీసుకెళ్లారు తీసుకెళ్ళింది తీసుకెళ్లింది తీసుకుపోయారు తీసుకుపోయింది '
    'delivered collected డెలివర్డ్ கொடுத்தாச்சு கொடுத்துட்டேன் கொடுத்துட்டோம்',
  );
  static final _paid = _set(
    'ఇచ్చారు ఇచ్చింది ఇచ్చాడు ఇచ్చిన ఇచ్చిండు కట్టారు కట్టింది కట్టాడు పంపారు '
    'పంపింది వేసారు వేశారు paid gave given pay दिया दिए दी दे भेजे கொடுத்தாங்க '
    'கொடுத்தார் கொடுத்தாள் கட்டினாங்க',
  );
  static final _upi = _set(
    'ఫోన్‌పే ఫోన్పే ఫోన్‌పేలో యూపీఐ గూగుల్‌పే గూగుల్పే upi phonepe gpay यूपीआई '
    'फोनपे போன்பே யுபிஐ',
  );
  static final _measures = _set(
    'కొలతలు కొలత కొలతలూ సైజు సైజులు measurements measurement size sizes नाप माप '
    'साइज அளவு அளவுகள் சைஸ்',
  );
  static final _money = _set(
    'బాకీ బాకి డబ్బులు డబ్బు పైసలు రూపాయలు balance money owe owes rupees '
    'बाकी पैसे पैसा रुपये பாக்கி பணம் காசு ரூபாய்',
  );
  static final _howMuch = _set(
    'ఎంత ఎన్ని much कितना कितने कितनी எவ்வளவு எத்தனை',
  );
  static final _who = _set(
    'ఎవరు ఎవరెవరు ఎవరివి ఎవరిది ఎవరి who whose किसका किसके किसकी कौन யார் யாருடைய',
  );
  static final _what = _set(
    'ఏమి ఏం ఏంటి ఏవి ఏమున్నాయి ఏమేమి ఏవేవి what which list show '
    'చూపించు చూపించండి చూపెట్టు क्या दिखाओ दिखाइए कौनसे என்ன காட்டு எது',
  );
  static final _when = _set(
    'ఎప్పుడు ఎప్పటికి ఎపుడు ఎప్పుడివ్వాలి when कब எப்போ எப்போது என்னைக்கு',
  );
  static final _where = _set(
    'ఎక్కడ ఎంతవరకు సంగతి వివరాలు స్టేటస్ status details कहाँ कहां कहा எங்கே',
  );
  static final _ready = _set(
    'రెడీ రెడి సిద్ధం పూర్తయింది పూర్తయ్యింది అయిపోయింది ready finished complete '
    'तैयार रेडी ரெடி தயார் முடிந்தது முடிஞ்சது',
  );
  static final _isIt = _set(
    'అయిందా అయ్యిందా అయినవి అయినవా ఉందా ఉన్నాయా పూర్తయిందా అయిపోయిందా '
    'రెడీనా ஆச்சா இருக்கா',
  );
  static final _stitching = _set(
    'కుడుతున్నా కుడుతున్నాం కుడుతున్నాను మొదలుపెట్టాను మొదలుపెట్టాం stitching '
    'started सिल தைக்கிறேன் தைக்கிறோம்',
  );
  static final _late = _set(
    'ఆలస్యం ఆలస్యమైనవి లేటు లేట్ late overdue देर देरी लेट தாமதம் லேட்',
  );
  static final _move = _set(
    'మార్చు మార్చండి మార్చాలి వాయిదా అవ్వలేదు అవలేదు కాలేదు అవ్వదు కుదరదు కుదరలేదు '
    'change postpone move बदलो बदलना மாற்று மாத்து',
  );
  static final _new = _set('కొత్త new नया नई புது புதிய');
  static final _order = _set(
    'ఆర్డర్ ఆర్డర్లు ఆర్డర్స్ ఆర్డరు ఆర్డర్‌ని ఆర్డర్ను order orders ऑर्डर '
    'ஆர்டர் ஆர்டர்கள் ఇవ్వాల్సినవి ఇవ్వాల్సిన ఇవ్వాల్సింది ఇవ్వాలి ఇవ్వాలా '
    'ఇచ్చేవి ఉన్నాయి అయినా అయింది అయ్యింది అయిపోయినవి చేయి చెయ్యి చేయండి చెయ్ '
    'గారి గారు గారిది గారికి గారివి వాళ్ళ వాళ్ల వాళ్ళది వాళ్లది వాళ్ళు కి ది '
    'తేదీ డేట్ date due s the for from to do does did how गया हुआ हो देना देने करो '
    'कर का की के को जी ने आज में कल कुछ सब கொடுக்கணும் வேண்டும் பண்ணு ஆச்சு ஓட '
    'ఇంకా అన్నీ అన్ని మొత్తం all',
  );

  static ShopRequest parse(
    String text, {
    required PhraseDictionary garments,
    required CalendarDate today,
  }) {
    final t = Tokenizer.tokens(text);
    final dates = DateParser(today);
    final said = <Set<String>>{};
    final words = <String>[];
    final codes = <String>{};
    CalendarDate? date;
    int? rupees;
    var i = 0;
    while (i < t.length) {
      final w = t[i];
      final groups = [
        for (final g in _groups)
          if (g.contains(w)) g,
      ];
      if (groups.isNotEmpty) {
        said.addAll(groups);
        i++;
      } else if (dates.matchAt(t, i) case final m?) {
        date ??= m.date.dates.firstOrNull;
        i = m.end;
      } else if (garments.matchAt(t, i) case final g?) {
        codes.add(g.target);
        i = g.end;
      } else if (NumberParser.matchAt(t, i) case final n?
          when (n.whole ?? 0) >= 10) {
        rupees ??= n.whole;
        i = n.end;
      } else {
        // బ్లౌజులు, 500కి
        final plain = SmallTalk.tokens(w, books: [garments]);
        if (plain.length == 1 && garments.target(plain.single) != null) {
          codes.add(garments.target(plain.single)!);
        } else if (plain.isNotEmpty &&
            !_order.contains(w) &&
            !DateParser.isDateFiller(w)) {
          words.add(w);
        }
        i++;
      }
    }
    bool has(Set<String> g) => said.contains(g);
    final asks = [_who, _what, _when, _where, _howMuch, _isIt].any(has);
    final named = words.isNotEmpty;
    final kind = switch (null) {
      _ when has(_delete) => RequestKind.delete,
      _ when has(_move) => RequestKind.changeDate,
      _ when has(_new) => RequestKind.newOrder,
      _ when rupees != null && (has(_paid) || has(_upi)) => RequestKind.pay,
      _ when has(_measures) && (named || asks) => RequestKind.measures,
      _ when named && has(_when) => RequestKind.find,
      _ when has(_howMuch) || has(_money) =>
        named ? RequestKind.balance : RequestKind.listUnpaid,
      _ when has(_late) => named ? RequestKind.find : RequestKind.listLate,
      _ when has(_ready) =>
        !named
            ? RequestKind.listReady
            : asks
            ? RequestKind.find
            : RequestKind.markReady,
      _ when has(_delivered) && named => RequestKind.markDelivered,
      _ when has(_stitching) && named => RequestKind.markStitching,
      _ when named && asks => RequestKind.find,
      _ when date != null && !named => RequestKind.listDay,
      _ => null,
    };
    return ShopRequest(
      kind: kind,
      words: words,
      garment: codes.length == 1 ? codes.single : null,
      date: date,
      rupees: rupees,
      byUpi: has(_upi),
      asks: asks,
    );
  }

  static final _groups = [
    _delete, _delivered, _paid, _upi, _measures, _money, _howMuch, _who, //
    _what, _when, _where, _ready, _isIt, _stitching, _late, _move, _new,
  ];
}
