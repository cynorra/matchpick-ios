/// Checks a post before it is published and when it is shown.
final _spam = RegExp(r'(https?://|www\.|t\.me/|wa\.me/|\.(com|net|org)\b|\d[\d\s().-]{8,}\d)', caseSensitive: false);

const _words = {
  'shit', 'bitch', 'asshole', 'cunt', 'porn', 'nigger', 'nigga', 'faggot', 'whore', 'slut', 'rape', 'bastard',
  'amk', 'aq', 'amq', 'amcık', 'amcik', 'sik', 'sikik', 'piç', 'göt', 'ibne', 'kahpe', 'gavat', 'puşt', 'yavşak',
  'şerefsiz', 'serefsiz', 'oç',
};
const _stems = ['fuck', 'motherfuck', 'orospu', 'orosbu', 'siktir', 'sikey', 'siker', 'sikim', 'amına', 'yarrak', 'yarak', 'pezeven'];
const _betting = ['bettip', 'freecash', 'scam', 'iddaa kupon', 'bahis site', 'casino'];

/// The key of the problem with [text], or null when it may be published.
String? moderate(String text) {
  final value = text.trim();
  if (value.length < 3) return 'mod_short';
  if (value.length > 280) return 'mod_long';
  if (_spam.hasMatch(value)) return 'mod_spam';
  // "I" lower-cases differently in Turkish, so both forms are checked.
  for (final lower in [value.toLowerCase(), value.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase()]) {
    if (_betting.any(lower.contains)) return 'mod_words';
    final words = lower.split(RegExp(r'[\s.,;:!?"()\[\]{}<>_+*/\\|=~`^#%&@\x27-]+'));
    if (words.any((w) => _words.contains(w) || _stems.any(w.startsWith))) return 'mod_words';
  }
  return null;
}
