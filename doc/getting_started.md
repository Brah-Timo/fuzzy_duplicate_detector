# Getting Started

Step-by-step guide to integrating `fuzzy_duplicate_detector` into
your Dart or Flutter project.

---

## Installation

Add the dependency to your `pubspec.yaml`:

```yaml
dependencies:
  fuzzy_duplicate_detector: ^1.0.0
```

Then fetch:

```bash
dart pub get
# or
flutter pub get
```

---

## Import

```dart
import 'package:fuzzy_duplicate_detector/fuzzy_duplicate_detector.dart';
```

This single import exposes all public classes:
`FuzzyDedup`, `DedupConfig`, `AlgorithmWeights`, `MatchResult`,
`DuplicateGroup`, `Levenshtein`, `JaroWinkler`, `EnglishSoundex`,
`ArabicSoundex`, `ArabicNormalizer`, `LatinNormalizer`,
`Transliterator`, `TextNormalizer`.

---

## Scenario 1: Find duplicate groups in a list

```dart
final names = [
  'محمد علي',
  'محمد عَلي',      // diacritics variant
  'محمد عَلِي',     // more diacritics
  'أحمد',           // different name
  'احمد',           // Alef variant of أحمد
];

final groups = FuzzyDedup.find(names);

for (final g in groups) {
  print('Canonical : ${g.canonical}');
  print('Members   : ${g.members}');
  print('Confidence: ${g.confidencePercent}');
  print('');
}
// Output:
// Canonical : محمد علي
// Members   : [محمد علي, محمد عَلي, محمد عَلِي]
// Confidence: 97.3%
//
// Canonical : أحمد
// Members   : [أحمد, احمد]
// Confidence: 96.1%
```

---

## Scenario 2: Compare a single pair

```dart
final r = FuzzyDedup.compare('عبدالله', 'Abdullah');

print(r.confidencePercent);    // e.g. "78.4%"
print(r.isDuplicate);          // true (with default threshold 0.80,
                               //  may be false depending on weights)
print(r.transliterationBonus); // > 0.0  (cross-script bonus applied)
print(r.toDetailedString());
```

---

## Scenario 3: Deduplicate a list (keep canonicals only)

```dart
final raw = ['محمد علي', 'محمد عَلي', 'أحمد', 'احمد', 'خالد'];
final clean = FuzzyDedup.deduplicate(raw);
// ['محمد علي', 'أحمد', 'خالد']
```

---

## Scenario 4: High-precision mode (banking / KYC)

```dart
final groups = FuzzyDedup.find(
  customers,
  config: DedupConfig.strict,  // threshold = 0.92
);
```

---

## Scenario 5: Cross-script Arabic ↔ English matching

```dart
final groups = FuzzyDedup.find(
  names,
  config: DedupConfig.crossScript,
);
// threshold = 0.72, transliteration enabled,
// Soundex weight increased
```

---

## Scenario 6: One query against many candidates

```dart
import 'package:fuzzy_duplicate_detector/fuzzy_duplicate_detector.dart';
import 'package:fuzzy_duplicate_detector/src/scoring/confidence_calculator.dart';

final calc = ConfidenceCalculator.withDefaults();

final results = calc.rank('محمد', candidates);
// Sorted by confidence descending

final top5 = calc.topN('محمد', candidates, 5);

final dupesOnly = calc.duplicatesOf('محمد', candidates);
```

---

## Scenario 7: Build a duplicate map for a UI

```dart
final map = FuzzyDedup.findAsMap(names);
// { 'محمد علي': ['محمد عَلي', 'M.ALI'], 'أحمد': ['احمد'] }

map.forEach((canonical, variants) {
  print('$canonical has ${variants.length} duplicate(s): $variants');
});
```

---

## Scenario 8: Summary report

```dart
print(FuzzyDedup.groupSummary(names));
// Found 2 duplicate group(s) in 5 item(s):
//
//   Group 1  [avg: 97.3%]
//     Canonical : "محمد علي"
//     Duplicate : "محمد عَلي"  (97.3%)
//
//   Group 2  [avg: 96.1%]
//     Canonical : "أحمد"
//     Duplicate : "احمد"  (96.1%)
```

---

## Next steps

- Read [configuration.md](configuration.md) to tune the threshold
  and weights for your data
- Read [algorithms.md](algorithms.md) to understand the scoring
- Read [preprocessing.md](preprocessing.md) for Arabic normalisation
  details
- Read [benchmarks.md](benchmarks.md) for performance tips
