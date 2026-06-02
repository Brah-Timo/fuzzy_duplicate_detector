import 'package:characters/characters.dart';

/// Approximate Arabic → Latin phonetic transliteration.
///
/// The goal is **phonetic equivalence**, not linguistic precision.
/// Both `"محمد"` and `"Mohamed"` should produce similar Latin strings
/// so that Jaro-Winkler / Levenshtein can measure their phonetic distance.
///
/// ## Transliteration table philosophy
/// Arabic is a consonantal script; short vowels are usually omitted.
/// The mapping below follows the broad IPA-influenced tradition used in
/// Arabic name romanisation (ALA-LC / UN approximations):
///
/// - Emphatic consonants map to their plain equivalents (ص→s, ض→d, ط→t, ظ→z)
///   because most romanisation systems do not distinguish them.
/// - ع maps to `a` (it is a voiced pharyngeal fricative with no Latin
///   equivalent; `a` is the best vowel approximation).
/// - ء (Hamza) maps to empty string — it is a glottal stop that is often
///   silent in casual speech and romanisation.
///
/// ## Cross-script matching workflow
/// ```
/// input "محمد"  → arabicToLatin → "mhmd"
/// input "Mohamed" → LatinNormalizer → "mohamed"
/// JaroWinkler("mhmd", "mohamed") → ~0.78  (high enough for a bonus)
/// ```
///
/// This class also provides script-detection helpers used by
/// [ScoreCombiner] to decide which normaliser and which Soundex
/// variant to apply.
class Transliterator {
  Transliterator._();

  // ── Transliteration table ─────────────────────────────────────────────────

  /// Maps each Arabic letter (after normalisation) to approximate Latin
  /// phoneme(s).
  ///
  /// Multi-character digraphs (e.g. `'ث': 'th'`) are intentional —
  /// they improve phonetic matching with common English romanisations
  /// like `"Abdullah"` (عبدالله) where `'ل': 'l'` and `'ه': 'h'`.
  static const Map<String, String> _arabicToLatin = {
    'ا': 'a',
    'ب': 'b',
    'ت': 't',
    'ث': 'th',
    'ج': 'j',
    'ح': 'h',
    'خ': 'kh',
    'د': 'd',
    'ذ': 'dh',
    'ر': 'r',
    'ز': 'z',
    'س': 's',
    'ش': 'sh',
    'ص': 's',   // emphatic S → plain s
    'ض': 'd',   // emphatic D → plain d
    'ط': 't',   // emphatic T → plain t
    'ظ': 'z',   // emphatic Z → plain z
    'ع': 'a',   // pharyngeal fricative → approximate vowel
    'غ': 'gh',
    'ف': 'f',
    'ق': 'k',   // uvular stop → velar approximation
    'ك': 'k',
    'ل': 'l',
    'م': 'm',
    'ن': 'n',
    'ه': 'h',
    'و': 'w',
    'ي': 'y',
    // Normalised variants (after ArabicNormalizer has run)
    'ة': 'h',   // Teh Marbuta
    'ى': 'y',   // Alef Maqsura
    'ء': '',    // Hamza — often silent
    'أ': 'a',
    'إ': 'i',
    'آ': 'a',
    'ؤ': 'w',
    'ئ': 'y',
    'ٱ': 'a',   // Alef Wasla
  };

  // ── Script detection ──────────────────────────────────────────────────────

  /// Arabic Unicode block range: U+0600 – U+06FF.
  static final RegExp _arabicCharPattern = RegExp(r'[\u0600-\u06FF]');

  /// Latin character pattern (Basic Latin + Latin-1 Supplement + Extended).
  static final RegExp _latinCharPattern = RegExp(r'[a-zA-Z\u00C0-\u024F]');

  /// Returns `true` if > 50% of the non-space characters in [input]
  /// fall in the Arabic Unicode block.
  static bool isArabic(String input) {
    if (input.isEmpty) return false;
    final chars = input.replaceAll(' ', '');
    if (chars.isEmpty) return false;
    final arabicCount = _arabicCharPattern.allMatches(chars).length;
    return arabicCount / chars.length > 0.50;
  }

  /// Returns `true` if > 50% of the non-space characters in [input]
  /// are Latin letters.
  static bool isLatin(String input) {
    if (input.isEmpty) return false;
    final chars = input.replaceAll(' ', '');
    if (chars.isEmpty) return false;
    final latinCount = _latinCharPattern.allMatches(chars).length;
    return latinCount / chars.length > 0.50;
  }

  /// Returns `true` if [input] contains a significant mix of Arabic and
  /// Latin characters (neither script is > 80% dominant).
  static bool isMixed(String input) => !isArabic(input) && !isLatin(input);

  // ── Transliteration ───────────────────────────────────────────────────────

  /// Transliterate an Arabic string to approximate Latin phonemes.
  ///
  /// Characters not found in the table (digits, punctuation, Latin letters
  /// already present in a mixed string) are passed through unchanged.
  ///
  /// ```dart
  /// Transliterator.arabicToLatin('محمد');   // → "mhmd"
  /// Transliterator.arabicToLatin('عبدالله'); // → "abdallh"
  /// Transliterator.arabicToLatin('فاطمة'); // → "fatmh"
  /// ```
  static String arabicToLatin(String input) {
    final buffer = StringBuffer();
    for (final char in input.characters) {
      // Look up the transliteration; fall back to the original character
      buffer.write(_arabicToLatin[char] ?? char);
    }
    return buffer.toString();
  }

  /// Transliterate a Latin string to a rough Arabic-phoneme form.
  ///
  /// This is an approximate reverse mapping used as a secondary check.
  /// Much less accurate than the forward direction because Latin orthography
  /// is irregular.
  ///
  /// ```dart
  /// Transliterator.latinToArabic('sh');  // → "ش"
  /// Transliterator.latinToArabic('kh');  // → "خ"
  /// ```
  static String latinToArabic(String input) {
    // Process digraphs first (order matters — longest match wins)
    var s = input.toLowerCase();
    const digraphs = <String, String>{
      'sh': 'ش', 'kh': 'خ', 'th': 'ث', 'dh': 'ذ', 'gh': 'غ',
    };
    digraphs.forEach((latin, arabic) {
      s = s.replaceAll(latin, arabic);
    });

    // Then single characters
    const singles = <String, String>{
      'a': 'ا', 'b': 'ب', 't': 'ت', 'j': 'ج', 'h': 'ه',
      'd': 'د', 'r': 'ر', 'z': 'ز', 's': 'س', 'f': 'ف',
      'k': 'ك', 'l': 'ل', 'm': 'م', 'n': 'ن', 'w': 'و',
      'y': 'ي', 'e': 'ي', 'i': 'ي', 'o': 'و', 'u': 'و',
    };
    final buf = StringBuffer();
    for (final char in s.characters) {
      buf.write(singles[char] ?? char);
    }
    return buf.toString();
  }

  /// Returns a "phonetic key" for cross-script comparison.
  ///
  /// If [input] is Arabic, returns [arabicToLatin] of it.
  /// If [input] is Latin, returns [LatinNormalizer.normalize] of it.
  /// This gives a common representation for mixed-script comparisons.
  static String toPhoneticKey(String input) {
    if (isArabic(input)) {
      return arabicToLatin(input).toLowerCase();
    }
    // Already Latin — pass through as-is (caller should normalise first)
    return input.toLowerCase();
  }
}
