# fuzzy_duplicate_detector — Package Overview

A Dart/Flutter package for detecting fuzzy duplicate strings using a
multi-algorithm scoring pipeline optimised for Arabic and English names.

---

## Why this package?

Name deduplication in Arabic/English databases is harder than it looks:

| Challenge | Example |
|-----------|---------|
| Diacritics | `محمد عَلِي` vs `محمد علي` |
| Alef variants | `أحمد` vs `احمد` |
| Teh Marbuta | `فاطمة` vs `فاطمه` |
| Alef Maqsura | `مصطفى` vs `مصطفي` |
| Word order | `علي محمد` vs `محمد علي` |
| Cross-script | `محمد` vs `Mohamed` |
| Typos | `Abdullah` vs `Abdallah` |

`fuzzy_duplicate_detector` handles all of these in a single call.

---

## Architecture at a glance

```
Input strings
     │
     ▼
┌─────────────────────────────────────────────────────┐
│  Preprocessing layer                                │
│  ├── ArabicNormalizer  (diacritics, Alef, Teh …)   │
│  ├── LatinNormalizer   (accents, punctuation)       │
│  └── Transliterator    (Arabic → Latin phonemes)   │
└────────────────────────┬────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────┐
│  Algorithm layer                                    │
│  ├── Levenshtein      (edit-distance similarity)   │
│  ├── JaroWinkler      (prefix-weighted similarity) │
│  ├── ArabicSoundex    (Arabic phonetic encoding)   │
│  └── EnglishSoundex   (English phonetic encoding)  │
└────────────────────────┬────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────┐
│  Scoring layer                                      │
│  ├── ScoreCombiner    (weighted fusion)             │
│  └── ConfidenceCalculator (batch helpers)          │
└────────────────────────┬────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────┐
│  Clustering layer                                   │
│  ├── UnionFind        (transitive grouping)         │
│  └── GroupBuilder     (pairwise + soundex-blocked)  │
└────────────────────────┬────────────────────────────┘
                         │
                         ▼
             List<DuplicateGroup>
```

---

## Quick install

```yaml
# pubspec.yaml
dependencies:
  fuzzy_duplicate_detector: ^1.0.0
```

```bash
dart pub get
```

---

## Quick start

```dart
import 'package:fuzzy_duplicate_detector/fuzzy_duplicate_detector.dart';

void main() {
  // Find all duplicate groups in a list
  final groups = FuzzyDedup.find([
    'محمد علي',
    'محمد عَلي',   // diacritics variant
    'M.ALI',       // cross-script + punctuation
    'أحمد',        // different name — should NOT group
  ]);

  for (final g in groups) {
    print('Canonical: ${g.canonical}');
    print('Members  : ${g.members}');
    print('Confidence: ${g.confidencePercent}');
    print('');
  }
}
```

Expected output:
```
Canonical: محمد علي
Members  : [محمد علي, محمد عَلي, M.ALI]
Confidence: 91.2%
```

---

## Further reading

| Document | Description |
|----------|-------------|
| [api_reference.md](api_reference.md) | Full public API docs |
| [algorithms.md](algorithms.md) | How each algorithm works |
| [configuration.md](configuration.md) | DedupConfig & AlgorithmWeights |
| [preprocessing.md](preprocessing.md) | Arabic & Latin normalisation |
| [clustering.md](clustering.md) | UnionFind & GroupBuilder |
| [benchmarks.md](benchmarks.md) | Performance characteristics |
| [changelog.md](../CHANGELOG.md) | Version history |
