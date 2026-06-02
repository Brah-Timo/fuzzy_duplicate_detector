import '../clustering/group_builder.dart';
import '../config/dedup_config.dart';
import '../core/duplicate_group.dart';
import '../core/match_result.dart';
import '../scoring/score_combiner.dart';

/// Primary entry point for the `fuzzy_duplicate_detector` package.
///
/// All methods are **static** — no instantiation required.
///
/// ## Methods at a glance
///
/// Methods at a glance:
///
/// - [find]               → `List<DuplicateGroup>` — full clustering
/// - [compare]            → `MatchResult`          — single pair
/// - [findDuplicateItems] → `List<String>`         — flat duplicates
/// - [findAsMap]          → `Map<String,List>`     — canonical map
/// - [findUniqueItems]    → `List<String>`         — unique items
/// - [deduplicate]        → `List<String>`         — canonicals only
/// - [groupSummary]       → `String`               — readable report
///
/// ## Quick start
/// ```dart
/// import 'package:fuzzy_duplicate_detector/fuzzy_duplicate_detector.dart';
///
/// void main() {
///   final groups = FuzzyDedup.find([
///     'محمد علي', 'محمد عَلي', 'M.ALI', 'أحمد',
///   ]);
///
///   for (final g in groups) {
///     print('${g.canonical} → ${g.members}  (${g.confidencePercent})');
///   }
/// }
/// ```
class FuzzyDedup {
  FuzzyDedup._(); // Static-only class; no instances

  // ── Core methods ──────────────────────────────────────────────────────────

  /// Find all fuzzy-duplicate groups in [items].
  ///
  /// Strings that have no duplicates are **not** included in the result.
  ///
  /// The returned list is sorted by average confidence descending.
  ///
  /// ```dart
  /// final groups = FuzzyDedup.find(names);
  /// for (final g in groups) {
  ///   print('${g.canonical}: ${g.members}');
  /// }
  /// ```
  ///
  /// - [items]  : List of raw strings to de-duplicate.
  /// - [config] : Tuning parameters.  Defaults to [DedupConfig.new]
  ///              (threshold = 0.80, full Arabic normalisation).
  static List<DuplicateGroup> find(
    List<String> items, {
    DedupConfig config = const DedupConfig(),
  }) {
    if (items.length < 2) return [];
    return GroupBuilder(config).findGroups(items);
  }

  /// Compare exactly two strings and return a detailed [MatchResult].
  ///
  /// Useful for checking a single pair, debugging scores, or building
  /// custom UI that shows why two records were (or were not) merged.
  ///
  /// ```dart
  /// final r = FuzzyDedup.compare('Abdullah', 'عبدالله');
  /// print(r.confidencePercent);      // e.g. "81.3%"
  /// print(r.toDetailedString());     // full breakdown
  /// ```
  static MatchResult compare(
    String a,
    String b, {
    DedupConfig config = const DedupConfig(),
  }) {
    return ScoreCombiner(config).compare(a, b);
  }

  // ── Convenience helpers ───────────────────────────────────────────────────

  /// Returns a flat list of every string that belongs to at least one
  /// duplicate group.
  ///
  /// Non-duplicate strings are excluded.  Strings appear in the order of
  /// their group (highest-confidence groups first, members in insertion order).
  ///
  /// ```dart
  /// final dups = FuzzyDedup.findDuplicateItems(names);
  /// print(dups); // ['محمد علي', 'محمد عَلي', 'M.ALI', ...]
  /// ```
  static List<String> findDuplicateItems(
    List<String> items, {
    DedupConfig config = const DedupConfig(),
  }) {
    return find(items, config: config)
        .expand((g) => g.members)
        .toList();
  }

  /// Returns only the strings from [items] that appear in **no**
  /// duplicate group (i.e., they are unique).
  ///
  /// ```dart
  /// final unique = FuzzyDedup.findUniqueItems(names);
  /// ```
  static List<String> findUniqueItems(
    List<String> items, {
    DedupConfig config = const DedupConfig(),
  }) {
    final duplicateSet = Set<String>.from(
      findDuplicateItems(items, config: config),
    );
    return items.where((item) => !duplicateSet.contains(item)).toList();
  }

  /// Returns a map of `canonical → list of non-canonical duplicates`.
  ///
  /// Groups with only a canonical and no other members are excluded.
  ///
  /// ```dart
  /// final map = FuzzyDedup.findAsMap(names);
  /// // { 'محمد علي': ['محمد عَلي', 'M.ALI'] }
  /// map.forEach((canonical, dups) {
  ///   print('Merge $dups into "$canonical"');
  /// });
  /// ```
  static Map<String, List<String>> findAsMap(
    List<String> items, {
    DedupConfig config = const DedupConfig(),
  }) {
    final groups = find(items, config: config);
    return {
      for (final g in groups)
        if (g.nonCanonicalMembers.isNotEmpty)
          g.canonical: g.nonCanonicalMembers,
    };
  }

  /// Return a deduplicated list containing only the **canonical
  /// representative** of each duplicate group, plus all unique items.
  ///
  /// The order of the result follows the first occurrence of each canonical
  /// in the original [items] list.
  ///
  /// ```dart
  /// final clean = FuzzyDedup.deduplicate(names);
  /// // Duplicate variants are replaced by their canonical form.
  /// ```
  static List<String> deduplicate(
    List<String> items, {
    DedupConfig config = const DedupConfig(),
  }) {
    final groups = find(items, config: config);

    // Build lookup: any member → its canonical
    final memberToCanonical = <String, String>{};
    for (final g in groups) {
      for (final m in g.members) {
        memberToCanonical[m] = g.canonical;
      }
    }

    // Walk items in order; emit canonical or original if unique
    final seen = <String>{};
    final result = <String>[];
    for (final item in items) {
      final canonical = memberToCanonical[item] ?? item;
      if (seen.add(canonical)) {
        result.add(canonical);
      }
    }
    return result;
  }

  // ── Reporting ─────────────────────────────────────────────────────────────

  /// Return a human-readable multi-line summary of all duplicate groups
  /// found in [items].
  ///
  /// Useful for logging, debugging, or display in admin dashboards.
  ///
  /// ```dart
  /// print(FuzzyDedup.groupSummary(names));
  /// ```
  static String groupSummary(
    List<String> items, {
    DedupConfig config = const DedupConfig(),
  }) {
    final groups = find(items, config: config);
    if (groups.isEmpty) {
      return 'No duplicate groups found in ${items.length} item(s).';
    }

    final buf = StringBuffer()
      ..writeln('Found ${groups.length} duplicate group(s) '
          'in ${items.length} item(s):')
      ..writeln();

    for (int i = 0; i < groups.length; i++) {
      final g = groups[i];
      buf.writeln('  Group ${i + 1}  [avg: ${g.confidencePercent}]');
      buf.writeln('    Canonical : "${g.canonical}"');
      for (final m in g.nonCanonicalMembers) {
        final pair = g.pairwiseResults.where(
          (r) => (r.a == g.canonical && r.b == m) ||
                 (r.b == g.canonical && r.a == m),
        ).firstOrNull;
        final conf = pair != null
            ? '  (${pair.confidencePercent})'
            : '';
        buf.writeln('    Duplicate : "$m"$conf');
      }
      buf.writeln();
    }
    return buf.toString().trimRight();
  }
}
