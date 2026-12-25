import 'number_parser.dart';
import 'number_words.dart';
import 'tokenizer.dart';

enum YesNo { yes, no }

/// Short fixed answers: yes / no, first / second, phone digits.
abstract final class AnswerParser {
  static final _yes = Tokenizer.words(const {
    'సరే', 'సరేనండి', 'అవును', 'అవునండి', 'ఓకే', 'ఓకె', 'కరెక్ట్', 'కరెక్టే', //
    'సరైనది', 'సరిగ్గా', 'సరిపోయింది', 'ఎస్', 'yes', 'ok', 'okay', 'correct',
    'हां',
    'हाँ',
    'जी',
    'ठीक',
    'सही',
    'ओके',
    'ஆமா',
    'ஆமாம்',
    'சரி',
    'ஓகே',
    'கரெக்ட்',
    'சரிதான்',
  });
  static final _no = Tokenizer.words(const {
    'కాదు',
    'కాదండి',
    'వద్దు',
    'వద్దండి',
    'లేదు',
    'లేదండి',
    'తప్పు',
    'మార్చు', //
    'మార్చండి', 'మార్చాలి', 'నో', 'no', 'wrong', 'change',
    'नहीं',
    'नही',
    'ना',
    'गलत',
    'बदलो',
    'बदलिए',
    'बदलना',
    'இல்லை',
    'இல்ல',
    'வேண்டாம்',
    'வேணாம்',
    'தப்பு',
    'மாற்று',
    'மாத்து',
    'மாற்றவும்',
  });
  static final _polite = Tokenizer.words(const {
    'అండి',
    'ఉంది',
    'ఉన్నాయి',
    'అన్నీ',
    'అంతా',
    'అది',
    'है',
    'सब',
    'இருக்கு',
    'எல்லாம்',
  });

  static final _new = Tokenizer.words(const {
    'కొత్త', 'new', 'नया', 'नई', 'नये', 'புதிய', 'புது', //
  });

  static bool saysNew(String text) => Tokenizer.tokens(text).any(_new.contains);

  /// Clear yes or clear no, otherwise null.
  static YesNo? yesNo(String text) {
    final tokens = Tokenizer.tokens(text)
        .where((t) => !_polite.contains(t))
        .toList();
    if (tokens.isEmpty) return null;
    if (tokens.every(_yes.contains)) return YesNo.yes;
    if (tokens.every(_no.contains)) return YesNo.no;
    return null;
  }

  /// "కాదు, నడుము ముప్పై" -> "నడుము ముప్పై". Null if it does not start with
  /// a clear no, or nothing follows.
  static String? afterNo(String text) {
    final tokens = Tokenizer.tokens(text);
    var i = 0;
    while (i < tokens.length && _no.contains(tokens[i])) {
      i++;
    }
    return i == 0 || i == tokens.length ? null : tokens.sublist(i).join(' ');
  }

  static final _first = Tokenizer.words(const {
    'మొదటిది',
    'మొదటి',
    'ఫస్ట్',
    'first',
    'ఒకటోది',
    'पहला',
    'पहली',
    'पहले',
    'முதல்',
    'முதலாவது',
    'முதல்ல',
  });
  static final _second = Tokenizer.words(const {
    'రెండోది', 'రెండో', 'రెండవది', 'రెండవ', 'సెకండ్', 'second', //
    'दूसरा', 'दूसरी', 'दूसरे', 'இரண்டாவது', 'ரெண்டாவது', 'இரண்டாம்',
  });

  /// 0 for the first option, 1 for the second, null if unclear.
  static int? firstOrSecond(String text) {
    final t = Tokenizer.tokens(text);
    final a = t.any(_first.contains);
    final b = t.any(_second.contains);
    if (a == b) return null;
    return a ? 0 : 1;
  }

  static final _fillersForDigits = Tokenizer.words(const {
    'నంబర్', 'నెంబర్', 'ఫోన్', 'మొబైల్', 'number', 'phone', 'mobile', //
    'नंबर', 'फोन', 'मोबाइल', 'நம்பர்', 'எண்', 'போன்', 'மொபைல்',
  });

  /// A spoken or typed Indian mobile number as 10 digits, or null.
  static String? mobile(String text) {
    final out = StringBuffer();
    final cleaned = text.replaceAll(RegExp(r'(?<=\d)[-.](?=\d)'), ' ');
    final tokens = Tokenizer.tokens(cleaned);
    var i = 0;
    while (i < tokens.length) {
      final t = tokens[i];
      if (_fillersForDigits.contains(t)) {
        i++;
      } else if (RegExp(r'^\d+$').hasMatch(t)) {
        out.write(t);
        i++;
      } else {
        final w = NumberWords.lookup(t);
        if (w == null || w.eighths != 0) return null;
        switch (w.kind) {
          case NumKind.small:
            out.write(w.value);
            i++;
          case NumKind.ten || NumKind.joined:
            final n = NumberParser.matchAt(tokens, i)!;
            final whole = n.whole;
            if (whole == null) return null;
            out.write(whole);
            i = n.end;
          default:
            return null;
        }
      }
    }
    return normalizeMobile(out.toString());
  }

  /// Accepts 10 digits, or the same with 0, 91 or +91 in front.
  static String? normalizeMobile(String digits) {
    var d = digits.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
    if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
    return RegExp(r'^[6-9]\d{9}$').hasMatch(d) ? d : null;
  }

  static final _moneyFillers = Tokenizer.words(const {
    'రూపాయలు', 'రూపాయిలు', 'రూపాయల', 'రూపాయి', 'రూ', 'rupees', 'rs', //
    'అడ్వాన్స్', 'ధర', 'మొత్తం',
    'रुपये',
    'रुपए',
    'रुपया',
    'रूपये',
    'रु',
    'एडवांस',
    'दाम',
    'ரூபாய்',
    'ரூபா',
    'அட்வான்ஸ்',
    'விலை',
  });

  static int? rupees(String text) => NumberParser.wholeNumber(
    Tokenizer.tokens(text).where((t) => !_moneyFillers.contains(t)).toList(),
  );
}
