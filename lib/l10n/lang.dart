/// Languages of the screen and the voice. Telugu is the default.
enum Lang {
  te('te-IN', 'తెలుగు'),
  hi('hi-IN', 'हिन्दी'),
  ta('ta-IN', 'தமிழ்'),
  en('en-IN', 'English');

  const Lang(this.voiceLocale, this.ownName);

  /// Used for both listening and speaking.
  final String voiceLocale;

  /// The language's name written in that language.
  final String ownName;

  static Lang fromCode(String? code) => values.asNameMap()[code] ?? te;
}
