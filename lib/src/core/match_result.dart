/// Holds the detailed result of comparing a single pair of strings for
/// fuzzy similarity.
///
/// Returned by [FuzzyDedup.compare] and also embedded inside each
/// [DuplicateGroup.pairwiseResults].
///
/// All raw per-algorithm scores are preserved so callers can build
/// custom logic on top of the individual signals.
///
/// ```dart
/// final result = FuzzyDedup.compare('محمد علي', 'محمد عَلي');
/// print(result.confidencePercent);   // "94.2%"
/// print(result.isDuplicate);         // true  (default threshold 0.80)
/// print(result.soundexMatch);        // true
/// ```
class MatchResult {
  // ── Input strings ────────────────────────────────────────────────────────

  /// First raw input string (unchanged from caller).
  final String a;

  /// Second raw input string (unchanged from caller).
  final String b;

  // ── Final score ──────────────────────────────────────────────────────────

  /// Weighted fusion confidence score in range `[0.0 → 1.0]`.
  ///
  /// Computed as:
  /// ```
  /// confidence = w_lev  × levenshteinScore
  ///            + w_jw   × jaroWinklerScore
  ///            + w_sdx  × soundexScore
  ///            + w_tok  × tokenSetScore
  ///            + transliterationBonus   (optional, max +0.15)
  /// ```
  /// Clamped to `[0.0, 1.0]`.
  final double confidence;

  // ── Per-algorithm raw scores ─────────────────────────────────────────────

  /// Levenshtein normalised similarity `[0.0 → 1.0]`.
  ///
  /// Computed as `1 - distance / max(len(a), len(b))`.
  final double levenshteinScore;

  /// Jaro-Winkler similarity `[0.0 → 1.0]`.
  final double jaroWinklerScore;

  /// Token-set ratio `[0.0 → 1.0]`.
  ///
  /// Computed by sorting the space-separated tokens of each string before
  /// applying Jaro-Winkler; insensitive to word order.
  final double tokenSetScore;

  // ── Soundex ──────────────────────────────────────────────────────────────

  /// `true` if the Soundex codes of the normalised strings are equal.
  final bool soundexMatch;

  /// Soundex code computed for the normalised form of [a].
  final String soundexA;

  /// Soundex code computed for the normalised form of [b].
  final String soundexB;

  /// Soundex numeric score used in the weighted fusion `[0.0 → 1.0]`.
  ///
  /// - `1.0` — exact Soundex match
  /// - `0.5` — first two characters of the code match
  /// - `0.0` — no match
  final double soundexScore;

  // ── Transliteration ──────────────────────────────────────────────────────

  /// Additional confidence bonus obtained from cross-script transliteration.
  ///
  /// Non-zero only when one string is Arabic and the other is Latin,
  /// and [DedupConfig.enableTransliteration] is `true`.
  /// Maximum value: `0.15`.
  final double transliterationBonus;

  // ── Classification ───────────────────────────────────────────────────────

  /// `true` when [confidence] ≥ the threshold that was configured in
  /// [DedupConfig.threshold].
  final bool isDuplicate;

  // ── Constructor ──────────────────────────────────────────────────────────

  /// Creates a fully populated [MatchResult].
  ///
  /// All parameters are required; this object is immutable.
  const MatchResult({
    required this.a,
    required this.b,
    required this.confidence,
    required this.levenshteinScore,
    required this.jaroWinklerScore,
    required this.tokenSetScore,
    required this.soundexMatch,
    required this.soundexA,
    required this.soundexB,
    required this.soundexScore,
    required this.transliterationBonus,
    required this.isDuplicate,
  });

  // ── Convenience helpers ───────────────────────────────────────────────────

  /// Returns the confidence as a human-readable percentage string.
  ///
  /// Example: `"94.2%"`
  String get confidencePercent =>
      '${(confidence * 100).toStringAsFixed(1)}%';

  /// Returns a compact one-line summary of this result.
  @override
  String toString() =>
      'MatchResult('
      '"$a" ↔ "$b" | '
      'confidence=${confidencePercent} | '
      'lev=${levenshteinScore.toStringAsFixed(3)} | '
      'jw=${jaroWinklerScore.toStringAsFixed(3)} | '
      'sdx=$soundexA/$soundexB(${soundexMatch ? "✓" : "✗"}) | '
      'tok=${tokenSetScore.toStringAsFixed(3)} | '
      'duplicate=$isDuplicate)';

  /// Returns a detailed multi-line report string — useful for debugging.
  String toDetailedString() {
    final buf = StringBuffer()
      ..writeln('┌─ MatchResult ──────────────────────────────────────')
      ..writeln('│  Input A          : "$a"')
      ..writeln('│  Input B          : "$b"')
      ..writeln('│  ─────────────────────────────────────────────────')
      ..writeln('│  Levenshtein      : ${levenshteinScore.toStringAsFixed(4)}')
      ..writeln('│  Jaro-Winkler     : ${jaroWinklerScore.toStringAsFixed(4)}')
      ..writeln('│  Soundex A        : $soundexA')
      ..writeln('│  Soundex B        : $soundexB')
      ..writeln(
        '│  Soundex Match    : $soundexMatch  '
        '(score: ${soundexScore.toStringAsFixed(2)})',
      )
      ..writeln('│  Token-Set Ratio  : ${tokenSetScore.toStringAsFixed(4)}')
      ..writeln(
        '│  Translit Bonus   : '
        '+${transliterationBonus.toStringAsFixed(4)}',
      )
      ..writeln('│  ─────────────────────────────────────────────────')
      ..writeln('│  CONFIDENCE       : ${confidencePercent}  ($confidence)')
      ..writeln('│  IS DUPLICATE     : $isDuplicate')
      ..write  ('└────────────────────────────────────────────────────');
    return buf.toString();
  }
}
