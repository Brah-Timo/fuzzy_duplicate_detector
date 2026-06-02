# Preprocessing Guide

How `fuzzy_duplicate_detector` normalises Arabic and Latin text
before passing it to the similarity algorithms.

---

## Why preprocessing matters

Two names that refer to the same person can be written in dozens of
ways depending on keyboard layout, regional convention, or data entry
habits.  Without normalisation, none of the similarity algorithms
would reliably catch these variants.

---

## ArabicNormalizer

**File:** `lib/src/preprocessing/arabic_normalizer.dart`
**Class:** `ArabicNormalizer`

### Full pipeline

```dart
ArabicNormalizer.normalize(input)
```

Applies all steps below in order. Each step can be toggled:

```dart
ArabicNormalizer.normalize(
  input,
  zeroWidth:    true,  // remove ZWJ, ZWNJ, BOM, ZWS
  tatweel:      true,  // remove Tatweel ـ
  diacritics:   true,  // remove تشكيل
  alef:         true,  // أ إ آ ٱ → ا
  tehMarbuta:   true,  // ة → ه
  alefMaqsura:  true,  // ى → ي
  lowercase:    true,  // A → a
  collapseSpaces: true, // "a  b" → "a b"
)
```

### Step-by-step transformations

| Step | Transform | Example |
|------|-----------|---------|
| 1 | Remove zero-width chars | `\u200D` → `` |
| 2 | Remove Tatweel `ـ` | `مـحـمـد` → `محمد` |
| 3 | Remove diacritics | `مُحَمَّد` → `محمد` |
| 4 | Normalise Alef variants | `أحمد` → `احمد` |
| 5 | Normalise Teh Marbuta | `فاطمة` → `فاطمه` |
| 6 | Normalise Alef Maqsura | `مصطفى` → `مصطفي` |
| 7 | Lowercase | `AHMED` → `ahmed` |
| 8 | Collapse whitespace | `"a  b"` → `"a b"` |

### Individual methods

```dart
ArabicNormalizer.removeZeroWidth(input)
ArabicNormalizer.removeTatweel(input)
ArabicNormalizer.removeDiacritics(input)
ArabicNormalizer.normalizeAlef(input)
ArabicNormalizer.normalizeTehMarbuta(input)
ArabicNormalizer.normalizeAlefMaqsura(input)
```

### Script detection

```dart
ArabicNormalizer.isPrimarilyArabic(input)
// true if > 50% of non-space chars are in Arabic Unicode block

ArabicNormalizer.containsArabic(input)
// true if > 40% of non-space chars are Arabic
```

---

## LatinNormalizer

**File:** `lib/src/preprocessing/latin_normalizer.dart`
**Class:** `LatinNormalizer`

### Full pipeline

```dart
LatinNormalizer.normalize(input)
// → lowercase + remove accents + remove punctuation + collapse spaces
```

### Examples

```dart
LatinNormalizer.normalize('M.ALI');     // 'mali' ... wait
LatinNormalizer.normalize('M.ALI');     // → 'm ali' (punctuation → space)
LatinNormalizer.normalize('Müller');    // 'm ller'? No:
LatinNormalizer.removeAccents('Müller'); // 'Muller'
LatinNormalizer.normalize('JOHN  DOE'); // 'john doe'
LatinNormalizer.removeAccents('straße'); // 'strasse'  (ß → ss)
```

### Individual methods

```dart
LatinNormalizer.removeAccents(input)  // ä→a, ü→u, ß→ss, etc.
LatinNormalizer.normalize(input)      // full pipeline
```

---

## Transliterator

**File:** `lib/src/preprocessing/transliterator.dart`
**Class:** `Transliterator`

### Arabic → Latin

Converts Arabic letters to approximate Latin phonemes for
cross-script comparison.

```dart
Transliterator.arabicToLatin('محمد');     // → 'mhmd'
Transliterator.arabicToLatin('عبدالله'); // → 'abdallh'
Transliterator.arabicToLatin('فاطمة');   // → 'fatmh'
```

### Script detection

```dart
Transliterator.isArabic(input)  // > 50% Arabic chars
Transliterator.isLatin(input)   // > 50% Latin chars
Transliterator.isMixed(input)   // neither dominant
```

### Transliteration table philosophy

- Emphatic consonants map to plain equivalents:
  `ص→s`, `ض→d`, `ط→t`, `ظ→z`
- `ع` maps to `a` (pharyngeal fricative with no Latin equivalent)
- `ء` maps to empty string (glottal stop often silent)
- Digraphs: `ث→th`, `خ→kh`, `ذ→dh`, `غ→gh`, `ش→sh`

---

## TextNormalizer

**File:** `lib/src/preprocessing/text_normalizer.dart`
**Class:** `TextNormalizer`

Auto-detects the script and routes to the correct normaliser.

```dart
TextNormalizer.normalize('محمَّد عَلِي');   // Arabic  → 'محمد علي'
TextNormalizer.normalize('M.ALI');           // Latin   → 'm ali'
TextNormalizer.normalize('محمد Mohamed');   // Mixed   → Arabic pipeline
```

Useful as a single entry point when you do not know in advance which
script the input is in.

---

## Processing order in ScoreCombiner

When `ScoreCombiner.compare(a, b)` is called:

1. `_normalize(a)` is called:
   - If `Transliterator.isArabic(a)` → `ArabicNormalizer.normalize()`
   - Otherwise → `LatinNormalizer.normalize()`
2. Same for `b` → `normB`
3. If `normA == normB` → perfect match shortcut (confidence = 1.0)
4. Otherwise all algorithms run on `normA` / `normB`
