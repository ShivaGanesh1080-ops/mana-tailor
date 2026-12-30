import 'number_words.dart';

/// Hindi 0-99 in order. Every one is its own word.
const hindiNumbers = <String>[
  'शून्य', 'एक', 'दो', 'तीन', 'चार', 'पांच', 'छह', 'सात', 'आठ', 'नौ', //
  'दस', 'ग्यारह', 'बारह', 'तेरह', 'चौदह', 'पंद्रह', 'सोलह', 'सत्रह', 'अठारह',
  'उन्नीस', 'बीस', 'इक्कीस', 'बाईस', 'तेईस', 'चौबीस', 'पच्चीस', 'छब्बीस',
  'सत्ताईस', 'अट्ठाईस', 'उनतीस', 'तीस', 'इकतीस', 'बत्तीस', 'तैंतीस', 'चौंतीस',
  'पैंतीस', 'छत्तीस', 'सैंतीस', 'अड़तीस', 'उनतालीस', 'चालीस', 'इकतालीस',
  'बयालीस', 'तैंतालीस', 'चौवालीस', 'पैंतालीस', 'छियालीस', 'सैंतालीस',
  'अड़तालीस', 'उनचास', 'पचास', 'इक्यावन', 'बावन', 'तिरपन', 'चौवन', 'पचपन',
  'छप्पन', 'सत्तावन', 'अट्ठावन', 'उनसठ', 'साठ', 'इकसठ', 'बासठ', 'तिरसठ',
  'चौंसठ', 'पैंसठ', 'छियासठ', 'सड़सठ', 'अड़सठ', 'उनहत्तर', 'सत्तर', 'इकहत्तर',
  'बहत्तर', 'तिहत्तर', 'चौहत्तर', 'पचहत्तर', 'छिहत्तर', 'सतहत्तर', 'अठहत्तर',
  'उनासी', 'अस्सी', 'इक्यासी', 'बयासी', 'तिरासी', 'चौरासी', 'पचासी',
  'छियासी', 'सत्तासी', 'अट्ठासी', 'नवासी', 'नब्बे', 'इक्यानवे', 'बानवे',
  'तिरानवे', 'चौरानवे', 'पचानवे', 'छियानवे', 'सत्तानवे', 'अट्ठानवे',
  'निन्यानवे',
];

const _otherSpellings = <int, List<String>>{
  // The same words with a dot, a joined letter or an ending left out.
  5: ['पाच', 'फाइव'], 27: ['सताईस', 'सत्ताइस'], 33: ['तैतीस'], 34: ['चौतीस'], //
  35: ['पैतीस'], 36: ['छतीस'], 37: ['सैतीस'], 43: ['तैतालीस'],
  45: ['पैतालीस'], 47: ['सैतालीस'], 57: ['सतावन'], 64: ['चौसठ'],
  65: ['पैसठ'], 88: ['अठासी'], 97: ['सतानवे'], 98: ['अठानवे'],
  0: ['ज़ीरो', 'जीरो'], 6: ['छः', 'छ', 'छे', 'छै'], 15: ['पन्द्रह'], //
  18: ['अट्ठारह'], 28: ['अठाईस', 'अठाइस', 'अठ्ठाईस'], 31: ['इकत्तीस'],
  44: ['चवालीस', 'चौंवालीस'], 58: ['अठावन'], 53: ['तिरेपन'],
  1: ['वन'], 2: ['टू'], 3: ['थ्री'], 4: ['फोर'],
  7: ['सेवन'], 8: ['एट'], 9: ['नाइन'], 10: ['टेन'],
};

void addHindiNumbers(void Function(String, NumWord) put) {
  void whole(String word, int n) =>
      put(word, NumWord(n < 10 ? NumKind.small : NumKind.joined, n));
  for (final (n, word) in hindiNumbers.indexed) {
    whole(word, n);
  }
  _otherSpellings.forEach((n, words) {
    for (final w in words) {
      whole(w, n);
    }
  });
  put('सौ', const NumWord(NumKind.hundred, 100));
  for (final w in const ['हज़ार', 'हजारों']) {
    put(w, const NumWord(NumKind.thousand, 1000));
  }
  put('लाख', const NumWord(NumKind.lakh, 100000));

  put('डेढ़', const NumWord(NumKind.joined, 1, 4));
  put('ढाई', const NumWord(NumKind.joined, 2, 4));
  put('अढ़ाई', const NumWord(NumKind.joined, 2, 4));
  for (final w in const ['आधा', 'आधी', 'हाफ']) {
    put(w, const NumWord(NumKind.fraction, 0, 4));
  }
  for (final w in const ['पाव', 'चौथाई']) {
    put(w, const NumWord(NumKind.fraction, 0, 2));
  }
  put('पौन', const NumWord(NumKind.fraction, 0, 6));
  // Said before the number: साढ़े छत्तीस, सवा छत्तीस, पौने छत्तीस.
  put('साढ़े', const NumWord(NumKind.before, 0, 4));
  put('सवा', const NumWord(NumKind.before, 1, 2));
  put('पौने', const NumWord(NumKind.before, 0, -2));
}
