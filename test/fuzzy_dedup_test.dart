import 'package:fuzzy_duplicate_detector/fuzzy_duplicate_detector.dart';
import 'package:fuzzy_duplicate_detector/src/clustering/union_find.dart';
import 'package:test/test.dart';

void main() {
  // ══════════════════════════════════════════════════════════════════════════
  // FuzzyDedup — high-level API
  // ══════════════════════════════════════════════════════════════════════════

  group('FuzzyDedup.compare()', () {
    test('identical strings → confidence 1.0', () {
      final r = FuzzyDedup.compare('محمد علي', 'محمد علي');
      expect(r.confidence, closeTo(1.0, 0.001));
      expect(r.isDuplicate, isTrue);
    });

    test('same name with diacritics → high confidence', () {
      final r = FuzzyDedup.compare(
        'محمد عَلِي',
        'محمد علي',
        config: const DedupConfig(threshold: 0.80),
      );
      expect(r.confidence, greaterThan(0.80));
      expect(r.isDuplicate, isTrue);
    });

    test('Alef variant normalization (أحمد vs احمد)', () {
      final r = FuzzyDedup.compare('أحمد', 'احمد');
      expect(r.confidence, greaterThan(0.90));
    });

    test('Alef Maqsura (مصطفى vs مصطفي)', () {
      final r = FuzzyDedup.compare('مصطفى', 'مصطفي');
      expect(r.confidence, greaterThan(0.92));
    });

    test('Teh Marbuta (فاطمة vs فاطمه)', () {
      final r = FuzzyDedup.compare('فاطمة', 'فاطمه');
      expect(r.confidence, greaterThan(0.90));
    });

    test('word-order swap → token-set catches it', () {
      final r = FuzzyDedup.compare('علي محمد', 'محمد علي');
      expect(r.tokenSetScore, greaterThan(0.80));
      expect(r.confidence, greaterThan(0.70));
    });

    test('cross-script Arabic↔Latin (transliteration)', () {
      final r = FuzzyDedup.compare(
        'محمد',
        'Mohamed',
        config: const DedupConfig(
          threshold: 0.55,
          enableTransliteration: true,
        ),
      );
      expect(r.transliterationBonus, greaterThan(0.0));
      expect(r.isDuplicate, isTrue);
    });

    test('completely different names → low confidence', () {
      final r = FuzzyDedup.compare('محمد', 'خالد');
      expect(r.confidence, lessThan(0.60));
      expect(r.isDuplicate, isFalse);
    });

    test('empty strings → confidence 1.0 (both empty = identical)', () {
      final r = FuzzyDedup.compare('', '');
      expect(r.confidence, closeTo(1.0, 0.001));
    });

    test('one empty → low confidence', () {
      final r = FuzzyDedup.compare('محمد', '');
      expect(r.confidence, lessThan(0.30));
    });

    test('toDetailedString() produces non-empty output', () {
      final r = FuzzyDedup.compare('Ahmed', 'أحمد');
      expect(r.toDetailedString(), isNotEmpty);
      expect(r.toDetailedString(), contains('CONFIDENCE'));
    });
  });

  // ══════════════════════════════════════════════════════════════════════════
  // FuzzyDedup.find()
  // ══════════════════════════════════════════════════════════════════════════

  group('FuzzyDedup.find()', () {
    test('groups diacritics variants together', () {
      final groups = FuzzyDedup.find(
        ['محمد علي', 'محمد عَلي', 'محمد عَلِي'],
      );
      expect(groups, isNotEmpty);
      expect(groups.first.members.length, equals(3));
    });

    test('empty list → empty result', () {
      expect(FuzzyDedup.find([]), isEmpty);
    });

    test('single item → empty result', () {
      expect(FuzzyDedup.find(['محمد']), isEmpty);
    });

    test('all unique names → no groups', () {
      // These are phonetically very different
      final groups = FuzzyDedup.find(
        ['محمد', 'خالد', 'سعد', 'نورة'],
        config: const DedupConfig(threshold: 0.85),
      );
      expect(groups.where((g) => g.size > 1).length, equals(0));
    });

    test('strict config misses weak matches', () {
      final lenient =
          FuzzyDedup.find(['عمر', 'عمرو'], config: DedupConfig.lenient);
      final strict =
          FuzzyDedup.find(['عمر', 'عمرو'], config: DedupConfig.strict);
      expect(lenient.length, greaterThanOrEqualTo(strict.length));
    });

    test('canonical is the longest member', () {
      final groups = FuzzyDedup.find(['محمد علي', 'محمد عَلي', 'م.علي']);
      expect(groups.first.canonical.length,
          greaterThanOrEqualTo(groups.first.members.fold<int>(
              0, (m, s) => s.length > m ? s.length : m) - 1));
    });

    test('group summary is non-empty', () {
      final summary = FuzzyDedup.groupSummary(['محمد علي', 'محمد عَلي']);
      expect(summary, isNotEmpty);
      expect(summary, contains('Group'));
    });
  });

  // ══════════════════════════════════════════════════════════════════════════
  // FuzzyDedup.findAsMap() / deduplicate() / findUniqueItems()
  // ══════════════════════════════════════════════════════════════════════════

  group('FuzzyDedup utility methods', () {
    final names = ['محمد علي', 'محمد عَلي', 'خالد', 'أحمد'];

    test('findAsMap() returns canonical → non-canonical duplicates', () {
      final map = FuzzyDedup.findAsMap(names);
      // At least محمد علي / محمد عَلي should group
      expect(map, isNotEmpty);
      expect(map.values.first, isNotEmpty);
    });

    test('deduplicate() reduces the list', () {
      final clean = FuzzyDedup.deduplicate(names);
      expect(clean.length, lessThanOrEqualTo(names.length));
    });

    test('findUniqueItems() excludes duplicate-group members', () {
      final unique = FuzzyDedup.findUniqueItems(names);
      final dupItems = FuzzyDedup.findDuplicateItems(names);
      for (final u in unique) {
        expect(dupItems.contains(u), isFalse);
      }
    });
  });

  // ══════════════════════════════════════════════════════════════════════════
  // Arabic Normalizer
  // ══════════════════════════════════════════════════════════════════════════

  group('ArabicNormalizer', () {
    test('removes diacritics (فَتْحَة، ضَمَّة، شَدَّة)', () {
      expect(ArabicNormalizer.removeDiacritics('مُحَمَّد'), equals('محمد'));
    });

    test('normalises Alef variants to ا', () {
      expect(ArabicNormalizer.normalizeAlef('أحمد'), equals('احمد'));
      expect(ArabicNormalizer.normalizeAlef('إبراهيم'), equals('ابراهيم'));
      expect(ArabicNormalizer.normalizeAlef('آمنة'), equals('امنة'));
    });

    test('normalises Teh Marbuta ة → ه', () {
      expect(ArabicNormalizer.normalizeTehMarbuta('فاطمة'), equals('فاطمه'));
    });

    test('normalises Alef Maqsura ى → ي', () {
      expect(ArabicNormalizer.normalizeAlefMaqsura('مصطفى'), equals('مصطفي'));
    });

    test('removes Tatweel ـ', () {
      expect(ArabicNormalizer.removeTatweel('مـحـمـد'), equals('محمد'));
    });

    test('full pipeline produces clean output', () {
      final result = ArabicNormalizer.normalize('مُحَمَّد عَلِي');
      expect(result, equals('محمد علي'));
    });

    test('isPrimarilyArabic detects Arabic text', () {
      expect(ArabicNormalizer.isPrimarilyArabic('محمد'), isTrue);
      expect(ArabicNormalizer.isPrimarilyArabic('Mohamed'), isFalse);
    });
  });

  // ══════════════════════════════════════════════════════════════════════════
  // Latin Normalizer
  // ══════════════════════════════════════════════════════════════════════════

  group('LatinNormalizer', () {
    test('removes accents (ä → a, ü → u)', () {
      expect(LatinNormalizer.removeAccents('Müller'), equals('Muller'));
      expect(LatinNormalizer.removeAccents('café'), equals('cafe'));
    });

    test('removes punctuation (M.ALI → m ali)', () {
      expect(LatinNormalizer.normalize('M.ALI'), equals('m ali'));
    });

    test('collapses multiple spaces', () {
      expect(LatinNormalizer.normalize('John   Doe'), equals('john doe'));
    });

    test('handles empty string', () {
      expect(LatinNormalizer.normalize(''), equals(''));
    });

    test('ß → ss', () {
      expect(LatinNormalizer.removeAccents('straße'), equals('strasse'));
    });
  });

  // ══════════════════════════════════════════════════════════════════════════
  // Transliterator
  // ══════════════════════════════════════════════════════════════════════════

  group('Transliterator', () {
    test('isArabic correctly identifies Arabic', () {
      expect(Transliterator.isArabic('محمد'), isTrue);
      expect(Transliterator.isArabic('Mohamed'), isFalse);
    });

    test('arabicToLatin produces non-empty Latin output', () {
      final result = Transliterator.arabicToLatin('محمد');
      expect(result, isNotEmpty);
      expect(result, isNot(contains('م')));
    });

    test('arabicToLatin for عبدالله', () {
      final result = Transliterator.arabicToLatin('عبدالله');
      expect(result.toLowerCase(), contains('b'));
      expect(result.toLowerCase(), contains('d'));
    });
  });

  // ══════════════════════════════════════════════════════════════════════════
  // Levenshtein
  // ══════════════════════════════════════════════════════════════════════════

  group('Levenshtein', () {
    test('identical strings → distance 0', () {
      expect(Levenshtein.distance('kitten', 'kitten'), equals(0));
    });

    test('kitten → sitting = 3', () {
      expect(Levenshtein.distance('kitten', 'sitting'), equals(3));
    });

    test('empty strings', () {
      expect(Levenshtein.distance('', ''), equals(0));
      expect(Levenshtein.distance('abc', ''), equals(3));
      expect(Levenshtein.distance('', 'abc'), equals(3));
    });

    test('similarity: identical = 1.0', () {
      expect(Levenshtein.similarity('hello', 'hello'), closeTo(1.0, 1e-9));
    });

    test('similarity: one empty = 0.0', () {
      expect(Levenshtein.similarity('', 'abc'), closeTo(0.0, 1e-9));
    });

    test('Arabic edit distance (محمد vs محمود)', () {
      final d = Levenshtein.distance('محمد', 'محمود');
      // محمد (4 chars: م،ح،م،د) → محمود (5 chars: م،ح،م،و،د)
      // = 1 insertion (insert و before د)
      expect(d, equals(1));
    });

    test('similarity is in [0.0, 1.0]', () {
      final s = Levenshtein.similarity('abcdef', 'xyz');
      expect(s, greaterThanOrEqualTo(0.0));
      expect(s, lessThanOrEqualTo(1.0));
    });
  });

  // ══════════════════════════════════════════════════════════════════════════
  // English Soundex
  // ══════════════════════════════════════════════════════════════════════════

  group('EnglishSoundex', () {
    test('Robert and Rupert share Soundex code', () {
      expect(
        EnglishSoundex.encode('Robert'),
        equals(EnglishSoundex.encode('Rupert')),
      );
    });

    test('code is exactly 4 characters', () {
      for (final w in ['Smith', 'Lee', 'Ashcraft', 'A']) {
        expect(EnglishSoundex.encode(w).length, equals(4));
      }
    });

    test('Mohamed and Muhammad share phonetic prefix', () {
      final a = EnglishSoundex.encode('Mohamed');
      final b = EnglishSoundex.encode('Muhammad');
      // Both start with M5
      expect(a[0], equals('M'));
      expect(b[0], equals('M'));
    });

    test('empty input → 0000', () {
      expect(EnglishSoundex.encode(''), equals('0000'));
    });

    test('matches() is symmetric', () {
      expect(
        EnglishSoundex.matches('Smith', 'Smythe'),
        equals(EnglishSoundex.matches('Smythe', 'Smith')),
      );
    });
  });

  // ══════════════════════════════════════════════════════════════════════════
  // Arabic Soundex
  // ══════════════════════════════════════════════════════════════════════════

  group('ArabicSoundex', () {
    test('code is exactly 4 characters', () {
      for (final w in ['محمد', 'عبدالله', 'م', 'فاطمة']) {
        expect(ArabicSoundex.encode(w).length, equals(4));
      }
    });

    test('مصطفى and مصطفي produce same code', () {
      expect(
        ArabicSoundex.encode('مصطفى'),
        equals(ArabicSoundex.encode('مصطفي')),
      );
    });

    test('diacritics do not change code', () {
      expect(
        ArabicSoundex.encode('مُحَمَّد'),
        equals(ArabicSoundex.encode('محمد')),
      );
    });

    test('empty input → 0000', () {
      expect(ArabicSoundex.encode(''), equals('0000'));
    });

    test('encodeVerbose returns code and phonetic string', () {
      final v = ArabicSoundex.encodeVerbose('محمد');
      expect(v.code.length, equals(4));
      expect(v.phoneticString, isNotEmpty);
    });

    test('score(): exact match = 1.0', () {
      expect(ArabicSoundex.score('محمد', 'محمد'), closeTo(1.0, 1e-9));
    });
  });

  // ══════════════════════════════════════════════════════════════════════════
  // Jaro-Winkler
  // ══════════════════════════════════════════════════════════════════════════

  group('JaroWinkler', () {
    test('identical strings → 1.0', () {
      expect(JaroWinkler.similarity('MARTHA', 'MARTHA'), closeTo(1.0, 1e-9));
    });

    test('MARTHA vs MARHTA ≈ 0.961', () {
      expect(JaroWinkler.similarity('MARTHA', 'MARHTA'), greaterThan(0.95));
    });

    test('empty strings → 0.0', () {
      expect(JaroWinkler.similarity('', 'abc'), closeTo(0.0, 1e-9));
      expect(JaroWinkler.similarity('abc', ''), closeTo(0.0, 1e-9));
    });

    test('jaro() ≤ similarity() always', () {
      const pairs = [
        ['hello', 'world'],
        ['محمد', 'محمود'],
        ['abc', 'abcd'],
      ];
      for (final p in pairs) {
        final j = JaroWinkler.jaro(p[0], p[1]);
        final jw = JaroWinkler.similarity(p[0], p[1]);
        expect(jw, greaterThanOrEqualTo(j - 1e-9));
      }
    });

    test('result in [0.0, 1.0]', () {
      final s = JaroWinkler.similarity('completely', 'different');
      expect(s, greaterThanOrEqualTo(0.0));
      expect(s, lessThanOrEqualTo(1.0));
    });
  });

  // ══════════════════════════════════════════════════════════════════════════
  // AlgorithmWeights
  // ══════════════════════════════════════════════════════════════════════════

  group('AlgorithmWeights', () {
    test('default weights sum to 1.0', () {
      const w = AlgorithmWeights();
      final sum = w.levenshtein + w.jaroWinkler + w.soundex + w.tokenSet;
      expect(sum, closeTo(1.0, 1e-9));
    });

    test('phoneticHeavy preset sum to 1.0', () {
      const w = AlgorithmWeights.phoneticHeavy;
      final sum = w.levenshtein + w.jaroWinkler + w.soundex + w.tokenSet;
      expect(sum, closeTo(1.0, 1e-9));
    });
  });

  // ══════════════════════════════════════════════════════════════════════════
  // UnionFind
  // ══════════════════════════════════════════════════════════════════════════

  group('UnionFind', () {
    test('initially all elements are in separate sets', () {
      final uf = UnionFind(5);
      expect(uf.setCount, equals(5));
    });

    test('union(0,1) merges two sets', () {
      final uf = UnionFind(5);
      uf.union(0, 1);
      expect(uf.connected(0, 1), isTrue);
      expect(uf.connected(0, 2), isFalse);
    });

    test('transitive grouping works', () {
      final uf = UnionFind(5);
      uf.union(0, 1);
      uf.union(1, 2);
      expect(uf.connected(0, 2), isTrue);
      expect(uf.connected(0, 3), isFalse);
    });

    test('getGroups() covers all elements', () {
      final uf = UnionFind(4);
      uf.union(0, 1);
      final groups = uf.getGroups();
      final allIndices =
          groups.values.expand((List<int> e) => e).toSet();
      expect(allIndices, equals({0, 1, 2, 3}));
    });

    test('getDuplicateGroups() excludes singletons', () {
      final uf = UnionFind(4);
      uf.union(0, 1);
      final dupGroups = uf.getDuplicateGroups();
      for (final members in dupGroups.values) {
        expect(members.length, greaterThan(1));
      }
    });
  });

  // ══════════════════════════════════════════════════════════════════════════
  // DedupConfig
  // ══════════════════════════════════════════════════════════════════════════

  group('DedupConfig', () {
    test('default threshold is 0.80', () {
      expect(const DedupConfig().threshold, closeTo(0.80, 1e-9));
    });

    test('strict preset threshold is 0.92', () {
      expect(DedupConfig.strict.threshold, closeTo(0.92, 1e-9));
    });

    test('lenient preset threshold is 0.65', () {
      expect(DedupConfig.lenient.threshold, closeTo(0.65, 1e-9));
    });

    test('copyWith overrides only specified fields', () {
      const base = DedupConfig();
      final copy = base.copyWith(threshold: 0.75);
      expect(copy.threshold, closeTo(0.75, 1e-9));
      expect(copy.removeArabicDiacritics, equals(base.removeArabicDiacritics));
    });
  });
}
