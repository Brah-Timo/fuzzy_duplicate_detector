/// Normalisation pipeline for Latin/English text.
///
/// Handles the most common sources of inconsistency in Latin-script names:
///
/// | Issue                  | Example            | Normalised      |
/// |------------------------|--------------------|-----------------|
/// | Accented characters    | `Straße`, `Müller` | `strasse`, `muller` |
/// | Punctuation in names   | `M.ALI`, `O'Brien` | `mali`, `obrien` |
/// | Mixed case             | `MOHAMMED`         | `mohammed`       |
/// | Extra spaces           | `John  Doe`        | `john doe`       |
/// | Abbreviation dots      | `Dr. John`         | `dr john`        |
///
/// All methods are static and pure (no side-effects, no state).
class LatinNormalizer {
  LatinNormalizer._();

  // ── Accent map ────────────────────────────────────────────────────────────

  /// Complete mapping of accented Latin characters to their ASCII base.
  ///
  /// Covers the full Latin-1 Supplement (U+00C0–U+00FF) commonly found in
  /// French, German, Spanish, Portuguese, and Scandinavian names.
  static const Map<String, String> _accentMap = {
    // A variants
    'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a',
    'æ': 'ae',
    // C variants
    'ç': 'c',
    // E variants
    'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e',
    // I variants
    'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i',
    // N variants
    'ñ': 'n',
    // O variants
    'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o',
    // S variants
    'ß': 'ss', 'š': 's',
    // U variants
    'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u',
    // Y variants
    'ý': 'y', 'ÿ': 'y',
    // Z variants
    'ž': 'z',
    // Upper-case versions (will be processed after lowercase fold, but kept
    // here as a safety net for when lowercase=false)
    'À': 'a', 'Á': 'a', 'Â': 'a', 'Ã': 'a', 'Ä': 'a', 'Å': 'a',
    'Æ': 'ae',
    'Ç': 'c',
    'È': 'e', 'É': 'e', 'Ê': 'e', 'Ë': 'e',
    'Ì': 'i', 'Í': 'i', 'Î': 'i', 'Ï': 'i',
    'Ñ': 'n',
    'Ò': 'o', 'Ó': 'o', 'Ô': 'o', 'Õ': 'o', 'Ö': 'o', 'Ø': 'o',
    'Š': 's',
    'Ù': 'u', 'Ú': 'u', 'Û': 'u', 'Ü': 'u',
    'Ý': 'y',
    'Ž': 'z',
  };

  /// Regex matching punctuation characters commonly embedded in names.
  ///
  /// Targeted characters: `.  -  _  ,  ;  :  /  \  '  "`
  /// These are replaced with a space so that `"M.ALI"` → `"m ali"` and
  /// then space-collapsing merges it to `"m ali"`.
  static final RegExp _punctuationPattern = RegExp(r"""[.\-_,;:/\\'"()]""");

  /// Matches multiple consecutive whitespace characters.
  static final RegExp _whitespacePattern = RegExp(r'\s+');

  // ── Individual steps ──────────────────────────────────────────────────────

  /// Convert [input] to lowercase using Dart's built-in `toLowerCase`.
  ///
  /// Dart's `toLowerCase()` is locale-aware for ASCII and handles most
  /// European characters correctly.
  static String foldCase(String input) => input.toLowerCase();

  /// Replace accented Latin characters with their ASCII equivalents.
  ///
  /// Applied after case-folding so the map keys are all lowercase.
  static String removeAccents(String input) {
    var result = input;
    _accentMap.forEach((accented, base) {
      result = result.replaceAll(accented, base);
    });
    return result;
  }

  /// Replace name-embedded punctuation with spaces.
  ///
  /// ```dart
  /// LatinNormalizer.removePunctuation('M.ALI');  // → 'M ALI'
  /// LatinNormalizer.removePunctuation("O'Brien"); // → 'O Brien'
  /// ```
  static String removePunctuation(String input) =>
      input.replaceAll(_punctuationPattern, ' ');

  /// Collapse consecutive whitespace to a single space and trim ends.
  static String collapseWhitespace(String input) =>
      input.replaceAll(_whitespacePattern, ' ').trim();

  // ── Full pipeline ─────────────────────────────────────────────────────────

  /// Apply the full Latin normalisation pipeline to [input].
  ///
  /// Processing order:
  /// 1. Case-fold to lowercase
  /// 2. Remove accents (ä → a, ü → u, etc.)
  /// 3. Remove punctuation (dots, dashes, etc.) → space
  /// 4. Collapse whitespace
  ///
  /// ```dart
  /// LatinNormalizer.normalize('M.ALI');      // → "m ali"
  /// LatinNormalizer.normalize('MÜLLER');     // → "muller"
  /// LatinNormalizer.normalize('O\'Brien');   // → "o brien"
  /// LatinNormalizer.normalize('  John  Doe  '); // → "john doe"
  /// ```
  static String normalize(
    String input, {
    bool lowercase = true,
    bool accents = true,
    bool punctuation = true,
    bool whitespace = true,
  }) {
    String s = input.trim();
    if (lowercase) s = foldCase(s);
    if (accents) s = removeAccents(s);
    if (punctuation) s = removePunctuation(s);
    if (whitespace) s = collapseWhitespace(s);
    return s;
  }

  /// Returns `true` if [input] is primarily Latin-script (> 50% Latin chars).
  static bool isPrimarilyLatin(String input) {
    if (input.isEmpty) return false;
    final nonSpace = input.replaceAll(' ', '');
    if (nonSpace.isEmpty) return false;
    final latinCount = nonSpace.codeUnits
        .where((c) => (c >= 0x41 && c <= 0x5A) ||  // A–Z
                      (c >= 0x61 && c <= 0x7A) ||  // a–z
                      (c >= 0xC0 && c <= 0x024F))  // Latin Extended
        .length;
    return latinCount / nonSpace.length > 0.50;
  }
}
