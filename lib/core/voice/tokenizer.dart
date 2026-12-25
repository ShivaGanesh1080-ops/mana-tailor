import '../../l10n/lang.dart';

/// Cleans recognised speech and splits it into words. This only tidies up the
/// writing (spacing, digits, invisible joiners); it never changes a word into
/// a different word.
abstract final class Tokenizer {
  static const _vulgar = {
    '½': ' 1/2', '¼': ' 1/4', '¾': ' 3/4', //
    '⅛': ' 1/8', '⅜': ' 3/8', '⅝': ' 5/8', '⅞': ' 7/8',
  };

  /// Hindi letters with a built-in dot -> the letter without it.
  static const _nukta = {
    0x0958: 0x0915, 0x0959: 0x0916, 0x095A: 0x0917, 0x095B: 0x091C, //
    0x095C: 0x0921, 0x095D: 0x0922, 0x095E: 0x092B, 0x095F: 0x092F,
  };

  static final _thousands = RegExp(
    r'(?<![\d,])\d{1,3}(?:,\d{2})*,\d{3}(?![\d,])',
  );
  static final _loosePart = RegExp(r'(\d)\s*/\s*(\d)'); // "1 / 8"
  static final _token = RegExp(
    r'\d+(?:[./\-]\d+)+|\d+|[\u0C00-\u0C65\u0C70-\u0C7F]+|'
    r'[\u0900-\u0963\u0970-\u097F]+|[\u0B80-\u0BE5]+|[a-z]+',
  );

  static String normalize(String input) {
    final out = StringBuffer();
    for (final rune in input.toLowerCase().runes) {
      if (rune >= 0x0C66 && rune <= 0x0C6F) {
        out.write(rune - 0x0C66); // Telugu digits
      } else if (rune >= 0x0966 && rune <= 0x096F) {
        out.write(rune - 0x0966); // Hindi digits
      } else if (rune >= 0x0BE6 && rune <= 0x0BEF) {
        out.write(rune - 0x0BE6); // Tamil digits
      } else if (_nukta[rune] case final base?) {
        out.writeCharCode(base);
      } else if (rune == 0x093C) {
        continue; // the Hindi dot below, often left out: साढ़े, साढे
      } else if (rune == 0x0901) {
        out.writeCharCode(0x0902); // पाँच, पांच
      } else if (rune == 0x200B ||
          rune == 0x200C ||
          rune == 0x200D ||
          rune == 0xFEFF) {
        continue; // invisible joiners
      } else if (rune == 0x2013 || rune == 0x2014 || rune == 0x2212) {
        out.write('-');
      } else if (rune == 0x2044) {
        out.write('/');
      } else {
        final ch = String.fromCharCode(rune);
        out.write(_vulgar[ch] ?? ch);
      }
    }
    return out
        .toString()
        // Two ways of encoding the same vowel sign.
        .replaceAll('\u0C46\u0C56', '\u0C48')
        .replaceAll('\u0BC6\u0BBE', '\u0BCA')
        .replaceAll('\u0BC7\u0BBE', '\u0BCB')
        .replaceAllMapped(_thousands, (m) => m[0]!.replaceAll(',', ''))
        .replaceAllMapped(_loosePart, (m) => '${m[1]}/${m[2]}')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static List<String> tokens(String input) =>
      _token.allMatches(normalize(input)).map((m) => m[0]!).toList();

  static final _scripts = {
    Lang.te: RegExp('[\\u0C00-\\u0C7F]'),
    Lang.hi: RegExp('[\\u0900-\\u097F]'),
    Lang.ta: RegExp('[\\u0B80-\\u0BFF]'),
  };

  /// False if [text] is written in the script of another language. English
  /// letters belong everywhere.
  static bool suits(Lang lang, String text) =>
      !_scripts.entries.any((e) => e.key != lang && e.value.hasMatch(text));

  /// A fixed word list, written the way [tokens] writes words.
  static Set<String> words(Iterable<String> list) =>
      list.map(normalize).toSet();

  /// Comparison key for a phrase: the same words with or without spaces
  /// ("ముందు మెడ" and "ముందుమెడ") give the same key.
  static String key(String phrase) => tokens(phrase).join();
}
