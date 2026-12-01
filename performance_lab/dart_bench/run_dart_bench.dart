import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Pure Dart microbenchmark suite for Rossi Performance Lab.
/// Zero external package dependencies so it runs identically in VM & AOT modes.
void main(List<String> args) {
  final labRoot = _resolveLabRoot();
  final outPath = _argValue(args, '--output') ??
      '${labRoot.path}/reports/raw/dart_bench.json';
  final platform = _argValue(args, '--platform') ?? Platform.operatingSystem;

  final fixturesDir = Directory('${labRoot.path}/fixtures');
  final json1kb =
      File('${fixturesDir.path}/json/payload_1kb.json').readAsStringSync();
  final json100kb =
      File('${fixturesDir.path}/json/payload_100kb.json').readAsStringSync();
  final json2mb =
      File('${fixturesDir.path}/json/payload_2mb.json').readAsStringSync();
  final ints100k = (jsonDecode(
    File('${fixturesDir.path}/collections/ints_100k.json').readAsStringSync(),
  ) as List<dynamic>)
      .cast<int>();
  final rgba512 =
      File('${fixturesDir.path}/images/rgba_512x512.bin').readAsBytesSync();

  final results = <Map<String, dynamic>>[];

  // 1. JSON Parsing
  results.add(_measure(
    name: 'dart.json_parse_1kb',
    module: 'dart',
    unit: 'us',
    warmup: 20,
    iterations: 200,
    body: () {
      final decoded = jsonDecode(json1kb) as Map<String, dynamic>;
      return (decoded['items'] as List).length;
    },
  ));

  results.add(_measure(
    name: 'dart.json_parse_100kb',
    module: 'dart',
    unit: 'us',
    warmup: 5,
    iterations: 60,
    body: () {
      final decoded = jsonDecode(json100kb) as Map<String, dynamic>;
      return (decoded['items'] as List).length;
    },
  ));

  results.add(_measure(
    name: 'dart.json_parse_2mb',
    module: 'dart',
    unit: 'us',
    warmup: 2,
    iterations: 12,
    body: () {
      final decoded = jsonDecode(json2mb) as Map<String, dynamic>;
      return (decoded['items'] as List).length;
    },
  ));

  // 2. List & Sort/Filter Operations (10K & 100K)
  final ints10k = ints100k.sublist(0, 10000);
  results.add(_measure(
    name: 'dart.list_sort_filter_10k',
    module: 'dart',
    unit: 'us',
    warmup: 5,
    iterations: 50,
    body: () {
      final filtered = <int>[];
      for (var i = 0; i < ints10k.length; i++) {
        final v = ints10k[i];
        if ((v & 1) == 0 && v > 250000) filtered.add(v);
      }
      filtered.sort();
      return filtered.length;
    },
  ));

  results.add(_measure(
    name: 'dart.list_sort_filter_100k',
    module: 'dart',
    unit: 'us',
    warmup: 2,
    iterations: 15,
    body: () {
      final filtered = <int>[];
      for (var i = 0; i < ints100k.length; i++) {
        final v = ints100k[i];
        if ((v & 1) == 0 && v > 250000) filtered.add(v);
      }
      filtered.sort();
      return filtered.length;
    },
  ));

  // 3. Map Lookup (100K entries, 10K lookups)
  final lookupMap = <int, int>{
    for (var i = 0; i < ints100k.length; i++) ints100k[i]: i,
  };
  results.add(_measure(
    name: 'dart.map_lookup_10k_in_100k',
    module: 'dart',
    unit: 'us',
    warmup: 10,
    iterations: 80,
    body: () {
      var hits = 0;
      for (var i = 0; i < 10000; i++) {
        final v = lookupMap[ints10k[i]];
        if (v != null) hits += v;
      }
      return hits;
    },
  ));

  // 4. Synthetic RGBA Image Processing (512x512 = 1MB) — simulates trim/ambient scan
  results.add(_measure(
    name: 'dart.image_rgba_luma_512x512',
    module: 'dart',
    unit: 'us',
    warmup: 5,
    iterations: 50,
    body: () {
      var sum = 0;
      for (var i = 0; i < rgba512.length; i += 4) {
        sum += (rgba512[i] * 77 + rgba512[i + 1] * 150 + rgba512[i + 2] * 29) >>
            8;
      }
      return sum;
    },
  ));

  // 5. Pure Dart Vector Sum (100K i32 — baseline for FRB comparison)
  final vec100k = Int32List.fromList(ints100k);
  results.add(_measure(
    name: 'dart.vector_sum_100k',
    module: 'dart',
    unit: 'us',
    warmup: 10,
    iterations: 100,
    body: () {
      var sum = 0;
      for (var i = 0; i < vec100k.length; i++) {
        sum += vec100k[i];
      }
      return sum;
    },
  ));

  // 6. Memory / Allocation pressure (50K map objects)
  final rssBefore = ProcessInfo.currentRss;
  results.add(_measure(
    name: 'dart.memory_alloc_50k_maps',
    module: 'memory',
    unit: 'us',
    warmup: 2,
    iterations: 10,
    body: () {
      final list = List<Map<String, Object>>.generate(
        50000,
        (i) => {'id': i, 'title': 'comic_$i', 'score': i % 5},
        growable: false,
      );
      return list.length;
    },
  ));
  final rssAfter = ProcessInfo.currentRss;

  final report = {
    'suite': 'dart_bench',
    'platform': platform,
    'timestamp': DateTime.now().toUtc().toIso8601String(),
    'dart_version': Platform.version.split(' ').first,
    'rss_before_mb': _round2(rssBefore / (1024 * 1024)),
    'rss_after_mb': _round2(rssAfter / (1024 * 1024)),
    'peak_rss_mb': _round2(ProcessInfo.maxRss / (1024 * 1024)),
    'benchmarks': results,
  };

  final outFile = File(outPath);
  outFile.parent.createSync(recursive: true);
  outFile.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));
  stdout.writeln(
    'dart_bench completed: ${results.length} cases -> ${outFile.path}',
  );
}

Map<String, dynamic> _measure({
  required String name,
  required String module,
  required String unit,
  required int warmup,
  required int iterations,
  required Object? Function() body,
}) {
  Object? sink;
  for (var i = 0; i < warmup; i++) {
    sink = body();
  }
  final samples = List<double>.filled(iterations, 0);
  final sw = Stopwatch();
  for (var i = 0; i < iterations; i++) {
    sw
      ..reset()
      ..start();
    sink = body();
    sw.stop();
    samples[i] = sw.elapsedMicroseconds.toDouble();
  }
  samples.sort();
  final mean = samples.reduce((a, b) => a + b) / samples.length;
  final variance = samples.fold<double>(
        0.0,
        (acc, v) => acc + (v - mean) * (v - mean),
      ) /
      samples.length;
  return {
    'name': name,
    'module': module,
    'unit': unit,
    'iterations': iterations,
    'mean_us': _round2(mean),
    'p50_us': _round2(_percentile(samples, 0.50)),
    'p95_us': _round2(_percentile(samples, 0.95)),
    'p99_us': _round2(_percentile(samples, 0.99)),
    'min_us': _round2(samples.first),
    'max_us': _round2(samples.last),
    'stddev_us': _round2(math.sqrt(variance)),
    'sink_hash': sink.hashCode & 0xFFFF,
  };
}

double _percentile(List<double> sorted, double p) {
  if (sorted.isEmpty) return 0;
  final idx = ((sorted.length - 1) * p).round().clamp(0, sorted.length - 1);
  return sorted[idx];
}

double _round2(double v) => (v * 100).roundToDouble() / 100.0;

Directory _resolveLabRoot() {
  final script = File.fromUri(Platform.script).parent.parent;
  if (Directory('${script.path}/fixtures').existsSync()) return script;
  return Directory('${Directory.current.path}/performance_lab');
}

String? _argValue(List<String> args, String flag) {
  for (var i = 0; i < args.length - 1; i++) {
    if (args[i] == flag) return args[i + 1];
  }
  return null;
}
