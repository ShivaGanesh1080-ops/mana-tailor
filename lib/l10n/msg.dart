import 'lang.dart';

/// One piece of text in every language of the app.
class Msg {
  const Msg(this.te, this.en, this.hi, this.ta);

  /// The same text in all languages (numbers, names).
  const Msg.same(String text) : te = text, en = text, hi = text, ta = text;

  final String te;
  final String en;
  final String hi;
  final String ta;

  String of(Lang lang) => switch (lang) {
    Lang.te => te,
    Lang.hi => hi,
    Lang.ta => ta,
    Lang.en => en,
  };

  /// Builds a message from a function of the language.
  static Msg build(String Function(Lang lang) text) =>
      Msg(text(Lang.te), text(Lang.en), text(Lang.hi), text(Lang.ta));

  @override
  bool operator ==(Object other) =>
      other is Msg &&
      other.te == te &&
      other.en == en &&
      other.hi == hi &&
      other.ta == ta;
  @override
  int get hashCode => Object.hash(te, en, hi, ta);
}
