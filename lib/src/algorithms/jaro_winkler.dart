import 'package:characters/characters.dart';

/// Jaro-Winkler string similarity algorithm.
///
/// ## Why Jaro-Winkler for names?
/// Unlike Levenshtein, Jaro-Winkler:
/// - Gives **extra credit for a shared prefix** — humans almost never
///   misspell the first part of a name (e.g. "Mohamed" vs "Mohammed").
/// - Is **scale-independent** — always returns `[0.0 → 1.0]` regardless
///   of string length, making it directly comparable across pairs.
/// - Is **faster** than Levenshtein for short strings.
///
/// It is therefore the preferred secondary metric alongside Levenshtein.
///
/// ## Jaro similarity
///
/// Given strings s₁ and s₂:
/// - A character cᵢ in s₁ "matches" cⱼ in s₂ if they are equal and
///   |i − j| ≤ floor(max(|s₁|, |s₂|) / 2) − 1.
/// - m = number of matching characters.
/// - t = number of transpositions (pairs of matching chars in wrong order) ÷ 2.
///
/// ```
/// Jaro(s₁, s₂) = 1/3 × (m/|s₁| + m/|s₂| + (m − t)/m)
/// ```
///
/// ## Jaro-Winkler adjustment
///
/// Let l = length of the longest common prefix (capped at 4).
/// Let p = scaling factor (default 0.1).
///
/// ```
/// JW(s₁, s₂) = Jaro + l × p × (1 − Jaro)
/// ```
///
/// The prefix bonus increases the score for strings that start similarly,
/// which is exactly the pattern seen in name spelling variants.
///
/// ## Examples
/// ```dart
/// JaroWinkler.similarity('MARTHA', 'MARHTA');   // ≈ 0.961
/// JaroWinkler.similarity('محمد', 'محمود');       // ≈ 0.917
/// JaroWinkler.similarity('hello', 'world');      // ≈ 0.464
/// JaroWinkler.similarity('', 'abc');             // 0.0
/// JaroWinkler.similarity('abc', 'abc');          // 1.0
/// ```
class JaroWinkler {
  JaroWinkler._();

  // ── Constants ─────────────────────────────────────────────────────────────

  /// Standard Winkler prefix scaling factor.
  ///
  /// Winkler's original paper recommends 0.1 so that the bonus never
  /// pushes JW above 1.0 (since l ≤ 4 and p × l ≤ 0.4).
  static const double _scalingFactor = 0.1;

  /// Maximum prefix length considered for the Winkler bonus.
  static const int _maxPrefixLength = 4;

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Compute the base Jaro similarity (without prefix bonus).
  ///
  /// Returns `1.0` for identical strings, `0.0` for completely dissimilar
  /// or if either string is empty.
  static double jaro(String s1, String s2) {
    if (identical(s1, s2) || s1 == s2) return 1.0;
    if (s1.isEmpty || s2.isEmpty) return 0.0;

    final c1 = s1.characters.toList();
    final c2 = s2.characters.toList();
    final len1 = c1.length;
    final len2 = c2.length;

    // The match window: two characters match if they are at most `window`
    // positions apart (using grapheme-cluster indices).
    final maxLen = len1 > len2 ? len1 : len2;
    final window = (maxLen / 2).floor() - 1;
    final matchWindow = window < 0 ? 0 : window;

    final s1Matched = List<bool>.filled(len1, false);
    final s2Matched = List<bool>.filled(len2, false);

    int matches = 0;

    // Count matching characters
    for (int i = 0; i < len1; i++) {
      final start = (i - matchWindow).clamp(0, len2 - 1);
      final end   = (i + matchWindow + 1).clamp(0, len2);

      for (int j = start; j < end; j++) {
        if (s2Matched[j] || c1[i] != c2[j]) continue;
        s1Matched[i] = true;
        s2Matched[j] = true;
        matches++;
        break;
      }
    }

    if (matches == 0) return 0.0;

    // Count transpositions
    int transpositions = 0;
    int k = 0;
    for (int i = 0; i < len1; i++) {
      if (!s1Matched[i]) continue;
      while (k < len2 && !s2Matched[k]) {
        k++;
      }
      if (k < len2 && c1[i] != c2[k]) transpositions++;
      k++;
    }

    final m = matches.toDouble();
    return (m / len1 + m / len2 + (m - transpositions / 2.0) / m) / 3.0;
  }

  /// Compute the Jaro-Winkler similarity with prefix bonus.
  ///
  /// Returns a value in `[0.0 → 1.0]`.
  /// Identical strings return `1.0`.
  static double similarity(String s1, String s2) {
    if (identical(s1, s2) || s1 == s2) return 1.0;
    if (s1.isEmpty || s2.isEmpty) return 0.0;

    final jaroScore = jaro(s1, s2);
    if (jaroScore == 0.0) return 0.0;

    // Compute common prefix length (capped at _maxPrefixLength)
    final c1 = s1.characters.toList();
    final c2 = s2.characters.toList();
    final maxPrefix = [_maxPrefixLength, c1.length, c2.length]
        .reduce((a, b) => a < b ? a : b);

    int prefixLen = 0;
    for (int i = 0; i < maxPrefix; i++) {
      if (c1[i] == c2[i]) {
        prefixLen++;
      } else {
        break;
      }
    }

    return jaroScore +
        prefixLen * _scalingFactor * (1.0 - jaroScore);
  }

  /// Compute Jaro-Winkler with a custom [scalingFactor] and [maxPrefix].
  ///
  /// Advanced use only — the default values follow Winkler's paper.
  /// Ensure `scalingFactor * maxPrefix ≤ 0.25` to keep the score ≤ 1.0.
  static double similarityCustom(
    String s1,
    String s2, {
    double scalingFactor = _scalingFactor,
    int maxPrefix = _maxPrefixLength,
  }) {
    assert(
      scalingFactor * maxPrefix <= 0.25,
      'scalingFactor ($scalingFactor) × maxPrefix ($maxPrefix) must be ≤ 0.25 '
      'to prevent scores above 1.0.',
    );

    if (identical(s1, s2) || s1 == s2) return 1.0;
    if (s1.isEmpty || s2.isEmpty) return 0.0;

    final jaroScore = jaro(s1, s2);
    if (jaroScore == 0.0) return 0.0;

    final c1 = s1.characters.toList();
    final c2 = s2.characters.toList();
    final capPrefix = [maxPrefix, c1.length, c2.length]
        .reduce((a, b) => a < b ? a : b);

    int prefixLen = 0;
    for (int i = 0; i < capPrefix; i++) {
      if (c1[i] == c2[i]) {
        prefixLen++;
      } else {
        break;
      }
    }

    return jaroScore + prefixLen * scalingFactor * (1.0 - jaroScore);
  }
}
