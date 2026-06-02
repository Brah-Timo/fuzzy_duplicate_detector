/// Standard English Soundex algorithm (Russell & Odell, 1918 — revised 1922).
///
/// Produces a 4-character code: one uppercase letter followed by three digits.
/// Strings that sound alike produce the same code regardless of spelling.
///
/// ## Algorithm
/// 1. Keep the first letter.
/// 2. Map remaining letters to digit groups:
///    - 1 → B F P V
///    - 2 → C G J K Q S X Z
///    - 3 → D T
///    - 4 → L
///    - 5 → M N
///    - 6 → R
///    - (A E I O U H W Y → ignored)
/// 3. Remove adjacent duplicate codes.
/// 4. Remove codes from the first letter if it maps to the same group.
/// 5. Remove all zeros.
/// 6. Pad with trailing zeros or truncate to 4 characters total.
///
/// ## Enhancements over bare Russell-Odell
/// - **Vowel separator rule**: If two letters with the same code are separated
///   by a vowel (A E I O U), they are coded twice.  If separated by H or W,
///   they are coded once.  This follows the US National Archives variant.
/// - **Punctuation stripped**: Non-alpha characters are removed before encoding
///   so that `"M.ALI"` and `"MALI"` produce the same code.
///
/// ## Examples
/// ```dart
/// EnglishSoundex.encode('Robert');   // 'R163'
/// EnglishSoundex.encode('Rupert');   // 'R163'
/// EnglishSoundex.encode('Mohamed');  // 'M530'
/// EnglishSoundex.encode('Muhammad'); // 'M530'
/// EnglishSoundex.encode('Smith');    // 'S530'
/// EnglishSoundex.encode('Smythe');   // 'S530'
/// ```
class EnglishSoundex {
  EnglishSoundex._();

  // ── Code table ──────────────────────────────────────────────────────────

  /// Maps lowercase English letters to their Soundex digit.
  ///
  /// `null` means the letter is a vowel/separator and is intentionally
  /// excluded from the code (but serves as a vowel separator in rule 3a).
  static const Map<String, String?> _codeMap = {
    'a': null, 'e': null, 'i': null, 'o': null, 'u': null, // vowels
    'h': null, 'w': null, 'y': null,                        // ignored
    'b': '1', 'f': '1', 'p': '1', 'v': '1',
    'c': '2', 'g': '2', 'j': '2', 'k': '2',
    'q': '2', 's': '2', 'x': '2', 'z': '2',
    'd': '3', 't': '3',
    'l': '4',
    'm': '5', 'n': '5',
    'r': '6',
  };

  // ── Public API ───────────────────────────────────────────────────────────

  /// Encode [word] into a 4-character English Soundex code.
  ///
  /// Returns `'0000'` for empty or non-alpha input.
  ///
  /// Non-alpha characters (digits, punctuation, Arabic letters) are removed
  /// before encoding; the remaining Latin letters are processed normally.
  static String encode(String word) {
    // Strip everything except ASCII letters
    final cleaned = word.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    if (cleaned.isEmpty) return '0000';

    final firstLetter = cleaned[0].toUpperCase();
    // Code of the first letter — used to avoid doubling (rule 4)
    final firstCode = _codeMap[cleaned[0]];

    final buffer = StringBuffer(firstLetter);
    // lastCode tracks the previous code to suppress consecutive duplicates.
    // Initialise to the first letter's code so we handle codes equal to it.
    String? lastCode = firstCode;

    for (int i = 1; i < cleaned.length; i++) {
      final ch = cleaned[i];
      final code = _codeMap[ch];

      if (code == null) {
        // Vowel (a/e/i/o/u): reset separator — allows same-code after vowel
        // H/W/Y: do NOT reset — treated as invisible separators
        if ('aeiou'.contains(ch)) {
          lastCode = null; // vowel separator resets
        }
        // h, w, y: lastCode stays — they don't break adjacency
        continue;
      }

      if (code == lastCode) continue; // suppress consecutive same-code

      buffer.write(code);
      lastCode = code;
      if (buffer.length == 4) break;
    }

    // Pad to exactly 4 characters
    String result = buffer.toString();
    while (result.length < 4) {
      result += '0';
    }
    return result;
  }

  /// Returns `true` if [a] and [b] have identical Soundex codes.
  ///
  /// Useful as a quick phonetic pre-filter before more expensive comparisons.
  static bool matches(String a, String b) => encode(a) == encode(b);

  /// Returns a similarity score in `[0.0 → 1.0]` based on Soundex codes.
  ///
  /// - `1.0` → exact match
  /// - `0.5` → first two characters match (same letter + first digit group)
  /// - `0.0` → no match
  static double score(String a, String b) {
    final ca = encode(a);
    final cb = encode(b);
    if (ca == cb) return 1.0;
    if (ca.length >= 2 &&
        cb.length >= 2 &&
        ca.substring(0, 2) == cb.substring(0, 2)) {
      return 0.5;
    }
    return 0.0;
  }
}
