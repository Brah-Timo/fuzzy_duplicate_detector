import '../algorithms/arabic_soundex.dart';
import '../algorithms/soundex.dart';
import '../config/dedup_config.dart';
import '../core/duplicate_group.dart';
import '../core/match_result.dart';
import '../preprocessing/transliterator.dart';
import '../scoring/score_combiner.dart';
import 'union_find.dart';

/// Builds [DuplicateGroup] objects from a list of strings.
///
/// ## Two comparison modes
///
/// ### 1. Full O(n²) pairwise mode  _(small datasets)_
/// Used when `items.length < config.clusteringThreshold` (default 500).
/// Every pair is compared.  Guarantees maximum recall — no duplicates missed.
///
/// ### 2. Soundex-blocked mode  _(large datasets)_
/// Used when `items.length >= config.clusteringThreshold`.
///
/// Items are first **bucketed by Soundex code** so only items that share a
/// phonetic bucket are compared pair-wise.  Complexity drops from O(n²·L)
/// to O(n·L + Σ kᵢ²·L) where kᵢ is the size of each bucket.
///
/// In practice, with ~30 distinct Arabic/English Soundex codes, k ≈ n/30
/// so the bucket comparison cost is ~n²/900 — roughly 30× faster than
/// the naive approach.
///
/// **Trade-off**: Two items that happen to be duplicates but fall in
/// different Soundex buckets will be missed.  For name deduplication this is
/// acceptable because Soundex buckets are designed to capture phonetically
/// similar names.
///
/// ## Transitive grouping
/// Duplicate discovery uses [UnionFind].  If A ≈ B and B ≈ C, the three
/// are placed in one group even if A and C were never directly compared.
class GroupBuilder {
  final DedupConfig _config;
  final ScoreCombiner _combiner;

  /// Creates a [GroupBuilder] with the given [config].
  GroupBuilder(DedupConfig config)
      : _config = config,
        _combiner = ScoreCombiner(config);

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Find all duplicate groups in [items].
  ///
  /// Returns a list of [DuplicateGroup]s.  Items with no duplicates are
  /// not included.
  ///
  /// The list is sorted by [DuplicateGroup.averageConfidence] descending
  /// (highest confidence groups first).
  List<DuplicateGroup> findGroups(List<String> items) {
    final n = items.length;
    if (n < 2) return [];

    final uf = UnionFind(n);
    final allResults = <MatchResult>[];

    if (n < _config.clusteringThreshold) {
      _fullPairwise(items, uf, allResults);
    } else {
      _soundexBlocked(items, uf, allResults);
    }

    return _buildGroups(items, uf, allResults);
  }

  // ── Comparison strategies ─────────────────────────────────────────────────

  /// Full O(n²) pairwise comparison.
  void _fullPairwise(
    List<String> items,
    UnionFind uf,
    List<MatchResult> sink,
  ) {
    final n = items.length;
    for (int i = 0; i < n; i++) {
      for (int j = i + 1; j < n; j++) {
        final result = _combiner.compare(items[i], items[j]);
        sink.add(result);
        if (result.isDuplicate) {
          uf.union(i, j);
        }
      }
    }
  }

  /// Soundex-blocked comparison for large datasets.
  ///
  /// Items are first bucketed by their Soundex code.  Only items within
  /// the same bucket are compared pair-wise.
  void _soundexBlocked(
    List<String> items,
    UnionFind uf,
    List<MatchResult> sink,
  ) {
    final blocks = _buildSoundexBlocks(items);

    for (final block in blocks.values) {
      if (block.length < 2) continue;
      for (int ii = 0; ii < block.length; ii++) {
        for (int jj = ii + 1; jj < block.length; jj++) {
          final i = block[ii];
          final j = block[jj];
          final result = _combiner.compare(items[i], items[j]);
          sink.add(result);
          if (result.isDuplicate) {
            uf.union(i, j);
          }
        }
      }
    }
  }

  // ── Group construction ────────────────────────────────────────────────────

  /// Convert raw [UnionFind] groups into typed [DuplicateGroup] objects.
  List<DuplicateGroup> _buildGroups(
    List<String> items,
    UnionFind uf,
    List<MatchResult> allResults,
  ) {
    final rawGroups = uf.getDuplicateGroups(); // only groups with 2+ members
    final groups = <DuplicateGroup>[];

    for (final memberIndices in rawGroups.values) {
      final members = memberIndices.map((i) => items[i]).toList();

      // Canonical = the longest member (assumed most complete name)
      final canonical = members.reduce(
        (best, candidate) => candidate.length > best.length ? candidate : best,
      );

      // Collect pairwise results that belong to this group
      final memberSet = Set<String>.from(members);
      final groupPairs = allResults
          .where((r) => memberSet.contains(r.a) && memberSet.contains(r.b))
          .toList();

      final avgConfidence = groupPairs.isEmpty
          ? 0.0
          : groupPairs.fold(0.0, (sum, r) => sum + r.confidence) /
              groupPairs.length;

      groups.add(DuplicateGroup(
        members: members,
        canonical: canonical,
        averageConfidence: avgConfidence,
        pairwiseResults: groupPairs,
      ));
    }

    // Sort by average confidence descending
    groups.sort((a, b) => b.averageConfidence.compareTo(a.averageConfidence));
    return groups;
  }

  // ── Soundex blocking helper ───────────────────────────────────────────────

  /// Group item indices by their Soundex code.
  ///
  /// Arabic items use [ArabicSoundex]; Latin items use [EnglishSoundex].
  Map<String, List<int>> _buildSoundexBlocks(List<String> items) {
    final blocks = <String, List<int>>{};
    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      final code = Transliterator.isArabic(item)
          ? ArabicSoundex.encode(item)
          : EnglishSoundex.encode(item);
      blocks.putIfAbsent(code, () => []).add(i);
    }
    return blocks;
  }
}
