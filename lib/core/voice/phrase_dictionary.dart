import 'tokenizer.dart';

/// Exact lookup: spoken phrase -> target. There is no fuzzy matching on
/// purpose; an unknown word is reported so the person can be asked.
class PhraseDictionary {
  PhraseDictionary(Map<String, String> spokenToTarget)
    : _byKey = {
        for (final e in spokenToTarget.entries)
          if (Tokenizer.key(e.key).isNotEmpty) Tokenizer.key(e.key): e.value,
      };

  final Map<String, String> _byKey;

  static const _maxWords = 5;

  String? target(String phrase) => _byKey[Tokenizer.key(phrase)];

  /// Longest phrase starting at [start].
  ({String target, int end})? matchAt(List<String> tokens, int start) {
    final last = (start + _maxWords).clamp(0, tokens.length);
    for (var end = last; end > start; end--) {
      final hit = _byKey[tokens.sublist(start, end).join()];
      if (hit != null) return (target: hit, end: end);
    }
    return null;
  }

  /// [text] with every known phrase written as [write] says. All other words
  /// stay exactly as they are.
  String replaceIn(String text, String Function(String target) write) {
    final words = text.trim().split(RegExp(r'\s+'));
    final tokens = <String>[];
    final from = <int>[];
    for (final (n, word) in words.indexed) {
      for (final token in Tokenizer.tokens(word)) {
        tokens.add(token);
        from.add(n);
      }
    }
    final out = <String>[];
    var i = 0;
    var copied = -1;
    while (i < tokens.length) {
      final hit = matchAt(tokens, i);
      if (hit != null) {
        out.add(write(hit.target));
        i = hit.end;
        continue;
      }
      if (from[i] != copied) out.add(words[from[i]]);
      copied = from[i];
      i++;
    }
    return out.join(' ');
  }

  /// Whether [words] is also the ending of a phrase with another meaning, the
  /// way "పొడవు" ends "చేయి పొడవు". Then a word before it matters.
  bool endsLongerPhrase(List<String> words) {
    final key = words.join();
    final target = _byKey[key];
    return _byKey.entries.any(
      (e) => e.key != key && e.key.endsWith(key) && e.value != target,
    );
  }

  /// Every different target mentioned anywhere in [tokens].
  Set<String> targetsIn(List<String> tokens) {
    final found = <String>{};
    var i = 0;
    while (i < tokens.length) {
      final m = matchAt(tokens, i);
      if (m == null) {
        i++;
      } else {
        found.add(m.target);
        i = m.end;
      }
    }
    return found;
  }
}
