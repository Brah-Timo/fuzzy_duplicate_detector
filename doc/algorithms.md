# Algorithms

Technical documentation for each algorithm used in the scoring pipeline.

---

## 1. Levenshtein Distance

**File:** `lib/src/algorithms/levenshtein.dart`
**Class:** `Levenshtein`

### What it measures

The minimum number of single-character edits (insertions, deletions,
substitutions) required to transform string `a` into string `b`.

### Normalised similarity

```
similarity = 1.0 - (distance / max(len(a), len(b)))
```

Range: `[0.0 → 1.0]`

### Example

```dart
Levenshtein.distance('kitten', 'sitting'); // 3
Levenshtein.similarity('kitten', 'sitting'); // 0.571
Levenshtein.distance('محمد', 'محمود'); // 2
```

### Implementation

Uses the classic Wagner-Fischer dynamic programming algorithm.
Space complexity: O(min(m, n)) — uses two rows instead of full matrix.
Time complexity: O(m × n).

### Strengths

- Excellent for catching **typos** and **spelling mistakes**
- Works on any Unicode text (Arabic, Latin, mixed)
- Well-defined and widely understood

### Limitations

- Does not reward **prefix matches** (Jaro-Winkler does)
- Does not handle **word-order swaps** (token-set ratio does)
- Pure character-level — no phonetic awareness

---

## 2. Jaro-Winkler Similarity

**File:** `lib/src/algorithms/jaro_winkler.dart`
**Class:** `JaroWinkler`

### Jaro score

```
jaro(s1, s2) = (m/|s1| + m/|s2| + (m - t/2)/m) / 3
```

Where:
- `m` = number of matching characters
- `t` = number of transpositions ÷ 2
- A character from `s1` matches one from `s2` if they are the same and
  not farther apart than `⌊max(|s1|, |s2|) / 2⌋ - 1` positions.

### Jaro-Winkler boost

```
jw(s1, s2) = jaro + (l × p × (1 - jaro))
```

Where:
- `l` = length of common prefix (up to 4 characters)
- `p` = scaling factor (default: 0.1; must satisfy `l × p ≤ 0.25`)

### Examples

```dart
JaroWinkler.similarity('MARTHA', 'MARHTA'); // ≈ 0.961
JaroWinkler.similarity('محمد', 'محمود');    // ≈ 0.877
JaroWinkler.jaro('MARTHA', 'MARHTA');       // ≈ 0.944
```

### Strengths

- Excellent for **short strings** like names
- Heavily rewards **common prefix** — important for Arabic names
  where the first letter/root is the most distinctive part
- Well-studied for record linkage

### Limitations

- Less accurate for long strings
- Does not handle word-order variation

---

## 3. Arabic Soundex

**File:** `lib/src/algorithms/arabic_soundex.dart`
**Class:** `ArabicSoundex`

### Purpose

Standard English Soundex cannot handle Arabic because:
1. Arabic uses a different Unicode block (U+0600–U+06FF)
2. Arabic is a consonantal script — short vowels are usually omitted
3. Arabic has phonemes with no Latin equivalent (ع، خ، ح، غ، ق)

Arabic Soundex maps Arabic consonants to 10 phonetic groups based on
articulation point.

### Phonetic groups

| Code | Arabic letters | Phonetic class |
|------|---------------|----------------|
| 0 | ا و ي ء أ إ آ ؤ ئ ى | Vowels / weak consonants |
| 1 | ب | Labial bilabial stop |
| 2 | ت ث ط ظ | Dental / emphatic stops |
| 3 | ج | Palatal affricate |
| 4 | ح خ | Laryngeal / uvular fricatives |
| 5 | د ذ ض | Dental / emphatic |
| 6 | ر ز | Rhotic / sibilant |
| 7 | س ش ص | Sibilants / emphatic sibilant |
| 8 | ع غ ف ق ك | Pharyngeal / velar |
| 9 | ل م ن ه | Sonorants / laryngeal |

Group 0 (vowels / weak consonants) is discarded after recording the
first character.

### Algorithm steps

1. **Normalise** — remove diacritics, normalise Alef variants, Teh
   Marbuta, Alef Maqsura, Tatweel, zero-width chars.
2. **Keep first character** as-is (prefix anchor).
3. **Map** each subsequent character to its phonetic group digit.
4. **Suppress** consecutive identical codes.
5. **Discard** group-0 codes.
6. **Pad / truncate** to exactly 4 characters total.

### Examples

```dart
ArabicSoundex.encode('محمد');    // 'م950'
ArabicSoundex.encode('مـُحَمَّد'); // 'م950'  (same after normalisation)
ArabicSoundex.encode('مصطفى');  // 'م720'
ArabicSoundex.encode('مصطفي');  // 'م720'  (ى == ي after normalise)
```

### Score function

| Matching prefix length | Score |
|-----------------------|-------|
| Full 4-char match | 1.00 |
| 3 chars match | 0.75 |
| 2 chars match | 0.50 |
| Less than 2 | 0.00 |

---

## 4. English Soundex

**File:** `lib/src/algorithms/soundex.dart`
**Class:** `EnglishSoundex`

### Standard Russell & Odell (1918, revised 1922)

Produces a 4-character code: uppercase letter + 3 digits.
Implements the US National Archives vowel-separator rule.

### Examples

```dart
EnglishSoundex.encode('Robert');   // 'R163'
EnglishSoundex.encode('Rupert');   // 'R163'  (same)
EnglishSoundex.encode('Mohamed');  // 'M530'
EnglishSoundex.encode('Muhammad'); // 'M530'  (same)
```

### Score function

| Match | Score |
|-------|-------|
| Exact code match | 1.00 |
| First 2 chars match | 0.50 |
| Otherwise | 0.00 |

---

## 5. Token-Set Ratio

**Implemented in:** `ScoreCombiner._tokenSetRatio()`

### Purpose

Handles **word-order swaps**: `"علي محمد"` vs `"محمد علي"` should
score near 1.0.

### Algorithm

```
tokens_a = split(a, ' ')
tokens_b = split(b, ' ')
sorted_a = sort(tokens_a).join(' ')
sorted_b = sort(tokens_b).join(' ')
score = JaroWinkler(sorted_a, sorted_b)
```

### Example

```dart
// 'علي محمد' → sorted → 'علي محمد'  (Arabic sort)
// 'محمد علي' → sorted → 'علي محمد'
// JaroWinkler('علي محمد', 'علي محمد') = 1.0
```

---

## 6. Transliteration Bonus

**Implemented in:** `ScoreCombiner.compare()` (Step 5)

### Purpose

Allows cross-script matching: `"محمد"` vs `"Mohamed"`.

### Algorithm

1. Detect whether `a` and `b` are in **different scripts**.
2. If so, transliterate the Arabic string to Latin phonemes using
   `Transliterator.arabicToLatin()`.
3. Compute `JaroWinkler(latinA, latinB)`.
4. Apply a capped bonus: `bonus = cross_score × 0.15`

The bonus is intentionally small (max +0.15) so that it **complements**
but never **dominates** the other scores.

### Example

```dart
// 'محمد' → arabicToLatin → 'mhmd'
// 'Mohamed' → LatinNormalizer → 'mohamed'
// JaroWinkler('mhmd', 'mohamed') ≈ 0.78
// bonus = 0.78 × 0.15 ≈ 0.117
```

---

## Score fusion formula

```
confidence =
    weights.levenshtein × levenshteinScore
  + weights.jaroWinkler × jaroWinklerScore
  + weights.soundex     × soundexScore
  + weights.tokenSet    × tokenSetScore
  + transliterationBonus

confidence = clamp(confidence, 0.0, 1.0)
isDuplicate = confidence >= config.threshold
```

Default weights: `lev=0.35, jw=0.30, sdx=0.20, tok=0.15`
