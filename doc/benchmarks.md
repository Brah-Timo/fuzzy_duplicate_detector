# Performance & Benchmarks

Performance characteristics and tuning guide for
`fuzzy_duplicate_detector`.

---

## Benchmark setup

The package ships with a benchmark in `benchmark/large_dataset_benchmark.dart`.

Run it with:

```bash
dart run benchmark/large_dataset_benchmark.dart
```

---

## Time complexity

| Mode | When | Complexity |
|------|------|------------|
| Full pairwise | `n < clusteringThreshold` | O(n² · L) |
| Soundex-blocked | `n ≥ clusteringThreshold` | O(n·L + Σ kᵢ²·L) |

Where:
- `n` = number of input strings
- `L` = average string length
- `kᵢ` = size of each Soundex bucket

With ~30 distinct Soundex codes, the blocked mode runs approximately
**30× faster** than full pairwise for Arabic/English names.

---

## Approximate throughput (reference machine)

These are rough estimates on a modern laptop (ARM M2, single thread).
Your results will vary.

| Dataset size | Mode | Time |
|-------------|------|------|
| 100 items | Full pairwise | < 5 ms |
| 500 items | Full pairwise | ~100 ms |
| 1 000 items | Soundex-blocked | ~50 ms |
| 5 000 items | Soundex-blocked | ~300 ms |
| 10 000 items | Soundex-blocked | ~1.2 s |

---

## Memory usage

- `UnionFind`: O(n) — two integer arrays of size n
- `GroupBuilder`: O(n² / k) — stores all pairwise `MatchResult` objects
  for pairs within the same Soundex bucket
- `MatchResult`: lightweight (12 scalar fields, ~100 bytes each)

For very large datasets (n > 50 000), consider processing in batches
or implementing a custom streaming approach.

---

## Tuning tips

### Reduce false positive noise

Increase `threshold` (0.85–0.92) to require higher confidence before
classifying a pair as duplicates.

### Speed up large datasets

Lower `clusteringThreshold` to start Soundex-blocked mode earlier:

```dart
const config = DedupConfig(clusteringThreshold: 200);
```

### Disable transliteration for monolingual datasets

If your data is entirely Arabic or entirely Latin, disable the
transliteration step:

```dart
const config = DedupConfig(enableTransliteration: false);
```

### Reduce preprocessing for clean data

If your database is already normalised (no diacritics, no Tatweel):

```dart
const config = DedupConfig(
  removeArabicDiacritics: false,  // already clean
  normalizeArabicAlef: true,       // still needed
);
```

---

## Single-pair comparison

`FuzzyDedup.compare()` and `ScoreCombiner.compare()` are very fast
for single pairs — typically < 0.1 ms per call.

Use `ConfidenceCalculator.rank()` for one-to-many lookup:

```dart
final calc = ConfidenceCalculator.withDefaults();
final results = calc.rank('محمد', candidates);  // sorted by confidence
```

This is O(n · L) where n is `candidates.length`.
