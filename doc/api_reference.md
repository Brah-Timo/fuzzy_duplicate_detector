# API Reference

Complete reference for every public class, method, and property
exported by `fuzzy_duplicate_detector`.

---

## FuzzyDedup

**File:** `lib/src/core/fuzzy_dedup.dart`
**Import:** `package:fuzzy_duplicate_detector/fuzzy_duplicate_detector.dart`

Static-only class — the primary entry point for the package.
No instantiation needed.

---

### FuzzyDedup.find()

```dart
static List<DuplicateGroup> find(
  List<String> items, {
  DedupConfig config = const DedupConfig(),
})
```

Find all fuzzy-duplicate groups in `items`.

- Items with no duplicates are **not** included in the result.
- The list is sorted by average confidence **descending**.
- Uses `O(n²)` pairwise comparison for `n < config.clusteringThreshold`
  (default 500), and Soundex-blocked comparison for larger lists.

**Returns:** `List<DuplicateGroup>` — may be empty.

**Example:**
```dart
final groups = FuzzyDedup.find(names);
for (final g in groups) {
  print('${g.canonical}: ${g.members}');
}
```

---

### FuzzyDedup.compare()

```dart
static MatchResult compare(
  String a,
  String b, {
  DedupConfig config = const DedupConfig(),
})
```

Compare exactly two strings and return a detailed `MatchResult`.

Useful for debugging, building custom UI, or checking a single pair
without creating groups.

**Returns:** `MatchResult` with per-algorithm scores and a final
confidence value.

**Example:**
```dart
final r = FuzzyDedup.compare('Abdullah', 'عبدالله');
print(r.confidencePercent);   // e.g. "81.3%"
print(r.toDetailedString());  // full breakdown
```

---

### FuzzyDedup.findDuplicateItems()

```dart
static List<String> findDuplicateItems(
  List<String> items, {
  DedupConfig config = const DedupConfig(),
})
```

Returns a flat list of every string that belongs to at least one
duplicate group. Non-duplicate strings are excluded.

---

### FuzzyDedup.findUniqueItems()

```dart
static List<String> findUniqueItems(
  List<String> items, {
  DedupConfig config = const DedupConfig(),
})
```

Returns only the strings from `items` that appear in **no** duplicate
group.

---

### FuzzyDedup.findAsMap()

```dart
static Map<String, List<String>> findAsMap(
  List<String> items, {
  DedupConfig config = const DedupConfig(),
})
```

Returns a map of `canonical → list of non-canonical duplicates`.

**Example:**
```dart
final map = FuzzyDedup.findAsMap(names);
// { 'محمد علي': ['محمد عَلي', 'M.ALI'] }
map.forEach((canonical, dups) {
  print('Merge $dups into "$canonical"');
});
```

---

### FuzzyDedup.deduplicate()

```dart
static List<String> deduplicate(
  List<String> items, {
  DedupConfig config = const DedupConfig(),
})
```

Returns a deduplicated list where each duplicate group is replaced by
its canonical representative. Unique items are preserved in-order.

---

### FuzzyDedup.groupSummary()

```dart
static String groupSummary(
  List<String> items, {
  DedupConfig config = const DedupConfig(),
})
```

Returns a human-readable multi-line summary of all duplicate groups.

---

## MatchResult

**File:** `lib/src/core/match_result.dart`

Immutable result of comparing a single pair of strings.

| Property | Type | Description |
|----------|------|-------------|
| `a` | `String` | First input (unchanged) |
| `b` | `String` | Second input (unchanged) |
| `confidence` | `double` | Weighted fusion score [0.0–1.0] |
| `levenshteinScore` | `double` | Normalised edit-distance similarity |
| `jaroWinklerScore` | `double` | Jaro-Winkler similarity |
| `soundexScore` | `double` | Soundex similarity score |
| `soundexMatch` | `bool` | Whether Soundex codes match exactly |
| `soundexA` | `String` | Soundex code of normalised `a` |
| `soundexB` | `String` | Soundex code of normalised `b` |
| `tokenSetScore` | `double` | Token-set (word-order-free) similarity |
| `transliterationBonus` | `double` | Cross-script bonus (max +0.15) |
| `isDuplicate` | `bool` | `confidence >= threshold` |

**Computed helpers:**

| Method | Returns |
|--------|---------|
| `confidencePercent` | e.g. `"94.2%"` |
| `toString()` | Compact one-line summary |
| `toDetailedString()` | Multi-line debug report |

---

## DuplicateGroup

**File:** `lib/src/core/duplicate_group.dart`

A cluster of strings considered fuzzy duplicates of one another.

| Property | Type | Description |
|----------|------|-------------|
| `members` | `List<String>` | All strings in the group (≥ 2) |
| `canonical` | `String` | Longest member (most complete form) |
| `averageConfidence` | `double` | Avg pairwise confidence [0.0–1.0] |
| `pairwiseResults` | `List<MatchResult>` | All pair comparisons |

**Computed helpers:**

| Property | Type | Description |
|----------|------|-------------|
| `size` | `int` | Number of members |
| `confidencePercent` | `String` | e.g. `"91.8%"` |
| `nonCanonicalMembers` | `List<String>` | Members except canonical |
| `maxConfidence` | `double` | Highest pairwise score |
| `minConfidence` | `double` | Lowest pairwise score |
| `toDetailedString()` | `String` | Multi-line debug report |

---

## DedupConfig

**File:** `lib/src/config/dedup_config.dart`

Central configuration object. All parameters have sensible defaults.

See [configuration.md](configuration.md) for full details.

**Constructor:**
```dart
const DedupConfig({
  double threshold = 0.80,
  bool removeArabicDiacritics = true,
  bool normalizeArabicAlef = true,
  bool normalizeArabicTehMarbuta = true,
  bool normalizeArabicAlefMaqsura = true,
  bool enableTransliteration = true,
  AlgorithmWeights weights = const AlgorithmWeights(),
  int clusteringThreshold = 500,
})
```

**Built-in presets:**

| Preset | Threshold | Use case |
|--------|-----------|----------|
| `DedupConfig.strict` | 0.92 | Banking KYC, low false-positive tolerance |
| `DedupConfig.lenient` | 0.65 | Exploratory analysis, human review |
| `DedupConfig.crossScript` | 0.72 | Arabic↔Latin name matching |

---

## AlgorithmWeights

**File:** `lib/src/config/algorithm_weights.dart`

Per-algorithm contribution weights. All four values must sum to 1.0.

```dart
const AlgorithmWeights({
  double levenshtein = 0.35,
  double jaroWinkler = 0.30,
  double soundex     = 0.20,
  double tokenSet    = 0.15,
})
```

**Built-in presets:**

| Preset | lev | jw | sdx | tok | Best for |
|--------|-----|----|-----|-----|----------|
| default | 0.35 | 0.30 | 0.20 | 0.15 | General Arabic/English |
| `phoneticHeavy` | 0.20 | 0.25 | 0.40 | 0.15 | Very noisy data |
| `editDistanceHeavy` | 0.50 | 0.30 | 0.10 | 0.10 | Clean typed data |

---

## Algorithm classes (advanced)

These are exported for advanced users and testing. Normal usage goes
through `FuzzyDedup`.

| Class | Method | Description |
|-------|--------|-------------|
| `Levenshtein` | `distance(a, b)` | Raw edit distance |
| `Levenshtein` | `similarity(a, b)` | Normalised [0.0–1.0] |
| `JaroWinkler` | `jaro(a, b)` | Jaro score |
| `JaroWinkler` | `similarity(a, b)` | Jaro-Winkler score |
| `EnglishSoundex` | `encode(word)` | 4-char Soundex code |
| `EnglishSoundex` | `matches(a, b)` | Code equality |
| `EnglishSoundex` | `score(a, b)` | [0.0, 0.5, 1.0] |
| `ArabicSoundex` | `encode(word)` | 4-char Arabic Soundex |
| `ArabicSoundex` | `score(a, b)` | [0.0, 0.5, 0.75, 1.0] |
| `ArabicSoundex` | `encodeVerbose(word)` | Code + phonetic string |

---

## Preprocessing classes (advanced)

| Class | Key methods |
|-------|-------------|
| `ArabicNormalizer` | `normalize()`, `removeDiacritics()`, `normalizeAlef()` |
| `LatinNormalizer` | `normalize()`, `removeAccents()` |
| `Transliterator` | `arabicToLatin()`, `isArabic()`, `isLatin()` |
| `TextNormalizer` | `normalize()` — auto-detects script |
