import 'tokenizer.dart';

/// How a name sounds, written the same way for every script, so that లక్ష్మి,
/// लक्ष्मी and Lakshmi are found by any of them. Only used to look for
/// people, never to decide that two of them are the same.
abstract final class NameSound {
  static const _consonants = {
    0x15: 'k', 0x16: 'k', 0x17: 'g', 0x18: 'g', 0x19: 'n', 0x1A: 'c', //
    0x1B: 'c', 0x1C: 'j', 0x1D: 'j', 0x1E: 'n', 0x1F: 't', 0x20: 't',
    0x21: 'd', 0x22: 'd', 0x23: 'n', 0x24: 't', 0x25: 't', 0x26: 'd',
    0x27: 'd', 0x28: 'n', 0x29: 'n', 0x2A: 'p', 0x2B: 'p', 0x2C: 'b',
    0x2D: 'b', 0x2E: 'm', 0x2F: 'y', 0x30: 'r', 0x31: 'r', 0x32: 'l',
    0x33: 'l', 0x34: 'l', 0x35: 'v', 0x36: 's', 0x37: 's', 0x38: 's',
    0x39: 'h',
  };
  static const _vowels = {
    0x05: 'a', 0x06: 'a', 0x07: 'i', 0x08: 'i', 0x09: 'u', 0x0A: 'u', //
    0x0B: 'ru', 0x0E: 'e', 0x0F: 'e', 0x10: 'e', 0x12: 'o', 0x13: 'o',
    0x14: 'o', 0x3E: 'a', 0x3F: 'i', 0x40: 'i', 0x41: 'u', 0x42: 'u',
    0x43: 'ru', 0x46: 'e', 0x47: 'e', 0x48: 'e', 0x4A: 'o', 0x4B: 'o',
    0x4C: 'o',
  };

  static String of(String name) {
    final out = StringBuffer();
    for (final word in Tokenizer.tokens(name)) {
      out.write(_word(word));
    }
    return out
        .toString()
        .replaceAll('aa', 'a')
        .replaceAll(RegExp('ee|ii'), 'i')
        .replaceAll(RegExp('oo|uu'), 'u')
        .replaceAll(RegExp('ai|ay(?=[^aeiou]|\$)'), 'e')
        .replaceAll(RegExp('au|ou|ow'), 'o')
        .replaceAll('x', 'ks')
        .replaceAll('ch', 'c')
        .replaceAllMapped(RegExp('(?<=[bcdgjklmnprstv])h'), (_) => '')
        .replaceAll(RegExp('c(?=[^aeiouy]|\$)'), 'k')
        .replaceAll('tcu', 'ks') // லட்சுமி
        .replaceAll('w', 'v')
        .replaceAll('f', 'p')
        .replaceAll('z', 'j')
        .replaceAll('q', 'k')
        .replaceAll(RegExp('n(?=[pb])'), 'm')
        .replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
  }

  static String _word(String word) {
    final out = StringBuffer();
    var open = false; // a consonant whose own "a" was not written yet
    var hindi = false;
    for (final rune in word.runes) {
      final block = rune & ~0x7F;
      final sign = switch (block) {
        0x0900 || 0x0C00 || 0x0B80 => rune & 0x7F,
        _ => null,
      };
      if (sign == null) {
        out.writeCharCode(rune);
        continue;
      }
      hindi = block == 0x0900;
      if (sign == 0x4D) {
        open = false;
      } else if (_consonants[sign] case final c?) {
        if (open) out.write('a');
        out.write(c);
        open = true;
      } else if (_vowels[sign] case final v?) {
        if (open && sign < 0x3E) out.write('a');
        out.write(v);
        open = false;
      } else if (sign == 0x02) {
        if (open) out.write('a');
        out.write('n');
        open = false;
      }
    }
    // राम ends without the "a".
    if (open && !hindi) out.write('a');
    return out.toString();
  }

  static final _endings = Tokenizer.words(const {
    'కి', 'కు', 'ది', 'ని', 'వి', 'గారు', 'గారి', 'గారిది', 'గారికి', //
    'గారివి', 'వాళ్ళ', 'వాళ్ల', 'వాళ్ళది', 'వాళ్లది', 'వాళ్ళకి', 's',
    'க்கு', 'ஓட', 'வின்', 'யின்',
  });

  /// Whether all of [name] is said somewhere in [said]: 2 for the whole name,
  /// 1 for one word of it, 0 for neither.
  static int match(List<String> said, String name) {
    final words = Tokenizer.tokens(name);
    if (words.isEmpty) return 0;
    final sounds = <String>{};
    for (var i = 0; i < said.length; i++) {
      for (var end = i + 1; end <= said.length && end <= i + 4; end++) {
        final phrase = said.sublist(i, end);
        sounds.add(of(phrase.join(' ')));
        final last = phrase.last;
        for (final e in _endings) {
          if (last.length > e.length + 1 && last.endsWith(e)) {
            phrase[phrase.length - 1] = last.substring(
              0,
              last.length - e.length,
            );
            sounds.add(of(phrase.join(' ')));
            phrase[phrase.length - 1] = last;
          }
        }
      }
    }
    if (sounds.contains(of(name))) return 2;
    return words.any((w) => w.length > 2 && sounds.contains(of(w))) ? 1 : 0;
  }
}
