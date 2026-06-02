/// Full normalisation pipeline for Arabic text.
///
/// Arabic names suffer from a wide range of encoding/writing inconsistencies
/// that are not "errors" per se — different keyboard layouts, regional
/// conventions, and typographical habits produce variants that all refer to
/// the same person.  This class resolves all of them in one deterministic pass.
///
/// ## Transformations (in order of application)
///
/// | Step | Transform                         | Example                      |
/// |------|-----------------------------------|------------------------------|
/// | 1    | Remove zero-width chars (ZWJ etc.)| `\u200C` → ``                |
/// | 2    | Remove Tatweel elongation `ـ`     | `مـحـمـد` → `محمد`           |
/// | 3    | Remove diacritics (تشكيل)         | `محمَّد` → `محمد`             |
/// | 4    | Normalise Alef variants           | `أ إ آ ٱ` → `ا`              |
/// | 5    | Normalise Teh Marbuta             | `ة` → `ه`                    |
/// | 6    | Normalise Alef Maqsura            | `ى` → `ي`                    |
/// | 7    | Case-fold to lowercase            | `A` → `a` (for mixed input)  |
/// | 8    | Collapse whitespace               | `"a  b"` → `"a b"`           |
///
/// Each step can be individually toggled via the named parameters on
/// [ArabicNormalizer.normalize].
class ArabicNormalizer {
  ArabicNormalizer._();

  // ── Unicode constants ────────────────────────────────────────────────────

  /// Unicode range pattern matching all Arabic diacritical marks:
  /// - U+064B–U+0652 : Fathatan, Dammatan, Kasratan, Fatha, Damma,
  ///                   Kasra, Shadda, Sukun
  /// - U+0653–U+0655 : Maddah Above, Hamza Above, Hamza Below
  /// - U+0670        : Arabic Letter Superscript Alef
  /// - U+0657–U+065F : Various combining marks
  static final RegExp _diacriticsPattern = RegExp(
    r'[\u064B-\u065F\u0670]',
  );

  /// Pattern matching Alef variants that should normalise to bare Alef `ا`.
  /// - U+0623 أ  Alef with Hamza Above
  /// - U+0625 إ  Alef with Hamza Below
  /// - U+0622 آ  Alef with Madda Above
  /// - U+0671 ٱ  Alef Wasla
  static final RegExp _alefVariantsPattern = RegExp(r'[أإآٱ]');

  /// Zero-width and invisible Unicode characters to remove.
  /// - U+200C : Zero Width Non-Joiner (ZWNJ)
  /// - U+200D : Zero Width Joiner (ZWJ)
  /// - U+FEFF : Zero Width No-Break Space (BOM)
  /// - U+200B : Zero Width Space
  static final RegExp _zeroWidthPattern = RegExp(r'[\u200B\u200C\u200D\uFEFF]');

  /// Matches one or more whitespace characters (normalise to single space).
  static final RegExp _whitespacePattern = RegExp(r'\s+');

  // ── Individual step methods ───────────────────────────────────────────────

  /// Remove zero-width Unicode characters (ZWJ, ZWNJ, BOM, ZWS).
  static String removeZeroWidth(String input) =>
      input.replaceAll(_zeroWidthPattern, '');

  /// Remove Arabic Tatweel (elongation mark, U+0640: `ـ`).
  ///
  /// Tatweel stretches letters horizontally for aesthetic or calligraphic
  /// effect and carries no semantic meaning.
  static String removeTatweel(String input) =>
      input.replaceAll('\u0640', '');

  /// Remove all Arabic diacritical marks (تشكيل / حركات).
  ///
  /// Includes short vowels (فتحة، ضمة، كسرة), Tanwin (تنوين),
  /// Shadda (شدة), Sukun (سكون), and related combining marks.
  static String removeDiacritics(String input) =>
      input.replaceAll(_diacriticsPattern, '');

  /// Normalise all Alef letter variants to bare Alef `ا` (U+0627).
  ///
  /// Affected characters: `أ` (U+0623), `إ` (U+0625), `آ` (U+0622),
  /// `ٱ` (U+0671).
  static String normalizeAlef(String input) =>
      input.replaceAll(_alefVariantsPattern, 'ا');

  /// Normalise Teh Marbuta `ة` (U+0629) to Heh `ه` (U+0647).
  ///
  /// In informal Arabic writing, particularly in names, writers frequently
  /// omit the two dots above Teh Marbuta, resulting in a Heh.
  static String normalizeTehMarbuta(String input) =>
      input.replaceAll('ة', 'ه');

  /// Normalise Alef Maqsura `ى` (U+0649) to Yeh `ي` (U+064A).
  ///
  /// Gulf Arabic typically writes `مصطفى` while Egyptian Arabic writes
  /// `مصطفي` — both are the same name.
  static String normalizeAlefMaqsura(String input) =>
      input.replaceAll('ى', 'ي');

  // ── Full pipeline ─────────────────────────────────────────────────────────

  /// Apply the full Arabic normalisation pipeline to [input].
  ///
  /// Each step is controlled by a named parameter and defaults to `true`.
  ///
  /// ```dart
  /// ArabicNormalizer.normalize('مـُحَمَّد عَلِي');
  /// // → "محمد علي"
  ///
  /// ArabicNormalizer.normalize('أحمد');
  /// // → "احمد"
  ///
  /// ArabicNormalizer.normalize('مصطفى');
  /// // → "مصطفي"
  /// ```
  static String normalize(
    String input, {
    bool zeroWidth = true,
    bool tatweel = true,
    bool diacritics = true,
    bool alef = true,
    bool tehMarbuta = true,
    bool alefMaqsura = true,
    bool lowercase = true,
    bool collapseSpaces = true,
  }) {
    String s = input.trim();
    if (zeroWidth) s = removeZeroWidth(s);
    if (tatweel) s = removeTatweel(s);
    if (diacritics) s = removeDiacritics(s);
    if (alef) s = normalizeAlef(s);
    if (tehMarbuta) s = normalizeTehMarbuta(s);
    if (alefMaqsura) s = normalizeAlefMaqsura(s);
    if (lowercase) s = s.toLowerCase();
    if (collapseSpaces) s = s.replaceAll(_whitespacePattern, ' ').trim();
    return s;
  }

  /// Returns `true` if [input] contains a significant proportion of Arabic
  /// characters (> 40% of non-space characters).
  static bool containsArabic(String input) {
    if (input.isEmpty) return false;
    final nonSpace = input.replaceAll(' ', '');
    if (nonSpace.isEmpty) return false;
    final arabicCount = nonSpace.codeUnits
        .where((c) => c >= 0x0600 && c <= 0x06FF)
        .length;
    return arabicCount / nonSpace.length > 0.40;
  }

  /// Returns `true` if [input] is primarily Arabic (> 50% Arabic chars).
  static bool isPrimarilyArabic(String input) {
    if (input.isEmpty) return false;
    final nonSpace = input.replaceAll(' ', '');
    if (nonSpace.isEmpty) return false;
    final arabicCount = nonSpace.codeUnits
        .where((c) => c >= 0x0600 && c <= 0x06FF)
        .length;
    return arabicCount / nonSpace.length > 0.50;
  }
}
