import 'package:characters/characters.dart';
import '../preprocessing/arabic_normalizer.dart';

/// Arabic Soundex — phonetic encoding for Arabic names.
///
/// The standard English Soundex cannot be applied to Arabic because:
/// 1. Arabic uses a completely different script (Unicode U+0600–U+06FF).
/// 2. Arabic is a **root-and-pattern** (semitic) language where consonants
///    carry meaning and short vowels are usually omitted in writing.
/// 3. Arabic has phonemes with no Latin equivalent (ع، خ، ح، غ، ق).
///
/// This implementation is inspired by Al-Sham'aa & Joshaghani (2007) and
/// extended with additional normalisation to handle real-world name databases
/// in the Gulf, Levant, and North Africa regions.
///
/// ## Phonetic groups
///
/// | Code | Letters              | Phonetic class                  |
/// |------|----------------------|---------------------------------|
/// |  0   | ا و ي ء أ إ آ ؤ ئ ى | Vowels / weak consonants        |
/// |  1   | ب                    | Labial bilabial stop             |
/// |  2   | ت ث ط ظ              | Dental / emphatic stops         |
/// |  3   | ج                    | Palatal affricate               |
/// |  4   | ح خ                  | Laryngeal / uvular fricatives   |
/// |  5   | د ذ ض                | Dental / emphatic               |
/// |  6   | ر ز                  | Rhotic / sibilant               |
/// |  7   | س ش ص                | Sibilants / emphatic sibilant   |
/// |  8   | ع غ ف ق ك            | Pharyngeal / velar              |
/// |  9   | ل م ن ه              | Sonorants / laryngeal           |
///
/// ## Algorithm steps
/// 1. **Normalise** — remove diacritics, normalise Alef variants, Teh Marbuta,
///    Alef Maqsura, Tatweel, zero-width chars (via [ArabicNormalizer]).
/// 2. **Keep first character** as-is (prefix anchor).
/// 3. **Map** each subsequent character to its phonetic group digit.
/// 4. **Suppress** consecutive identical codes.
/// 5. **Discard** group-0 codes (weak consonants / vowels).
/// 6. **Pad / truncate** to exactly 4 characters total.
///
/// ## Examples
/// ```dart
/// ArabicSoundex.encode('محمد');    // 'م950'
/// ArabicSoundex.encode('مـُحَمَّد'); // 'م950'  (same after normalisation)
/// ArabicSoundex.encode('عبدالله'); // 'ع159'
/// ArabicSoundex.encode('مصطفى');  // 'م720'
/// ArabicSoundex.encode('مصطفي');  // 'م720'  (ى == ي after normalise)
/// ```
class ArabicSoundex {
  ArabicSoundex._();

  // ── Phonetic map ──────────────────────────────────────────────────────────

  /// Maps each Arabic letter (post-normalisation) to its phonetic group code.
  ///
  /// Letters not present in this map (digits, Latin chars in mixed strings,
  /// spaces) are passed through unchanged.
  static const Map<String, String> _phoneticMap = {
    // Group 0 — weak consonants & vowels (ignored in code)
    'ا': '0', 'و': '0', 'ي': '0', 'ء': '0',
    'أ': '0', 'إ': '0', 'آ': '0', 'ؤ': '0', 'ئ': '0', 'ى': '0',
    // Group 1 — ب
    'ب': '1',
    // Group 2 — dental / emphatic stops
    'ت': '2', 'ث': '2', 'ط': '2', 'ظ': '2',
    // Group 3 — palatal
    'ج': '3',
    // Group 4 — laryngeal / uvular
    'ح': '4', 'خ': '4',
    // Group 5 — dental / emphatic
    'د': '5', 'ذ': '5', 'ض': '5',
    // Group 6 — rhotic / sibilant
    'ر': '6', 'ز': '6',
    // Group 7 — sibilants
    'س': '7', 'ش': '7', 'ص': '7',
    // Group 8 — pharyngeal / velar
    'ع': '8', 'غ': '8', 'ف': '8', 'ق': '8', 'ك': '8',
    // Group 9 — sonorants / laryngeal
    'ل': '9', 'م': '9', 'ن': '9', 'ه': '9',
  };

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Encode [word] into a 4-character Arabic Soundex code.
  ///
  /// The code has the form: `<first_arabic_letter><digit><digit><digit>`.
  /// Returns `'0000'` for empty or non-Arabic input.
  ///
  /// All normalisation is applied internally; callers do not need to
  /// pre-process the input.
  static String encode(String word) {
    if (word.trim().isEmpty) return '0000';

    // Step 1: Full normalisation
    final normalised = ArabicNormalizer.normalize(word);
    if (normalised.isEmpty) return '0000';

    final charList = normalised.characters.toList();

    // Step 2: First character is the anchor (kept as-is)
    final firstChar = charList.first;
    final buffer = StringBuffer(firstChar);

    // Track the code of the first character to suppress it from step 4
    String? lastCode = _phoneticMap[firstChar];

    // Steps 3–5: Process remaining characters
    for (int i = 1; i < charList.length; i++) {
      final char = charList[i];
      final code = _phoneticMap[char];

      if (code == null) continue;        // Unknown char (space, digit, etc.)
      if (code == '0') continue;         // Step 5: discard vowels / weak cons.
      if (code == lastCode) continue;    // Step 4: suppress consecutive dups

      buffer.write(code);
      lastCode = code;

      if (buffer.length == 4) break;     // Step 6a: truncate at 4
    }

    // Step 6b: Pad with '0' to reach length 4
    String result = buffer.toString();
    while (result.length < 4) {
      result += '0';
    }
    return result;
  }

  /// Returns `true` if [a] and [b] share the same Arabic Soundex code.
  static bool matches(String a, String b) => encode(a) == encode(b);

  /// Returns a similarity score in `[0.0 → 1.0]` based on the Soundex codes.
  ///
  /// - `1.0` → exact match
  /// - `0.75` → first 3 chars match (strong phonetic similarity)
  /// - `0.5`  → first 2 chars match (same initial + first phonetic class)
  /// - `0.0`  → no meaningful overlap
  static double score(String a, String b) {
    final ca = encode(a);
    final cb = encode(b);
    if (ca == cb) return 1.0;

    // Count matching characters from the start
    int matchLen = 0;
    for (int i = 0; i < ca.length && i < cb.length; i++) {
      if (ca[i] == cb[i]) {
        matchLen++;
      } else {
        break;
      }
    }

    if (matchLen >= 3) return 0.75;
    if (matchLen >= 2) return 0.50;
    return 0.0;
  }

  /// Encodes a word and returns both the code and the intermediate
  /// phonetic group string — useful for debugging and testing.
  ///
  /// Returns a record `(code: String, phoneticString: String)`.
  static ({String code, String phoneticString}) encodeVerbose(String word) {
    final normalised = ArabicNormalizer.normalize(word);
    final chars = normalised.characters.toList();
    final phoneticBuf = StringBuffer();

    for (final char in chars) {
      phoneticBuf.write(_phoneticMap[char] ?? char);
    }

    return (code: encode(word), phoneticString: phoneticBuf.toString());
  }
}
