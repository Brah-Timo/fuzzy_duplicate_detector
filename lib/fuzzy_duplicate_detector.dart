/// fuzzy_duplicate_detector
///
/// An ultra-pro Dart/Flutter package for detecting fuzzy duplicate strings
/// using a multi-layer algorithm stack:
///
/// 1. **Normalisation** — Arabic diacritics, Alef variants, Latin accents
/// 2. **Phonetic**      — Arabic Soundex + English Soundex
/// 3. **Edit distance** — Levenshtein similarity
/// 4. **Prefix weight** — Jaro-Winkler similarity
/// 5. **Token order**   — Token-set ratio
/// 6. **Cross-script**  — Arabic ↔ Latin transliteration
///
/// All scores are fused into a single [MatchResult.confidence] value.
///
/// ## Quick start
/// ```dart
/// import 'package:fuzzy_duplicate_detector/fuzzy_duplicate_detector.dart';
///
/// final groups = FuzzyDedup.find([
///   'محمد علي', 'محمد عَلي', 'M.ALI', 'أحمد',
/// ]);
/// print(groups.first.canonical);           // محمد علي
/// print(groups.first.confidencePercent);   // e.g. 93.4%
/// ```
library fuzzy_duplicate_detector;

// ── Public API ─────────────────────────────────────────────────────────────

// Core
export 'src/core/fuzzy_dedup.dart';
export 'src/core/duplicate_group.dart';
export 'src/core/match_result.dart';

// Configuration
export 'src/config/dedup_config.dart';
export 'src/config/algorithm_weights.dart';

// Algorithms (exposed for advanced users & testing)
export 'src/algorithms/levenshtein.dart';
export 'src/algorithms/soundex.dart';
export 'src/algorithms/arabic_soundex.dart';
export 'src/algorithms/jaro_winkler.dart';

// Preprocessing (exposed for advanced users & testing)
export 'src/preprocessing/arabic_normalizer.dart';
export 'src/preprocessing/latin_normalizer.dart';
export 'src/preprocessing/transliterator.dart';
export 'src/preprocessing/text_normalizer.dart';
