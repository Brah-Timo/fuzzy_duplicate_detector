import '../algorithms/arabic_soundex.dart';
import '../algorithms/jaro_winkler.dart';
import '../algorithms/levenshtein.dart';
import '../algorithms/soundex.dart';
import '../config/dedup_config.dart';
import '../core/match_result.dart';
import '../preprocessing/arabic_normalizer.dart';
import '../preprocessing/latin_normalizer.dart';
import '../preprocessing/transliterator.dart';

/// Fuses all algorithm scores into a single [MatchResult].
///
/// ## Pipeline for each pair (a, b)
///
/// ```
/// 1. Normalise a → normA   (Arabic or Latin pipeline based on script)
///    Normalise b → normB
///
/// 2. Levenshtein.similarity(normA, normB)         → levScore
///
/// 3. JaroWinkler.similarity(normA, normB)         → jwScore
///
/// 4. Select Soundex variant:
///      isArabic(normA || normB) → ArabicSoundex
///      else                     → EnglishSoundex
///    Compute codeA, codeB
///    soundexScore = 1.0 / 0.75 / 0.50 / 0.0
///
/// 5. Token-set ratio:
///      sort(tokens(normA)).join(' ') → sortedA
///      sort(tokens(normB)).join(' ') → sortedB
///      tokenScore = JW(sortedA, sortedB)
///
/// 6. Word-order boost:
///      If tokenScore is substantially higher than the raw
///      lev/jw scores, apply a token-led confidence floor.
///      This ensures word-order swaps (e.g. "علي محمد" vs
///      "محمد علي") score correctly.
///
/// 7. If enableTransliteration AND scripts differ:
///      translitA = arabicToLatin(normA) OR normA
///      translitB = arabicToLatin(normB) OR normB
///      crossScore = JW(translitA, translitB)
///      translitBonus = crossScore × 0.40
///      (larger than old ×0.15 so cross-script pairs can
///       reach the default threshold of 0.55+)
///
/// 8. confidence = max(
///        Σ(weight × score) + translitBonus,
///        tokenBoost
///    )   clamped to [0, 1]
///
/// 9. isDuplicate = confidence >= config.threshold
/// ```
class ScoreCombiner {
  final DedupConfig _config;

  const ScoreCombiner(this._config);

  // ── Public API ──────────────────────────────────────────────────────────

  /// Compare two raw strings and return a fully populated [MatchResult].
  ///
  /// Both strings are normalised internally; the caller passes raw values.
  MatchResult compare(String rawA, String rawB) {
    // ── Step 1: Normalise ─────────────────────────────────────────────────
    final normA = _normalize(rawA);
    final normB = _normalize(rawB);

    // Short-circuit: after normalisation they are identical
    if (normA == normB) {
      return _perfectMatch(rawA, rawB);
    }

    // ── Step 2: Levenshtein ───────────────────────────────────────────────
    final levScore = Levenshtein.similarity(normA, normB);

    // ── Step 3: Jaro-Winkler ──────────────────────────────────────────────
    final jwScore = JaroWinkler.similarity(normA, normB);

    // ── Step 4: Soundex ───────────────────────────────────────────────────
    final bool inputIsArabic =
        ArabicNormalizer.isPrimarilyArabic(normA) ||
        ArabicNormalizer.isPrimarilyArabic(normB);

    final String codeA;
    final String codeB;
    final double soundexScore;

    if (inputIsArabic) {
      codeA = ArabicSoundex.encode(normA);
      codeB = ArabicSoundex.encode(normB);
      soundexScore = ArabicSoundex.score(normA, normB);
    } else {
      codeA = EnglishSoundex.encode(normA);
      codeB = EnglishSoundex.encode(normB);
      soundexScore = EnglishSoundex.score(normA, normB);
    }

    final bool soundexMatch = codeA == codeB;

    // ── Step 5: Token-set ratio ───────────────────────────────────────────
    final tokenScore = _tokenSetRatio(normA, normB);

    // ── Step 6: Word-order boost ──────────────────────────────────────────
    // When tokens match (tokenScore is high) but the raw string scores
    // are low because the words are in different order, apply a boost.
    // The boost is: tokenScore × (lev_weight + jw_weight + tok_weight)
    // which represents the maximum a word-order-aware scorer could give.
    final w = _config.weights;
    final rawStringScore = w.levenshtein * levScore +
        w.jaroWinkler * jwScore +
        w.soundex * soundexScore;
    final tokenFloor = tokenScore > 0.80
        ? tokenScore *
            (w.levenshtein + w.jaroWinkler + w.tokenSet)
        : 0.0;

    // ── Step 7: Transliteration bonus ─────────────────────────────────────
    // For cross-script pairs (Arabic ↔ Latin), the standard lev/jw scores
    // will be near 0 because the character sets don't overlap.
    // When scripts differ, compute a transliterated JaroWinkler score
    // and use it as a direct confidence floor — it becomes the primary
    // signal for cross-script pairs.
    double translitBonus = 0.0;
    double crossScriptConfidence = 0.0;
    if (_config.enableTransliteration) {
      final aIsArabic = Transliterator.isArabic(normA);
      final bIsArabic = Transliterator.isArabic(normB);

      // Apply only when scripts differ (cross-script comparison)
      if (aIsArabic != bIsArabic) {
        final latinA =
            aIsArabic ? Transliterator.arabicToLatin(normA) : normA;
        final latinB =
            bIsArabic ? Transliterator.arabicToLatin(normB) : normB;
        final crossScore = JaroWinkler.similarity(latinA, latinB);
        // Small additive bonus (for MatchResult reporting)
        translitBonus = crossScore * 0.15;
        // Full cross-script confidence: transliterated JW score weighted
        // the same as levenshtein + jaroWinkler combined, so that a
        // phonetically close pair like "محمد"↔"Mohamed" scores ≥ 0.55.
        crossScriptConfidence =
            crossScore * (w.levenshtein + w.jaroWinkler + w.soundex);
      }
    }

    // ── Step 8: Weighted fusion ───────────────────────────────────────────
    double confidence = rawStringScore +
        w.tokenSet * tokenScore +
        translitBonus;

    // Apply word-order boost as a floor
    if (tokenFloor > confidence) {
      confidence = tokenFloor;
    }

    // Apply cross-script floor: when transliteration dominates,
    // the cross-script confidence becomes the effective score.
    if (crossScriptConfidence > confidence) {
      confidence = crossScriptConfidence;
    }

    confidence = confidence.clamp(0.0, 1.0);

    // ── Step 9: Classification ────────────────────────────────────────────
    return MatchResult(
      a: rawA,
      b: rawB,
      confidence: confidence,
      levenshteinScore: levScore,
      jaroWinklerScore: jwScore,
      soundexMatch: soundexMatch,
      soundexA: codeA,
      soundexB: codeB,
      soundexScore: soundexScore,
      tokenSetScore: tokenScore,
      transliterationBonus: translitBonus,
      isDuplicate: confidence >= _config.threshold,
    );
  }

  // ── Private helpers ─────────────────────────────────────────────────────

  /// Route to the correct normaliser based on detected script.
  String _normalize(String input) {
    if (Transliterator.isArabic(input)) {
      return ArabicNormalizer.normalize(
        input,
        diacritics: _config.removeArabicDiacritics,
        alef: _config.normalizeArabicAlef,
        tehMarbuta: _config.normalizeArabicTehMarbuta,
        alefMaqsura: _config.normalizeArabicAlefMaqsura,
      );
    }
    return LatinNormalizer.normalize(input);
  }

  /// Compute the token-set ratio between [a] and [b].
  ///
  /// Each string is split on whitespace, tokens are sorted, re-joined,
  /// and then Jaro-Winkler is applied on the sorted forms.
  ///
  /// This makes the metric insensitive to word order:
  /// `"علي محمد"` and `"محمد علي"` → same sorted form → score 1.0
  double _tokenSetRatio(String a, String b) {
    final sortedA = (a.split(' ')..sort()).join(' ');
    final sortedB = (b.split(' ')..sort()).join(' ');
    return JaroWinkler.similarity(sortedA, sortedB);
  }

  /// Build a [MatchResult] for two strings that are identical after
  /// normalisation (confidence = 1.0, isDuplicate = true).
  MatchResult _perfectMatch(String rawA, String rawB) {
    final normA = _normalize(rawA);
    final bool isAr = ArabicNormalizer.isPrimarilyArabic(normA);
    final code = isAr
        ? ArabicSoundex.encode(normA)
        : EnglishSoundex.encode(normA);

    return MatchResult(
      a: rawA,
      b: rawB,
      confidence: 1.0,
      levenshteinScore: 1.0,
      jaroWinklerScore: 1.0,
      soundexMatch: true,
      soundexA: code,
      soundexB: code,
      soundexScore: 1.0,
      tokenSetScore: 1.0,
      transliterationBonus: 0.0,
      isDuplicate: true,
    );
  }
}
