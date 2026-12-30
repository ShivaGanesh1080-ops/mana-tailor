import 'date_parser.dart';
import 'number_parser.dart';
import 'phrase_dictionary.dart';
import 'tokenizer.dart';

/// Makes everyday talk readable for the parsers. People do not say "నడుము 28
/// చాతీ 36" but "నడుము ఏమో 28 పెట్టు, చాతీ వచ్చేసి 36, కాదు 37". Words with no
/// meaning for the shop are taken out, endings are taken off known words, and
/// a correction replaces what it corrects.
///
/// It never turns one unknown word into another: a word that is neither known
/// nor plain talk stays, so the person is still asked about it.
abstract final class SmallTalk {
  /// No meaning for an order, wherever they are said.
  static final _idle = Tokenizer.words(const {
    // Joining words and "you know"
    'ఏమో', 'వచ్చేసి', 'వచ్చేసరికి', 'అయితే', 'అంటే', 'మరి', 'ఇంక', 'ఇంకా', //
    'ఇది', 'ఇవి', 'అవి', 'అలా', 'ఇలా', 'అని', 'అంట', 'అంటా', 'అట', 'కదా',
    'కానీ', 'కాని', 'చూడు', 'చూడండి', 'ఏంటంటే', 'ఏమిటంటే', 'అన్నమాట', 'ఆ',
    'సుమారు',
    'సుమారుగా',
    'దగ్గర',
    'దగ్గరికి',
    'మీద',
    'ఒకసారి',
    'మళ్ళీ',
    'మళ్లీ',
    'అమ్మా',
    'అన్నా',
    'అక్కా',
    'అయ్యా',
    'వచ్చే', 'కొత్తగా', 'మిగతాది', 'మిగతావి',
    'హలో',
    'హాయ్',
    'నమస్తే',
    'నమస్కారం',
    'ఓకే',
    'సరే',
    'ప్లీజ్',
    'కూడా',
    'అండి',
    // Write it down
    'రాసుకో', 'రాసుకోండి', 'రాయి', 'రాయ్', 'రాయండి', 'రాసెయ్', 'రాసేయ్',
    'రాసేయండి', 'పెట్టు', 'పెట్టుకో', 'పెట్టండి', 'పెట్టుకోండి', 'పెట్టెయ్',
    'పెట్టేయ్', 'ఉంచు', 'వెయ్యి', 'వేసుకో', 'నోట్', 'చేసుకో', 'తీసుకో',
    'తీసుకోండి',
    'తీసుకున్నాం',
    'తీసుకున్నాను',
    'చెప్పు',
    'చెప్తాను',
    'చెబుతాను',
    // To stitch, to want
    'కుట్టాలి', 'కుట్టించాలి', 'కుట్టి', 'కుట్టమంది', 'కుట్టమన్నారు',
    'కుట్టమన్నది', 'కుట్టించుకోవాలి', 'కుట్టడానికి', 'కుట్టించడానికి', 'కావాలి',
    'కావాలంట', 'కావాలట', 'కావాలన్నారు', 'కావాలంది', 'చేయాలి', 'చెయ్యాలి',
    'ఉండాలి', 'ఉంది', 'ఉన్నాయి', 'ఉన్న', 'ఉండే', 'ఉంటుంది',
    // Who came and gave
    'వచ్చారు', 'వచ్చింది', 'వచ్చాడు', 'వచ్చి', 'వచ్చిన', 'ఇచ్చారు', 'ఇచ్చింది',
    'ఇచ్చాడు',
    'ఇచ్చి',
    'ఇచ్చిన',
    'చెప్పారు',
    'చెప్పింది',
    'చెప్పాడు',
    'అడిగారు',
    'అడిగింది', 'మాట్లాడాను', 'మాట్లాడాం', 'మాట్లాడుకున్నాం', 'అనుకున్నాం',
    'మా', 'మన', 'నా', 'వీళ్ళ', 'వీళ్ల', 'ఇంటి', 'ఇంట్లో', 'పక్కన', 'పక్కింటి',
    'ఎదురింటి', 'ఆవిడ', 'ఒకావిడ', 'ఆమె', 'ఆయన', 'మేడం', 'మేడమ్', 'మనిషి',
    'ఊరి', 'ఊరు',
    // English
    'i', 'we', 'want', 'wants', 'need', 'needs', 'to', 'take', 'write', 'down',
    'is', 'are', 'was', 'be', 'and', 'please', 'make', 'stitch', 'stitched',
    'she', 'he', 'her', 'his', 'me', 'my', 'our', 'with', 'of', 'at', 'around',
    'about', 'give', 'gave', 'given', 'paid', 'has', 'have', 'came', 'come',
    'will', 'it', 'its', 'that', 'this', 'then', 'also', 'lady', 'madam',
    'called', 'named', 'hello', 'hi', 'hey', 'ok', 'okay', 'so', 'put', 'keep',
    'should',
    'deliver',
    'add',
    'note',
    'there',
    'their',
    'would',
    'like',
    'get',
    'by',
    // Hindi
    'सिलना', 'सिलवाना', 'सिलाना', 'सिलनी', 'चाहिए', 'दिया', 'दी', 'दिए', 'लिखो',
    'लिख', 'लिखिए', 'लिखना', 'लो', 'हैं', 'है', 'था', 'थी', 'आई', 'आए', 'आया',
    'हैलो', 'नमस्ते', 'मतलब', 'और', 'तो', 'फिर', 'भी', 'रखो', 'रखना', 'मेरे',
    'हमारे', 'हमारी', 'पड़ोस', 'वाली', 'वाले', 'मैडम', 'औरत', 'बनाना', 'बनाओ',
    'करना', 'ओके', 'अच्छा',
    // Tamil
    'தைக்கணும்', 'தைக்க', 'தைக்கவேண்டும்', 'வேணும்', 'வேண்டும்', 'வேணுமாம்',
    'கொடுத்தாங்க', 'கொடுத்தார்', 'வந்தாங்க', 'வந்தார்', 'வந்திருக்காங்க',
    'எழுது', 'எழுதிக்கோ', 'எழுதுங்க', 'அப்புறம்', 'அப்பறம்', 'வந்து', 'அது',
    'இது', 'எங்க', 'நம்ம', 'பக்கத்து', 'வை', 'போடு', 'ஓகே', 'சரி', 'மேடம்',
    'மற்றும்', 'ஆனா', 'இருக்கு', 'என்று', 'னு',
  });

  /// Verb endings: "… must", "… came", "… said", "please …".
  static final _verb = RegExp(
    r'(ాలి|ాలంట|ాలట|ాలన్నారు|చ్చారు|న్నారు|ట్టారు|శారు|సారు|ళ్ళారు|ళ్లారు|ళ్ళింది|ళ్లింది|తానంది|తామంది|ప్పారు|చ్చింది|'
    r'న్నది|ప్పింది|సింది|ట్టింది|మంది|చ్చాడు|న్నాడు|తాను|తాం|తారు|తుంది|న్నాను|న్నాం|'
    r'ుకో|ుకోండి|ేయండి|య్యండి|ట్టండి|ేసెయ్|ేసేయ్)$',
  );
  static final _notVerbs = Tokenizer.words(const {
    'వైశాలి', 'రూపాలి', 'దీపాలి', 'సోనాలి', 'మిథాలి', 'గీతాలి', 'బృందాలి', //
  });

  /// "a", before a garment, a person or an exact number.
  static final _one = Tokenizer.words(const {
    'ఒక', 'ఓ', 'one', 'एक', 'ஒரு', //
  });

  static final _notThat = Tokenizer.words(const {
    'కాదు', 'కాదండి', 'కాదుకాదు', 'సారీ', 'తప్పు', 'sorry', 'no', 'नहीं', //
    'नही', 'सॉरी', 'இல்லை', 'இல்ல', 'சாரி',
  });

  /// Endings of Telugu and Tamil words: to, of, in, with, more than one.
  static const _endings = [
    'లకి', 'లకు', 'లను', 'లని', 'కి', 'కు', 'ని', 'ను', 'లో', 'తో', 'కే', //
    'గా', 'లు', 'ులు', 'ుకి', 'ుకు', 'ది', 'వి', 'దే', 'க்கு', 'ஐ',
    'ுக்கு', 'கள்', 'ுகள்', 'ில்',
  ];

  /// Telugu and Hindi as an English recogniser writes them.
  static final _latin = {
    for (final MapEntry(:key, :value) in const {
      'నడుము': 'nadumu nadum nadumuu nadamu', //
      'చాతీ': 'chathi chati chaathi chaati chaathee chathee',
      'పొడవు': 'podavu podugu podavuu',
      'భుజం': 'bhujam bujam bhujalu',
      'సీటు': 'seetu situ',
      'చంక': 'chanka',
      'చేయి': 'cheyi cheyyi chethi',
      'చుట్టు': 'chuttu',
      'మెడ': 'meda',
      'ముందు': 'mundu',
      'వెనుక': 'venuka venaka',
      'గారు': 'garu gaaru',
      'గారి': 'gari gaari',
      'వాళ్ళ': 'valla vaalla',
      'రేపు': 'repu',
      'ఎల్లుండి': 'ellundi',
      'ఇవ్వాలి': 'ivvali ivvaali',
      'కావాలి': 'kavali kaavali',
      'కుట్టాలి': 'kuttali kuttaali',
      'ధర': 'dhara',
      'రూపాయలు': 'rupayalu rupaayalu',
      'రవిక': 'ravika',
      'కాదు': 'kadu kaadu',
      'कमर': 'kamar',
      'सीना': 'seena',
      'लंबाई': 'lambai lambaai',
      'कंधा': 'kandha',
      'कल': 'kal',
      'परसों': 'parso parson',
    }.entries)
      for (final w in value.split(' '))
        if (w.isNotEmpty) w: Tokenizer.normalize(key),
  };
  static final _latinWord = RegExp(r'^[a-z]+$');

  static bool isIdle(String token) => _idle.contains(token);

  /// Cleans [t] in place. [from] is changed along with it. Returns the places
  /// in the new list after which something was taken out: a name ends there.
  ///
  /// [books] hold the words that must stay, and [keep] says so for others.
  /// With [nameFirst] the first word may be a name and is not judged by its
  /// ending.
  static Set<int> clean(
    List<String> t,
    List<int> from, {
    required List<PhraseDictionary> books,
    bool Function(String word)? keep,
    DateParser? dates,
    bool nameFirst = false,
  }) {
    bool known(String w) =>
        books.any((b) => b.target(w) != null) ||
        NumberParser.isNumberStart([w], 0) ||
        (keep?.call(w) ?? false);
    for (var i = 0; i < t.length; i++) {
      t[i] = _plain(t[i], known);
    }
    _correct(t, from, (i) {
      final n = NumberParser.matchAt(t, i);
      return n?.end;
    }, books);
    if (dates != null) {
      _correct(t, from, (i) => dates.matchAt(t, i)?.end, const []);
    }

    // The end of something known that starts at i.
    int? span(int i) {
      int? end;
      for (final b in books) {
        final e = b.matchAt(t, i)?.end;
        if (e != null && e > (end ?? 0)) end = e;
      }
      return end ??
          dates?.matchAt(t, i)?.end ??
          (_one.contains(t[i]) ? null : NumberParser.matchAt(t, i)?.end);
    }

    final words = <String>[];
    final places = <int>[];
    final breaks = <int>{};
    var i = 0;
    while (i < t.length) {
      final end = span(i);
      if (end != null) {
        words.addAll(t.sublist(i, end));
        places.addAll(from.sublist(i, end));
        i = end;
        continue;
      }
      final w = t[i];
      final idle =
          !(keep?.call(w) ?? false) && isIdle(w) ||
          !(nameFirst && words.isEmpty) &&
              w.length > 4 &&
              _verb.hasMatch(w) &&
              !(keep?.call(w) ?? false) &&
              !_notVerbs.contains(w) ||
          _one.contains(w) && _onlyMeansA(t, i, books);
      if (idle) {
        if (words.isNotEmpty) breaks.add(words.length - 1);
      } else {
        words.add(w);
        places.add(from[i]);
      }
      i++;
    }
    t
      ..clear()
      ..addAll(words);
    from
      ..clear()
      ..addAll(places);
    return breaks;
  }

  /// [text] with the talk taken out, for a short answer.
  static List<String> tokens(
    String text, {
    List<PhraseDictionary> books = const [],
  }) {
    final t = Tokenizer.tokens(text);
    clean(t, [for (var i = 0; i < t.length; i++) i], books: books);
    return t;
  }

  /// "ఒక బ్లౌజ్", "ఒక 28", "ఒక ఆవిడ", but not "ఒక వంద" or "एक बटा आठ".
  static bool _onlyMeansA(List<String> t, int i, List<PhraseDictionary> books) {
    if (i + 1 >= t.length) return false;
    final next = t[i + 1];
    if (isIdle(next) || books.any((b) => b.matchAt(t, i + 1) != null)) {
      return true;
    }
    final together = NumberParser.matchAt(t, i);
    final after = NumberParser.matchAt(t, i + 1);
    return after != null && (together == null || together.end == i + 1);
  }

  /// The known word inside [w], or [w] itself.
  static String _plain(String w, bool Function(String) known) {
    if (known(w)) return w;
    if (_latinWord.hasMatch(w)) return _latin[w] ?? w;
    for (final ending in _endings) {
      if (!w.endsWith(ending) || w.length - ending.length < 2) continue;
      final stem = w.substring(0, w.length - ending.length);
      // బ్లౌజులు: the word itself ends without a vowel, బ్లౌజ్.
      for (final s in [stem, '$stem\u0C4D', '$stem\u0C41', '$stem\u0BCD']) {
        if (known(s)) return s;
      }
    }
    return w;
  }

  /// "28 కాదు 30" is 30, "రేపు కాదు ఎల్లుండి" is the day after tomorrow.
  static void _correct(
    List<String> t,
    List<int> from,
    int? Function(int start) read,
    List<PhraseDictionary> books,
  ) {
    var n = 1;
    while (n < t.length) {
      if (!_notThat.contains(t[n])) {
        n++;
        continue;
      }
      int? start;
      for (var s = (n - 8).clamp(0, n); s < n && start == null; s++) {
        if (read(s) == n) start = s;
      }
      var next = n + 1;
      while (next < t.length &&
          (_notThat.contains(t[next]) || isIdle(t[next]))) {
        next++;
      }
      if (start == null || next >= t.length) {
        n++;
        continue;
      }
      // "నడుము 28 కాదు నడుము 30": the same name again.
      for (final b in books) {
        final again = b.matchAt(t, next);
        if (again == null) continue;
        for (var s = (start - 5).clamp(0, start); s < start; s++) {
          final before = b.matchAt(t, s);
          if (before?.end == start && before!.target == again.target) {
            next = again.end;
            break;
          }
        }
        break;
      }
      if (read(next) == null) {
        n++;
        continue;
      }
      t.removeRange(start, next);
      from.removeRange(start, next);
      n = start + 1;
    }
  }
}
