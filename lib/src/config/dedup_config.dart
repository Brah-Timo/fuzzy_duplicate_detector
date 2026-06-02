import 'algorithm_weights.dart';

/// Central configuration object that controls every aspect of
/// [FuzzyDedup]'s behaviour.
///
/// Pass a [DedupConfig] to any [FuzzyDedup] method to override defaults:
///
/// ```dart
/// FuzzyDedup.find(
///   names,
///   config: DedupConfig(
///     threshold: 0.85,
///     enableTransliteration: true,
///     weights: AlgorithmWeights(levenshtein: 0.45, jaroWinkler: 0.30,
///                               soundex: 0.15, tokenSet: 0.10),
///   ),
/// );
/// ```
///
/// Two built-in presets are available for common scenarios:
/// - [DedupConfig.strict]  — high precision, fewer false positives
/// - [DedupConfig.lenient] — high recall, fewer false negatives
class DedupConfig {
  // ── Matching threshold ───────────────────────────────────────────────────

  /// Minimum weighted confidence score `[0.0 → 1.0]` for a pair to be
  /// classified as duplicates.
  ///
  /// - **0.80** (default) — good balance for Arabic/English names.
  /// - **0.92** (strict)  — near-identical spelling required.
  /// - **0.65** (lenient) — high recall; more false positives.
  final double threshold;

  // ── Arabic preprocessing flags ───────────────────────────────────────────

  /// Strip Arabic diacritical marks (تشكيل) before comparison.
  ///
  /// When `true`, `"محمد عَلي"` is treated identically to `"محمد علي"`.
  /// Almost always desirable; set to `false` only when diacritics are
  /// semantically meaningful (e.g., classical Arabic text disambiguation).
  ///
  /// Defaults to `true`.
  final bool removeArabicDiacritics;

  /// Normalise Alef letter variants to bare Alef (`ا`) before comparison.
  ///
  /// Converts: `أ` `إ` `آ` `ٱ` → `ا`
  ///
  /// When `true`, `"أحمد"` and `"احمد"` produce the same normalised form.
  /// Defaults to `true`.
  final bool normalizeArabicAlef;

  /// Normalise Teh Marbuta (`ة`) to Heh (`ه`) before comparison.
  ///
  /// Handles the common Arabic writing inconsistency where people omit the
  /// two dots: `"فاطمة"` vs `"فاطمه"`.
  /// Defaults to `true`.
  final bool normalizeArabicTehMarbuta;

  /// Normalise Alef Maqsura (`ى`) to Yeh (`ي`) before comparison.
  ///
  /// Handles the Egyptian vs Gulf Arabic writing difference:
  /// `"مصطفى"` vs `"مصطفي"`.
  /// Defaults to `true`.
  final bool normalizeArabicAlefMaqsura;

  // ── Cross-script transliteration ─────────────────────────────────────────

  /// Enable approximate Arabic → Latin transliteration for cross-script
  /// matching.
  ///
  /// When `true`, the scorer also compares transliterated forms and adds a
  /// proportional bonus (up to +0.15) when they are similar.
  /// This allows matching `"محمد"` with `"Mohamed"` or `"Muhammed"`.
  ///
  /// Defaults to `true`.
  final bool enableTransliteration;

  // ── Algorithm weights ────────────────────────────────────────────────────

  /// Per-algorithm contribution weights in the final confidence score.
  ///
  /// See [AlgorithmWeights] for details and presets.
  final AlgorithmWeights weights;

  // ── Clustering performance ───────────────────────────────────────────────

  /// Item count at which [GroupBuilder] switches from O(n²) full pairwise
  /// comparison to Soundex-blocked O(n·L + k²·L) mode.
  ///
  /// - Below this value: every pair is compared (maximum accuracy).
  /// - At or above: items are first bucketed by Soundex code; only items
  ///   sharing a bucket are compared (maximum throughput).
  ///
  /// Tune upward (e.g., 1000) if accuracy matters more than speed.
  /// Tune downward (e.g., 200) for faster processing on weak hardware.
  ///
  /// Defaults to `500`.
  final int clusteringThreshold;

  // ── Constructor ──────────────────────────────────────────────────────────

  /// Creates a [DedupConfig] with fully customisable options.
  const DedupConfig({
    this.threshold = 0.80,
    this.removeArabicDiacritics = true,
    this.normalizeArabicAlef = true,
    this.normalizeArabicTehMarbuta = true,
    this.normalizeArabicAlefMaqsura = true,
    this.enableTransliteration = true,
    this.weights = const AlgorithmWeights(),
    this.clusteringThreshold = 500,
  }) : assert(
          threshold >= 0.0 && threshold <= 1.0,
          'threshold must be in [0.0, 1.0]; got $threshold',
        ),
       assert(
          clusteringThreshold >= 2,
          'clusteringThreshold must be >= 2; got $clusteringThreshold',
        );

  // ── Named presets ────────────────────────────────────────────────────────

  /// **Strict** preset — high precision, minimal false positives.
  ///
  /// Requires ≥ 92% confidence. Use when merging records is costly
  /// (e.g., banking customer de-duplication where merging wrong records
  /// causes regulatory issues).
  static const DedupConfig strict = DedupConfig(threshold: 0.92);

  /// **Lenient** preset — high recall, minimal false negatives.
  ///
  /// Accepts ≥ 65% confidence. Use for initial exploration or when
  /// a human will review results before any merging action.
  static const DedupConfig lenient = DedupConfig(threshold: 0.65);

  /// **Cross-script** preset — optimised for Arabic↔Latin name matching.
  ///
  /// Uses a lower threshold (0.72) and ensures transliteration is enabled.
  static const DedupConfig crossScript = DedupConfig(
    threshold: 0.72,
    enableTransliteration: true,
    weights: AlgorithmWeights(
      levenshtein: 0.25,
      jaroWinkler: 0.30,
      soundex: 0.25,
      tokenSet: 0.20,
    ),
  );

  // ── Utilities ────────────────────────────────────────────────────────────

  /// Returns a copy of this config with specific fields overridden.
  DedupConfig copyWith({
    double? threshold,
    bool? removeArabicDiacritics,
    bool? normalizeArabicAlef,
    bool? normalizeArabicTehMarbuta,
    bool? normalizeArabicAlefMaqsura,
    bool? enableTransliteration,
    AlgorithmWeights? weights,
    int? clusteringThreshold,
  }) {
    return DedupConfig(
      threshold: threshold ?? this.threshold,
      removeArabicDiacritics:
          removeArabicDiacritics ?? this.removeArabicDiacritics,
      normalizeArabicAlef: normalizeArabicAlef ?? this.normalizeArabicAlef,
      normalizeArabicTehMarbuta:
          normalizeArabicTehMarbuta ?? this.normalizeArabicTehMarbuta,
      normalizeArabicAlefMaqsura:
          normalizeArabicAlefMaqsura ?? this.normalizeArabicAlefMaqsura,
      enableTransliteration:
          enableTransliteration ?? this.enableTransliteration,
      weights: weights ?? this.weights,
      clusteringThreshold: clusteringThreshold ?? this.clusteringThreshold,
    );
  }

  @override
  String toString() =>
      'DedupConfig('
      'threshold=$threshold, '
      'diacritics=$removeArabicDiacritics, '
      'alef=$normalizeArabicAlef, '
      'transliteration=$enableTransliteration, '
      'clusteringThreshold=$clusteringThreshold, '
      'weights=$weights)';
}
