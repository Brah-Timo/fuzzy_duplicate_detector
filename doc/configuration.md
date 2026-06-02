# Configuration Guide

How to tune `DedupConfig` and `AlgorithmWeights` for your use case.

---

## DedupConfig

```dart
const DedupConfig({
  double threshold               = 0.80,
  bool   removeArabicDiacritics  = true,
  bool   normalizeArabicAlef     = true,
  bool   normalizeArabicTehMarbuta = true,
  bool   normalizeArabicAlefMaqsura = true,
  bool   enableTransliteration   = true,
  AlgorithmWeights weights       = const AlgorithmWeights(),
  int    clusteringThreshold     = 500,
})
```

---

## Parameters explained

### `threshold` (double, default: 0.80)

Minimum confidence score required to classify a pair as duplicates.

| Value | Behaviour |
|-------|-----------|
| 0.92 | Near-identical spelling only |
| 0.80 | Good balance (default) |
| 0.65 | High recall; more false positives |

Use `DedupConfig.strict` (0.92) for regulated systems (banking, KYC)
where a false merge is costly.

Use `DedupConfig.lenient` (0.65) for exploratory analysis where you
will manually review results before acting.

---

### `removeArabicDiacritics` (bool, default: true)

When `true`, Arabic diacritical marks (تشكيل / حركات) are stripped
before comparison.

```dart
// With true (default):
//   'مُحَمَّد' → 'محمد'
//   'محمد عَلِي' → 'محمد علي'

// When to set false:
//   Classical Arabic text where diacritics carry semantic meaning
//   (rare in name databases)
```

---

### `normalizeArabicAlef` (bool, default: true)

Converts `أ`, `إ`, `آ`, `ٱ` to bare Alef `ا`.

```dart
// With true (default):
//   'أحمد' → 'احمد'  (matches 'احمد')
//   'إبراهيم' → 'ابراهيم'  (matches 'ابراهيم')
```

Set to `false` only if Alef variants carry semantic distinction in
your dataset (uncommon in name databases).

---

### `normalizeArabicTehMarbuta` (bool, default: true)

Converts `ة` to `ه`.

```dart
// 'فاطمة' → 'فاطمه'  (matches 'فاطمه')
```

Handles the common writing inconsistency in Arabic names.

---

### `normalizeArabicAlefMaqsura` (bool, default: true)

Converts `ى` to `ي`.

```dart
// 'مصطفى' → 'مصطفي'  (matches 'مصطفي')
```

Handles the Gulf vs Egyptian Arabic writing difference.

---

### `enableTransliteration` (bool, default: true)

When `true`, applies a cross-script phonetic bonus when one string is
Arabic and the other is Latin.

```dart
// Allows: 'محمد' ↔ 'Mohamed', 'Abdullah' ↔ 'عبدالله'
// Bonus: max +0.15 (capped so it complements, not dominates)
```

Set to `false` if your dataset is monolingual (all Arabic or all
English) for a small performance gain.

---

### `clusteringThreshold` (int, default: 500)

At or above this count, `GroupBuilder` switches from full O(n²)
pairwise comparison to Soundex-blocked mode.

| Mode | Condition | Accuracy | Speed |
|------|-----------|----------|-------|
| Full pairwise | `n < threshold` | Maximum | O(n²) |
| Soundex-blocked | `n ≥ threshold` | High (may miss cross-bucket dups) | ~O(n²/30²) |

**Increase** this value (e.g., 1000) if accuracy is critical and you
have a fast machine.

**Decrease** (e.g., 200) for faster processing on resource-constrained
environments.

---

## Built-in presets

### `DedupConfig.strict`

```dart
static const DedupConfig strict = DedupConfig(threshold: 0.92);
```

High precision, minimal false positives. Use when merging records
incorrectly is expensive (e.g., banking customer de-duplication).

### `DedupConfig.lenient`

```dart
static const DedupConfig lenient = DedupConfig(threshold: 0.65);
```

High recall, minimal false negatives. Use for initial exploration or
when a human will review results before merging.

### `DedupConfig.crossScript`

```dart
static const DedupConfig crossScript = DedupConfig(
  threshold: 0.72,
  enableTransliteration: true,
  weights: AlgorithmWeights(
    levenshtein: 0.25,
    jaroWinkler:  0.30,
    soundex:      0.25,
    tokenSet:     0.20,
  ),
);
```

Optimised for Arabic↔Latin name matching. Raises the weight of
Soundex (which handles phonetic cross-script similarity) and lowers
the threshold slightly.

---

## AlgorithmWeights

Tune the contribution of each algorithm in the final confidence score.

**Constraint:** all four values must sum exactly to 1.0 (enforced by
an `assert` in debug mode).

```dart
const AlgorithmWeights({
  double levenshtein = 0.35,
  double jaroWinkler = 0.30,
  double soundex     = 0.20,
  double tokenSet    = 0.15,
})
```

### When to increase `levenshtein`

- Dataset has mostly **typed** names with common spelling errors
- Names are short (≤ 5 characters)

### When to increase `jaroWinkler`

- Names share a **common prefix** pattern
- Short names where prefix is highly distinctive

### When to increase `soundex`

- Dataset is phonetically noisy (handwritten scanned records,
  phone-transcribed data)
- Matching across different transliteration conventions

### When to increase `tokenSet`

- Dataset has frequent **word-order swaps** (first name / last name
  inversion)
- Multi-word names without consistent ordering

---

## copyWith pattern

```dart
final myConfig = const DedupConfig().copyWith(
  threshold: 0.75,
  enableTransliteration: false,
);
```

---

## Custom weights example

```dart
// Phonetics-heavy for very noisy Arabic handwriting data
const config = DedupConfig(
  threshold: 0.70,
  weights: AlgorithmWeights(
    levenshtein: 0.20,
    jaroWinkler:  0.25,
    soundex:      0.40,
    tokenSet:     0.15,
  ),
);

// Or use the preset:
const config = DedupConfig(
  threshold: 0.70,
  weights: AlgorithmWeights.phoneticHeavy,
);
```
