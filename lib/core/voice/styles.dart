import '../../l10n/lang.dart';
import '../../l10n/msg.dart';
import 'phrase_dictionary.dart';
import 'tokenizer.dart';

typedef SeedStyle = ({
  String code,
  Msg name,
  List<String> words,
  String? neck,
  String? sleeve,
});

/// Styles in common use, so they are recognised from the first day and can be
/// shown in all four languages.
///
/// UNVERIFIED starter list. A style that is not here is kept exactly as it was
/// said and is known from then on.
const List<SeedStyle> seedStyles = [
  (
    code: 'round_neck',
    name: Msg('రౌండ్ నెక్', 'Round neck', 'राउंड नेक', 'ரவுண்ட் நெக்'),
    words: [
      'గుండ్రటి మెడ',
      'గుండ్రని మెడ',
      'రౌండు నెక్',
      'राउन्ड नेक',
      'गोल गला',
      'வட்ட கழுத்து',
      'ரவுண்டு நெக்',
    ],
    neck: 'round',
    sleeve: null,
  ),
  (
    code: 'boat_neck',
    name: Msg('బోట్ నెక్', 'Boat neck', 'बोट नेक', 'போட் நெக்'),
    words: ['బోటు నెక్', 'படகு கழுத்து'],
    neck: 'boat',
    sleeve: null,
  ),
  (
    code: 'v_neck',
    name: Msg('వి నెక్', 'V neck', 'वी नेक', 'வி நெக்'),
    words: ['వీ నెక్', 'v నెక్', 'v नेक', 'v நெக்', 've neck', 'we neck'],
    neck: 'v',
    sleeve: null,
  ),
  (
    code: 'square_neck',
    name: Msg('స్క్వేర్ నెక్', 'Square neck', 'स्क्वेयर नेक', 'ஸ்கொயர் நெக்'),
    words: ['చదరపు మెడ', 'चौकोर गला', 'சதுர கழுத்து', 'ஸ்கொயர் நெக்'],
    neck: 'square',
    sleeve: null,
  ),
  (
    code: 'deep_neck',
    name: Msg('డీప్ నెక్', 'Deep neck', 'डीप नेक', 'டீப் நெக்'),
    words: ['డీప్‌నెక్', 'गहरा गला'],
    neck: 'deep',
    sleeve: null,
  ),
  (
    code: 'heart_neck',
    name: Msg('హార్ట్ నెక్', 'Heart neck', 'हार्ट नेक', 'ஹார்ட் நெக்'),
    words: ['స్వీట్ హార్ట్ నెక్', 'sweetheart neck', 'स्वीटहार्ट नेक'],
    neck: 'heart',
    sleeve: null,
  ),
  (
    code: 'pot_neck',
    name: Msg('పాట్ నెక్', 'Pot neck', 'मटका गला', 'பாட் நெக்'),
    words: ['కుండ మెడ', 'पॉट नेक', 'பானை கழுத்து', 'matka neck'],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'high_neck',
    name: Msg('హై నెక్', 'High neck', 'हाई नेक', 'ஹை நெக்'),
    words: ['హైనెక్'],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'collar_neck',
    name: Msg('కాలర్ నెక్', 'Collar neck', 'कॉलर नेक', 'காலர் நெக்'),
    words: ['కాలర్', 'collar', 'कॉलर', 'காலர்'],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'princess_cut',
    name: Msg('ప్రిన్సెస్ కట్', 'Princess cut', 'प्रिंसेस कट', 'பிரின்சஸ் கட்'),
    words: [
      'ప్రిన్సిస్ కట్',
      'ప్రిన్సెస్',
      'princess',
      'प्रिंसेस',
      'பிரின்சஸ்',
      'பிரின்ஸஸ் கட்',
    ],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'katori',
    name: Msg('కటోరి', 'Katori', 'कटोरी', 'கட்டோரி'),
    words: ['కటోరీ', 'కటోరి కట్', 'katori cut', 'कटोरी कट', 'கடோரி'],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'lining',
    name: Msg('లైనింగ్', 'Lining', 'लाइनिंग', 'லைனிங்'),
    words: ['అస్తరు', 'అస్తర్', 'अस्तर', 'लाईनिंग'],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'padded',
    name: Msg('ప్యాడెడ్', 'Padded', 'पैडेड', 'பேடட்'),
    words: ['ప్యాడ్', 'ప్యాడ్స్', 'pads', 'पैड', 'பேட்'],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'back_open',
    name: Msg('బ్యాక్ ఓపెన్', 'Back open', 'बैक ओपन', 'பேக் ஓபன்'),
    words: ['వెనుక ఓపెన్', 'பின் ஓபன்'],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'front_open',
    name: Msg('ఫ్రంట్ ఓపెన్', 'Front open', 'फ्रंट ओपन', 'பிரண்ட் ஓபன்'),
    words: ['ముందు ఓపెన్', 'முன் ஓபன்'],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'sleeveless',
    name: Msg('స్లీవ్‌లెస్', 'Sleeveless', 'स्लीवलेस', 'ஸ்லீவ்லெஸ்'),
    words: ['చేతులు లేని', 'बिना बाजू', 'கை இல்லாத'],
    neck: null,
    sleeve: 'none',
  ),
  (
    code: 'puff_sleeve',
    name: Msg('పఫ్ స్లీవ్', 'Puff sleeve', 'पफ स्लीव', 'பஃப் ஸ்லீவ்'),
    words: [
      'పఫ్ హ్యాండ్స్',
      'బుట్ట చేతులు',
      'బుట్ట చేతుల',
      'puff sleeves',
      'puff hands',
      'पफ बाजू',
      'பஃப் கை',
      'பப் ஸ்லீவ்',
    ],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'elbow_sleeve',
    name: Msg('ఎల్బో హ్యాండ్స్', 'Elbow sleeve', 'एल्बो स्लीव', 'எல்போ ஸ்லீவ்'),
    words: ['ఎల్బో స్లీవ్', 'మోచేతి చేతులు', 'elbow hands', 'elbow sleeves'],
    neck: null,
    sleeve: 'elbow',
  ),
  (
    code: 'full_sleeve',
    name: Msg('ఫుల్ హ్యాండ్స్', 'Full sleeve', 'फुल स्लीव', 'ஃபுல் ஸ்லீவ்'),
    words: [
      'ఫుల్ స్లీవ్',
      'పొడవు చేతులు',
      'full hands',
      'full sleeves',
      'फुल बाजू',
      'முழு கை',
      'புல் ஸ்லீவ்',
    ],
    neck: null,
    sleeve: 'full',
  ),
  (
    code: 'maggam_work',
    name: Msg('మగ్గం వర్క్', 'Maggam work', 'आरी वर्क', 'ஆரி ஒர்க்'),
    words: [
      'మగ్గం',
      'ఆరీ వర్క్',
      'ఆరి వర్క్',
      'aari work',
      'ari work',
      'मग्गम वर्क',
      'ஆரி வேலை',
      'மக்கம் ஒர்க்',
    ],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'embroidery',
    name: Msg('ఎంబ్రాయిడరీ', 'Embroidery', 'कढ़ाई', 'எம்பிராய்டரி'),
    words: [
      'ఎంబ్రాయిడరి',
      'కంప్యూటర్ వర్క్',
      'computer work',
      'एम्ब्रॉयडरी',
      'பூ வேலை',
    ],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'piping',
    name: Msg('పైపింగ్', 'Piping', 'पाइपिंग', 'பைப்பிங்'),
    words: [],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'plain',
    name: Msg('ప్లెయిన్', 'Plain', 'प्लेन', 'பிளைன்'),
    words: ['సింపుల్', 'సాదా', 'simple', 'सादा', 'सिंपल', 'சிம்பிள்', 'சாதா'],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'anarkali',
    name: Msg('అనార్కలి', 'Anarkali', 'अनारकली', 'அனார்கலி'),
    words: ['అనార్కలీ'],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'umbrella_cut',
    name: Msg(
      'అంబ్రెల్లా కట్',
      'Umbrella cut',
      'अम्ब्रेला कट',
      'அம்பிரெல்லா கட்',
    ),
    words: ['గొడుగు కట్', 'अंब्रेला कट', 'குடை கட்'],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'patiala',
    name: Msg('పటియాలా', 'Patiala', 'पटियाला', 'பட்டியாலா'),
    words: ['పటియాల'],
    neck: null,
    sleeve: null,
  ),
  (
    code: 'straight_cut',
    name: Msg('స్ట్రెయిట్ కట్', 'Straight cut', 'स्ट्रेट कट', 'ஸ்ட்ரெய்ட் கட்'),
    words: ['స్ట్రెయిట్'],
    neck: null,
    sleeve: null,
  ),
];

/// The styles this shop knows: the common ones, those already used on orders,
/// and words a person said mean one of them.
class StyleBook {
  StyleBook({
    Map<String, String> learned = const {},
    Iterable<String> used = const [],
  }) : words = PhraseDictionary({
         for (final u in used) u: u,
         ..._seedWords,
         ...learned,
       });

  static final _seedWords = {
    for (final s in seedStyles)
      for (final w in [for (final l in Lang.values) s.name.of(l), ...s.words])
        w: s.code,
  };
  static final _seeds = PhraseDictionary(_seedWords);
  static final _byCode = {for (final s in seedStyles) s.code: s};

  /// Spoken phrase -> code of a common style, or the text of the shop's own.
  final PhraseDictionary words;

  /// The common styles in [text] written in [lang]; all other words stay
  /// exactly as they were said.
  static String show(String text, Lang lang) => _write(text, lang, _seeds);

  /// The name of a style by its code, or the shop's own text.
  static Msg nameOf(String target) => _byCode[target]?.name ?? Msg.same(target);

  /// Like [show], and words that were corrected before are corrected again.
  String tidy(String text, Lang lang) => _write(text, lang, words);

  static String _write(String text, Lang lang, PhraseDictionary words) =>
      words.replaceIn(text, (t) => _byCode[t]?.name.of(lang) ?? t);

  /// The same for one style however it is written: any language, any order of
  /// its parts.
  String key(String? text) {
    // Learned words first, then the parts one by one.
    final tokens = Tokenizer.tokens(tidy(text ?? '', Lang.te));
    final parts = <String>{};
    var i = 0;
    while (i < tokens.length) {
      final hit = _seeds.matchAt(tokens, i);
      parts.add(hit?.target ?? tokens[i]);
      i = hit?.end ?? i + 1;
    }
    return (parts.toList()..sort()).join('+');
  }

  /// Every word of [text] belongs to a known style.
  bool knows(String text) {
    final tokens = Tokenizer.tokens(text);
    var i = 0;
    while (i < tokens.length) {
      final hit = words.matchAt(tokens, i);
      if (hit == null) return false;
      i = hit.end;
    }
    return tokens.isNotEmpty;
  }

  /// Shapes for the drawing that follow from the style's name.
  static ({String? neck, String? sleeve}) shapes(String? text) {
    String? neck, sleeve;
    for (final code in _seeds.targetsIn(Tokenizer.tokens(text ?? ''))) {
      neck ??= _byCode[code]!.neck;
      sleeve ??= _byCode[code]!.sleeve;
    }
    return (neck: neck, sleeve: sleeve);
  }

  /// "రౌండ్ నెక్ బ్లౌజ్" in every language.
  static Msg title(String? style, Msg garment) => style == null || style.isEmpty
      ? garment
      : Msg.build((l) {
          final name = garment.of(l);
          return '${show(style, l)} '
              '${l == Lang.en ? name.toLowerCase() : name}';
        });
}
