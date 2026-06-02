// ignore_for_file: avoid_print
import 'package:benchmark_harness/benchmark_harness.dart';
import 'package:fuzzy_duplicate_detector/fuzzy_duplicate_detector.dart';

// ════════════════════════════════════════════════════════════════════════════
// Benchmark 1 — 50 Arabic names (full O(n²))
// ════════════════════════════════════════════════════════════════════════════
class SmallArabicBenchmark extends BenchmarkBase {
  SmallArabicBenchmark() : super('FuzzyDedup.find()  50  Arabic  names  [O(n²)]');

  static final _names = List.generate(50, (i) => 'محمد عبدالله $i');

  @override
  void run() {
    FuzzyDedup.find(_names);
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Benchmark 2 — 200 Arabic names (O(n²), near threshold boundary)
// ════════════════════════════════════════════════════════════════════════════
class MediumArabicBenchmark extends BenchmarkBase {
  MediumArabicBenchmark()
      : super('FuzzyDedup.find() 200  Arabic  names  [O(n²)]');

  static final _names = List.generate(200, (i) {
    // 10 distinct name bases × 20 copies each (many true duplicates)
    final base = _baseNames[i % _baseNames.length];
    return i % 2 == 0 ? base : '$base ${i ~/ 10}';
  });

  static const _baseNames = [
    'محمد علي', 'عبدالله سعد', 'خالد الأحمد', 'فيصل ناصر',
    'سارة الزهراني', 'نورة بنت سعيد', 'أحمد يوسف', 'عمر الشريف',
    'فاطمة حمد', 'منى إبراهيم',
  ];

  @override
  void run() {
    FuzzyDedup.find(_names);
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Benchmark 3 — 1000 names (Soundex-blocked O(n log n))
// ════════════════════════════════════════════════════════════════════════════
class LargeArabicBenchmark extends BenchmarkBase {
  LargeArabicBenchmark()
      : super('FuzzyDedup.find() 1000 Arabic  names  [Soundex-blocked]');

  static final _names = List.generate(1000, (i) {
    // 50 distinct bases × 20 copies each
    const bases = [
      'محمد',  'أحمد',   'خالد',   'سعد',    'عمر',
      'علي',   'حسن',    'يوسف',   'إبراهيم','عبدالله',
      'نورة',  'سارة',   'فاطمة',  'منى',    'ليلى',
      'سلمى',  'هند',    'رنا',    'دانة',   'غدير',
      'فيصل',  'ناصر',   'جاسم',   'بدر',    'طارق',
      'ماهر',  'زياد',   'وليد',   'باسل',   'نبيل',
      'كريم',  'سامي',   'رامي',   'تامر',   'هاني',
      'عادل',  'جمال',   'حازم',   'رضا',    'شريف',
      'منير',  'مازن',   'ياسر',   'عصام',   'حسام',
      'إيمان', 'نادية',  'سوسن',   'هالة',   'رشا',
    ];
    final base = bases[i % bases.length];
    // Introduce slight variation in ~30% of items
    if (i % 3 == 0 && base.length > 3) {
      return '${base}ي'; // append ي as a minor variant
    }
    return base;
  });

  @override
  void run() {
    FuzzyDedup.find(
      _names,
      config: const DedupConfig(clusteringThreshold: 200),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Benchmark 4 — Single pair comparison throughput
// ════════════════════════════════════════════════════════════════════════════
class SinglePairBenchmark extends BenchmarkBase {
  SinglePairBenchmark()
      : super('FuzzyDedup.compare()  single Arabic pair throughput');

  static const _a = 'محمد عبدالله الأحمدي';
  static const _b = 'مـُحَمَّد عَبْدُالله الأحمدي';

  @override
  void run() {
    FuzzyDedup.compare(_a, _b);
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Benchmark 5 — Cross-script transliteration overhead
// ════════════════════════════════════════════════════════════════════════════
class TransliterationBenchmark extends BenchmarkBase {
  TransliterationBenchmark()
      : super('FuzzyDedup.compare()  Arabic↔Latin with transliteration');

  static const _config = DedupConfig(enableTransliteration: true);

  static const _pairs = [
    ('محمد', 'Mohamed'),
    ('عبدالله', 'Abdullah'),
    ('فاطمة', 'Fatima'),
    ('نورة', 'Nora'),
    ('خالد', 'Khaled'),
  ];

  @override
  void run() {
    for (final (a, b) in _pairs) {
      FuzzyDedup.compare(a, b, config: _config);
    }
  }
}

// ════════════════════════════════════════════════════════════════════════════
// main()
// ════════════════════════════════════════════════════════════════════════════
void main() {
  print('');
  print('fuzzy_duplicate_detector — Performance Benchmark');
  print('═══════════════════════════════════════════════════');
  print('');
  print('  Scores are in microseconds (µs) per run.');
  print('  Lower = faster.');
  print('');

  SmallArabicBenchmark().report();
  MediumArabicBenchmark().report();
  LargeArabicBenchmark().report();
  SinglePairBenchmark().report();
  TransliterationBenchmark().report();

  print('');
  print('Benchmark complete.');
}
