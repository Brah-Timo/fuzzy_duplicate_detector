import 'package:characters/characters.dart';

/// Levenshtein edit-distance and derived normalised similarity.
///
/// The **Levenshtein distance** between two strings is the minimum number of
/// single-character edits (insertions, deletions, or substitutions) required
/// to transform one string into the other.
///
/// ## Why Unicode-safe iteration matters
/// Arabic text uses multi-byte characters; a naive `String[i]` access in Dart
/// indexes UTF-16 code units, not grapheme clusters.  This implementation uses
/// `package:characters` to iterate grapheme clusters so that:
/// - Arabic letters are each counted as 1 unit (not 2 if they are surrogate
///   pairs).
/// - Emoji and other multi-codepoint sequences are counted correctly.
///
/// ## Complexity
/// - **Time**: O(m × n) where m, n are the grapheme-cluster lengths.
/// - **Space**: O(min(m, n)) — optimised two-row rolling array; the full
///   m × n matrix is never allocated.
///
/// ## Example
/// ```dart
/// Levenshtein.distance('kitten', 'sitting');  // 3
/// Levenshtein.distance('محمد', 'محمود');      // 2
/// Levenshtein.similarity('hello', 'hello');   // 1.0
/// Levenshtein.similarity('', 'abc');          // 0.0
/// ```
class Levenshtein {
  Levenshtein._();

  /// Compute the raw Levenshtein edit distance between [a] and [b].
  ///
  /// Returns `0` for identical strings, `max(len(a), len(b))` for completely
  /// unrelated strings of those lengths.
  ///
  /// Uses Unicode grapheme clusters (via `package:characters`) so that
  /// Arabic letters, emoji, and other multi-byte characters are each counted
  /// as a single unit.
  static int distance(String a, String b) {
    if (identical(a, b) || a == b) return 0;
    if (a.isEmpty) return b.characters.length;
    if (b.isEmpty) return a.characters.length;

    // Convert to grapheme-cluster lists once
    List<String> aList = a.characters.toList();
    List<String> bList = b.characters.toList();

    // Always iterate over the shorter string to minimise memory
    if (aList.length > bList.length) {
      final tmp = aList;
      aList = bList;
      bList = tmp;
    }

    final aLen = aList.length;
    final bLen = bList.length;

    // prev[i] = edit distance between a[0..i-1] and b[0..j-1] for previous j
    var prev = List<int>.generate(aLen + 1, (i) => i);
    var curr = List<int>.filled(aLen + 1, 0);

    for (int j = 1; j <= bLen; j++) {
      curr[0] = j;
      for (int i = 1; i <= aLen; i++) {
        final cost = aList[i - 1] == bList[j - 1] ? 0 : 1;
        curr[i] = _min3(
          prev[i] + 1,        // deletion
          curr[i - 1] + 1,    // insertion
          prev[i - 1] + cost, // substitution
        );
      }
      // Swap rows (reuse allocations)
      final swap = prev;
      prev = curr;
      curr = swap;
    }

    return prev[aLen];
  }

  /// Compute normalised similarity in range `[0.0 → 1.0]`.
  ///
  /// Formula:
  /// ```
  /// similarity = 1 − distance(a, b) / max(len(a), len(b))
  /// ```
  ///
  /// - `1.0` → identical strings
  /// - `0.0` → completely different (or one is empty and the other is not)
  ///
  /// Both empty strings return `1.0` (they are identical).
  static double similarity(String a, String b) {
    if (identical(a, b) || a == b) return 1.0;
    if (a.isEmpty && b.isEmpty) return 1.0;
    if (a.isEmpty || b.isEmpty) return 0.0;

    final aLen = a.characters.length;
    final bLen = b.characters.length;
    final maxLen = aLen > bLen ? aLen : bLen;

    return 1.0 - distance(a, b) / maxLen;
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  static int _min3(int a, int b, int c) {
    if (a <= b && a <= c) return a;
    if (b <= c) return b;
    return c;
  }
}
