/// Defines the contribution weight of each algorithm in the final
/// confidence score produced by [ScoreCombiner].
///
/// **All four weights must sum to exactly 1.0.**
/// A compile-time [assert] enforces this constraint.
///
/// ## Default weights (empirically tuned for Arabic/English names)
/// | Algorithm      | Weight | Rationale                              |
/// |----------------|--------|----------------------------------------|
/// | Levenshtein    | 0.35   | Dominant for character-level typos     |
/// | Jaro-Winkler   | 0.30   | Strong for short names, prefix match   |
/// | Soundex        | 0.20   | Phonetic safety net                    |
/// | Token-set      | 0.15   | Catches word-order swaps               |
///
/// ## Custom example
/// ```dart
/// const weights = AlgorithmWeights(
///   levenshtein: 0.40,
///   jaroWinkler:  0.35,
///   soundex:      0.15,
///   tokenSet:     0.10,
/// );
/// ```
class AlgorithmWeights {
  /// Weight for Levenshtein (edit-distance) similarity.
  final double levenshtein;

  /// Weight for Jaro-Winkler similarity.
  final double jaroWinkler;

  /// Weight for Soundex phonetic match bonus.
  final double soundex;

  /// Weight for token-set ratio (word-order-independent similarity).
  final double tokenSet;

  /// Creates a set of algorithm weights.
  ///
  /// Throws an [AssertionError] in debug mode if the weights do not
  /// sum to exactly 1.0.
  const AlgorithmWeights({
    this.levenshtein = 0.35,
    this.jaroWinkler = 0.30,
    this.soundex = 0.20,
    this.tokenSet = 0.15,
  }) : assert(
          levenshtein + jaroWinkler + soundex + tokenSet >= 1.0 - 1e-9 &&
              levenshtein + jaroWinkler + soundex + tokenSet <= 1.0 + 1e-9,
          'AlgorithmWeights must sum to exactly 1.0 '
          '(got levenshtein=$levenshtein, '
          'jaroWinkler=$jaroWinkler, '
          'soundex=$soundex, tokenSet=$tokenSet)',
        );

  /// A preset that emphasises phonetic matching (useful for very noisy data).
  static const AlgorithmWeights phoneticHeavy = AlgorithmWeights(
    levenshtein: 0.20,
    jaroWinkler: 0.25,
    soundex: 0.40,
    tokenSet: 0.15,
  );

  /// A preset that emphasises edit-distance (useful for clean, typed data).
  static const AlgorithmWeights editDistanceHeavy = AlgorithmWeights(
    levenshtein: 0.50,
    jaroWinkler: 0.30,
    soundex: 0.10,
    tokenSet: 0.10,
  );

  @override
  String toString() =>
      'AlgorithmWeights('
      'lev=$levenshtein, jw=$jaroWinkler, '
      'sdx=$soundex, tok=$tokenSet)';
}
