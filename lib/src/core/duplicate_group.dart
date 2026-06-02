import 'match_result.dart';

/// Represents a cluster of strings that are all considered fuzzy duplicates
/// of one another.
///
/// Groups are built by [GroupBuilder] using Union-Find: if A ≈ B and B ≈ C
/// then `{A, B, C}` are placed in the same group even if A and C were never
/// directly compared.
///
/// ```dart
/// final groups = FuzzyDedup.find(['محمد علي', 'محمد عَلي', 'M.ALI']);
/// final g = groups.first;
/// print(g.canonical);           // "محمد علي"  (longest member)
/// print(g.members);             // ["محمد علي", "محمد عَلي", "M.ALI"]
/// print(g.confidencePercent);   // "91.8%"
/// ```
class DuplicateGroup {
  // ── Core data ────────────────────────────────────────────────────────────

  /// All strings belonging to this group (original values, not normalised).
  ///
  /// The list contains at least 2 elements by construction.
  final List<String> members;

  /// The "canonical" representative chosen for this group.
  ///
  /// Selection strategy: the longest member is assumed to be the most
  /// complete form of the name. Callers may override this choice based on
  /// domain knowledge (e.g., always prefer the Arabic form).
  final String canonical;

  /// Average pairwise confidence score across all pairs in this group.
  ///
  /// In range `[0.0 → 1.0]`.
  final double averageConfidence;

  /// All individual pairwise [MatchResult]s within this group.
  ///
  /// For a group of n members there are up to n×(n−1)/2 pairs.
  final List<MatchResult> pairwiseResults;

  // ── Constructor ──────────────────────────────────────────────────────────

  /// Creates a [DuplicateGroup].
  ///
  /// Callers should not need to construct this directly — use
  /// [FuzzyDedup.find] instead.
  const DuplicateGroup({
    required this.members,
    required this.canonical,
    required this.averageConfidence,
    required this.pairwiseResults,
  });

  // ── Derived properties ────────────────────────────────────────────────────

  /// Number of members in this group.
  int get size => members.length;

  /// Returns [averageConfidence] as a human-readable percentage string.
  ///
  /// Example: `"91.8%"`
  String get confidencePercent =>
      '${(averageConfidence * 100).toStringAsFixed(1)}%';

  /// Returns all members except the canonical representative.
  List<String> get nonCanonicalMembers =>
      members.where((m) => m != canonical).toList();

  /// Returns the highest individual pairwise confidence score in this group.
  double get maxConfidence =>
      pairwiseResults.isEmpty
          ? averageConfidence
          : pairwiseResults
              .map((r) => r.confidence)
              .reduce((a, b) => a > b ? a : b);

  /// Returns the lowest individual pairwise confidence score in this group.
  double get minConfidence =>
      pairwiseResults.isEmpty
          ? averageConfidence
          : pairwiseResults
              .map((r) => r.confidence)
              .reduce((a, b) => a < b ? a : b);

  // ── Utilities ─────────────────────────────────────────────────────────────

  /// Returns a compact single-line summary.
  @override
  String toString() =>
      'DuplicateGroup('
      'canonical="$canonical", '
      'size=$size, '
      'avgConfidence=${confidencePercent})';

  /// Returns a detailed multi-line report — useful for debugging and logging.
  String toDetailedString() {
    final buf = StringBuffer()
      ..writeln('┌─ DuplicateGroup ───────────────────────────────────')
      ..writeln('│  Canonical        : "$canonical"')
      ..writeln(
        '│  Members (${size})    : '
        '${members.map((m) => '"$m"').join(', ')}',
      )
      ..writeln('│  Avg Confidence   : $confidencePercent')
      ..writeln(
        '│  Max Confidence   : '
        '${(maxConfidence * 100).toStringAsFixed(1)}%',
      )
      ..writeln(
        '│  Min Confidence   : '
        '${(minConfidence * 100).toStringAsFixed(1)}%',
      )
      ..writeln('│  Pairwise results :');
    for (final r in pairwiseResults) {
      buf.writeln('│    "${r.a}" ↔ "${r.b}"  →  ${r.confidencePercent}');
    }
    buf.write('└────────────────────────────────────────────────────');
    return buf.toString();
  }
}
