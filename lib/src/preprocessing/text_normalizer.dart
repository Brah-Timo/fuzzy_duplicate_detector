import 'arabic_normalizer.dart';
import 'latin_normalizer.dart';
import 'transliterator.dart';
import '../config/dedup_config.dart';

/// High-level text normalisation facade.
///
/// Automatically detects the script of the input string and delegates to the
/// appropriate specialised normaliser
/// ([ArabicNormalizer] or [LatinNormalizer]).
/// For mixed-script strings, both normalisers are applied in sequence.
///
/// This class is used internally by [ScoreCombiner] so that callers never
/// need to think about which normaliser to use.
///
/// ```dart
/// TextNormalizer.normalize('محمَّد عَلِي');   // Arabic  → "محمد علي"
/// TextNormalizer.normalize('M.ALI');           // Latin   → "m ali"
/// TextNormalizer.normalize('محمد Mohamed');   // Mixed   → handled correctly
/// ```
class TextNormalizer {
  TextNormalizer._();

  /// Normalise [input] using [config] settings.
  ///
  /// Script detection order:
  /// 1. > 50% Arabic chars → [ArabicNormalizer]
  /// 2. > 50% Latin chars  → [LatinNormalizer]
  /// 3. Mixed              → Arabic pipeline, then Latin punctuation/whitespace
  static String normalize(String input, DedupConfig config) {
    if (input.trim().isEmpty) return '';

    if (Transliterator.isArabic(input)) {
      return ArabicNormalizer.normalize(
        input,
        diacritics: config.removeArabicDiacritics,
        alef: config.normalizeArabicAlef,
        tehMarbuta: config.normalizeArabicTehMarbuta,
        alefMaqsura: config.normalizeArabicAlefMaqsura,
      );
    }

    if (Transliterator.isLatin(input)) {
      return LatinNormalizer.normalize(input);
    }

    // Mixed script: apply both pipelines
    String s = ArabicNormalizer.normalize(
      input,
      diacritics: config.removeArabicDiacritics,
      alef: config.normalizeArabicAlef,
      tehMarbuta: config.normalizeArabicTehMarbuta,
      alefMaqsura: config.normalizeArabicAlefMaqsura,
      lowercase: true,
      collapseSpaces: false, // done at end
    );
    s = LatinNormalizer.normalize(
      s,
      lowercase: false, // already done above
      accents: true,
      punctuation: true,
      whitespace: true,
    );
    return s;
  }

  /// Convenience: normalise with default [DedupConfig].
  static String normalizeDefault(String input) =>
      normalize(input, const DedupConfig());
}
