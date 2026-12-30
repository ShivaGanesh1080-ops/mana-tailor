import 'number_parser.dart';
import 'phrase_dictionary.dart';
import 'small_talk.dart';
import 'tokenizer.dart';

/// Something heard that must be asked about again.
sealed class MeasurementIssue {
  const MeasurementIssue();
}

/// The field was named, but the value was missing or not clear.
class UnclearValue extends MeasurementIssue {
  const UnclearValue(this.field, {this.nothingSaid = false});
  final String field;

  /// Only the name was said, with no attempt at a value.
  final bool nothingSaid;
}

/// A clear value next to a word that is not in the dictionary.
class UnknownWord extends MeasurementIssue {
  const UnknownWord(this.word, this.eighths);
  final String word;
  final int? eighths;
}

/// A value with no field name.
class ValueWithoutField extends MeasurementIssue {
  const ValueWithoutField(this.eighths);
  final int? eighths;
}

/// Words that mean nothing to the app.
class UnclearText extends MeasurementIssue {
  const UnclearText(this.text);
  final String text;
}

class MeasurementParse {
  const MeasurementParse(this.values, this.issues);

  /// field code -> eighths of an inch; only values that were completely clear.
  final Map<String, int> values;
  final List<MeasurementIssue> issues;

  bool get isClear => issues.isEmpty && values.isNotEmpty;

  /// Set when the person only named one field ("నడుము") and nothing else.
  String? get onlyFieldNamed {
    if (values.isNotEmpty || issues.length != 1) return null;
    final issue = issues.single;
    return issue is UnclearValue && issue.nothingSaid ? issue.field : null;
  }
}

/// Reads "field value field value …" using only the dictionary and the number
/// grammar. Anything that does not fit exactly becomes an issue.
class MeasurementParser {
  const MeasurementParser(this.dictionary);

  final PhraseDictionary dictionary;

  static final _fillers = Tokenizer.words(const {
    'ఇంచు', 'ఇంచులు', 'ఇంచెస్', 'ఇంచ్', 'ఇంచీలు', 'అంగుళం', 'అంగుళాలు', //
    'inch', 'inches', 'కొలత', 'ఉంది', 'इंच', 'इंचेस', 'है', 'हैं', 'नाप',
    'இன்ச்', 'இஞ்ச்', 'அங்குலம்', 'இருக்கு', 'அளவு',
  });

  /// [expected] is the field the app has just asked about, if any. A number
  /// said alone then belongs to that field.
  MeasurementParse parse(String text, {String? expected}) {
    final tokens = _withoutFillers(SmallTalk.tokens(text, books: [dictionary]));
    final parts = _split(tokens);
    final values = <String, int>{};
    final issues = <MeasurementIssue>[];
    final conflicted = <String>{};

    void read(String field, int? value, {bool nothingSaid = false}) {
      if (conflicted.contains(field)) return;
      final before = values[field];
      if (value == null || value <= 0 || (before != null && before != value)) {
        values.remove(field);
        conflicted.add(field);
        issues.add(UnclearValue(field, nothingSaid: nothingSaid));
      } else {
        values[field] = value;
      }
    }

    if (expected != null && parts.length == 1 && parts.single is _Number) {
      read(expected, (parts.single as _Number).eighths);
      return MeasurementParse(values, issues);
    }

    var i = 0;
    while (i < parts.length) {
      final part = parts[i];
      switch (part) {
        case _Field():
          final end = _endOfClause(parts, i + 1);
          final clause = parts.sublist(i + 1, end);
          final only = clause.length == 1 ? clause.single : null;
          read(
            part.code,
            only is _Number ? only.eighths : null,
            nothingSaid: clause.isEmpty,
          );
          i = end;
        case _Unknown():
          final next = i + 1 < parts.length ? parts[i + 1] : null;
          if (next is _Number) {
            final end = _endOfClause(parts, i + 1);
            issues.add(
              UnknownWord(part.text, end == i + 2 ? next.eighths : null),
            );
            i = end;
          } else {
            issues.add(UnclearText(part.text));
            i++;
          }
        case _Number():
          final end = _endOfClause(parts, i);
          issues.add(ValueWithoutField(end == i + 1 ? part.eighths : null));
          i = end;
      }
    }
    // "28 నడుము 36 చాతీ": the values may be coming before the names, so
    // none of them can be trusted.
    if (issues.any((issue) => issue is ValueWithoutField)) values.clear();
    return MeasurementParse(values, issues);
  }

  /// Where the words belonging to one field stop: at the next known field, or
  /// at an unknown word that has its own number after a number was read.
  int _endOfClause(List<_Part> parts, int start) {
    var sawNumber = false;
    for (var i = start; i < parts.length; i++) {
      final p = parts[i];
      if (p is _Field) return i;
      if (p is _Number) sawNumber = true;
      if (p is _Unknown &&
          sawNumber &&
          i + 1 < parts.length &&
          parts[i + 1] is _Number) {
        return i;
      }
    }
    return parts.length;
  }

  /// Drops words like "inches", but not from inside a taught phrase.
  List<String> _withoutFillers(List<String> tokens) {
    final kept = <String>[];
    var i = 0;
    while (i < tokens.length) {
      final end = dictionary.matchAt(tokens, i)?.end;
      if (end != null) {
        kept.addAll(tokens.sublist(i, end));
        i = end;
      } else {
        if (!_fillers.contains(tokens[i])) kept.add(tokens[i]);
        i++;
      }
    }
    return kept;
  }

  List<_Part> _split(List<String> tokens) {
    final parts = <_Part>[];
    final unknown = <String>[];
    void flush() {
      if (unknown.isNotEmpty) parts.add(_Unknown(unknown.join(' ')));
      unknown.clear();
    }

    var i = 0;
    while (i < tokens.length) {
      final field = dictionary.matchAt(tokens, i);
      if (field != null &&
          unknown.isNotEmpty &&
          dictionary.endsLongerPhrase(tokens.sublist(i, field.end))) {
        // "స్కర్ట్ పొడవు 30" must not become the plain length.
        unknown.addAll(tokens.sublist(i, field.end));
        i = field.end;
        continue;
      }
      if (field != null) {
        flush();
        parts.add(_Field(field.target));
        i = field.end;
        continue;
      }
      final number = NumberParser.matchAt(tokens, i);
      if (number != null) {
        flush();
        parts.add(_Number(number.eighths));
        i = number.end;
        continue;
      }
      unknown.add(tokens[i]);
      i++;
    }
    flush();
    return parts;
  }
}

sealed class _Part {
  const _Part();
}

class _Field extends _Part {
  const _Field(this.code);
  final String code;
}

class _Number extends _Part {
  const _Number(this.eighths);
  final int? eighths;
}

class _Unknown extends _Part {
  const _Unknown(this.text);
  final String text;
}
