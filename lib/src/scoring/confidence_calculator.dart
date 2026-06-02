import '../config/dedup_config.dart';
import '../core/match_result.dart';
import 'score_combiner.dart';

/// High-level helper that wraps [ScoreCombiner] with additional
/// batch-comparison utilities.
///
/// Most users do not need to instantiate this directly — use
/// [FuzzyDedup.compare] or [FuzzyDedup.find] instead.  This class is
/// provided for advanced use-cases such as:
/// - Scoring a single query against a large candidate list.
/// - Ranking candidates by confidence and returning only the top-N.
/// - Computing an all-pairs matrix for analytics.
class ConfidenceCalculator {
  final ScoreCombiner _combiner;

  /// Creates a [ConfidenceCalculator] with the given [config].
  ConfidenceCalculator(DedupConfig config) : _combiner = ScoreCombiner(config);

  /// Creates a [ConfidenceCalculator] with default [DedupConfig].
  factory ConfidenceCalculator.withDefaults() =>
      ConfidenceCalculator(const DedupConfig());

  // ── Single-pair ───────────────────────────────────────────────────────────

  /// Compare [a] against [b] and return a [MatchResult].
  MatchResult compare(String a, String b) => _combiner.compare(a, b);

  // ── One-to-many ───────────────────────────────────────────────────────────

  /// Compare [query] against every item in [candidates] and return all
  /// results, sorted by [MatchResult.confidence] descending.
  ///
  /// ```dart
  /// final calc = ConfidenceCalculator.withDefaults();
  /// final results = calc.rank('محمد', ['محمود', 'أحمد', 'محمد علي']);
  /// print(results.first.b);              // best match
  /// print(results.first.confidencePercent);
  /// ```
  List<MatchResult> rank(String query, List<String> candidates) {
    final results = candidates
        .map((c) => _combiner.compare(query, c))
        .toList()
      ..sort((x, y) => y.confidence.compareTo(x.confidence));
    return results;
  }

  /// Compare [query] against every item in [candidates] and return only
  /// results where [MatchResult.isDuplicate] is `true`, sorted by confidence
  /// descending.
  List<MatchResult> duplicatesOf(String query, List<String> candidates) =>
      rank(query, candidates).where((r) => r.isDuplicate).toList();

  /// Return the top-[n] matches for [query] from [candidates],
  /// sorted by confidence descending.
  ///
  /// If [candidates] has fewer than [n] elements, all are returned.
  List<MatchResult> topN(String query, List<String> candidates, int n) {
    final ranked = rank(query, candidates);
    return ranked.take(n).toList();
  }

  // ── All-pairs matrix ──────────────────────────────────────────────────────

  /// Compute all pairwise [MatchResult]s for [items].
  ///
  /// Returns a flat list of n×(n−1)/2 results.
  /// For n=100 that is 4950 results; use with care for large n.
  ///
  /// All results are included regardless of whether they exceed the
  /// threshold — callers can filter on [MatchResult.isDuplicate].
  List<MatchResult> allPairs(List<String> items) {
    final results = <MatchResult>[];
    for (int i = 0; i < items.length; i++) {
      for (int j = i + 1; j < items.length; j++) {
        results.add(_combiner.compare(items[i], items[j]));
      }
    }
    return results;
  }

  // ── Threshold helpers ─────────────────────────────────────────────────────

  /// Returns `true` if [a] and [b] are duplicates under the configured
  /// threshold.
  bool areDuplicates(String a, String b) =>
      _combiner.compare(a, b).isDuplicate;

  /// Returns the confidence score between [a] and [b] as a value in
  /// `[0.0 → 1.0]`.
  double confidenceBetween(String a, String b) =>
      _combiner.compare(a, b).confidence;
}
