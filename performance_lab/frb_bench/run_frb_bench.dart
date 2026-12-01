import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

typedef _EmptyNative = ffi.Int32 Function();
typedef _EmptyDart = int Function();
typedef _ScalarAddNative = ffi.Int64 Function(ffi.Int64, ffi.Int64);
typedef _ScalarAddDart = int Function(int, int);
typedef _SumI32VecNative = ffi.Int64 Function(ffi.Pointer<ffi.Int32>, ffi.Size);
typedef _SumI32VecDart = int Function(ffi.Pointer<ffi.Int32>, int);
typedef _PayloadBytesNative =
    ffi.Uint64 Function(ffi.Pointer<ffi.Uint8>, ffi.Size);
typedef _PayloadBytesDart = int Function(ffi.Pointer<ffi.Uint8>, int);
typedef _MallocNative = ffi.Pointer<ffi.Void> Function(ffi.Size);
typedef _MallocDart = ffi.Pointer<ffi.Void> Function(int);
typedef _FreeNative = ffi.Void Function(ffi.Pointer<ffi.Void>);
typedef _FreeDart = void Function(ffi.Pointer<ffi.Void>);

Future<void> main(List<String> args) async {
  final labRoot = _resolveLabRoot();
  final libPath = _argValue(args, '--lib') ?? _defaultLibPath(labRoot);
  final outPath = _argValue(args, '--output') ??
      '${labRoot.path}/reports/raw/frb_bench.json';
  final platform = _argValue(args, '--platform') ?? Platform.operatingSystem;

  final dylib = ffi.DynamicLibrary.open(libPath);
  final libc = ffi.DynamicLibrary.process();
  final malloc = libc.lookupFunction<_MallocNative, _MallocDart>('malloc');
  final free = libc.lookupFunction<_FreeNative, _FreeDart>('free');

  final emptyCall =
      dylib.lookupFunction<_EmptyNative, _EmptyDart>('perf_empty_call');
  final scalarAdd =
      dylib.lookupFunction<_ScalarAddNative, _ScalarAddDart>('perf_scalar_add');
  final sumI32Vec = dylib.lookupFunction<_SumI32VecNative, _SumI32VecDart>(
    'perf_sum_i32_vec',
  );
  final processPayload =
      dylib.lookupFunction<_PayloadBytesNative, _PayloadBytesDart>(
    'perf_process_payload_bytes',
  );
  final rgbaLuma =
      dylib.lookupFunction<_PayloadBytesNative, _PayloadBytesDart>(
    'perf_rgba_luma_mean',
  );

  final fixturesDir = Directory('${labRoot.path}/fixtures');
  final ints100k = Int32List.fromList(
    (jsonDecode(
      File('${fixturesDir.path}/collections/ints_100k.json').readAsStringSync(),
    ) as List<dynamic>)
        .cast<int>(),
  );
  final rgba512 =
      File('${fixturesDir.path}/images/rgba_512x512.bin').readAsBytesSync();

  final results = <Map<String, dynamic>>[];

  results.add(_measure(
    name: 'frb.empty_call_10k',
    module: 'frb',
    warmup: 5,
    iterations: 60,
    body: () {
      var acc = 0;
      for (var i = 0; i < 10000; i++) {
        acc += emptyCall();
      }
      return acc;
    },
  ));

  results.add(_measure(
    name: 'frb.scalar_add_10k',
    module: 'frb',
    warmup: 5,
    iterations: 60,
    body: () {
      var acc = 0;
      for (var i = 0; i < 10000; i++) {
        acc = scalarAdd(acc, i);
      }
      return acc;
    },
  ));

  for (final n in [1000, 10000, 100000]) {
    final slice = Int32List.sublistView(ints100k, 0, n);
    results.add(_measure(
      name: 'frb.vector_transfer_${n ~/ 1000}k',
      module: 'frb',
      warmup: 5,
      iterations: n >= 100000 ? 40 : 80,
      body: () {
        final ptr = malloc(n * 4).cast<ffi.Int32>();
        ptr.asTypedList(n).setAll(0, slice);
        final res = sumI32Vec(ptr, n);
        free(ptr.cast());
        return res;
      },
    ));
  }

  for (final mb in [1, 10]) {
    final byteLen = mb * 1024 * 1024;
    final payload = Uint8List(byteLen);
    for (var i = 0; i < byteLen; i += 4096) {
      payload[i] = i & 0xFF;
    }
    results.add(_measure(
      name: 'frb.large_payload_${mb}mb',
      module: 'frb',
      warmup: 2,
      iterations: mb == 10 ? 12 : 30,
      body: () {
        final ptr = malloc(byteLen).cast<ffi.Uint8>();
        ptr.asTypedList(byteLen).setAll(0, payload);
        final res = processPayload(ptr, byteLen);
        free(ptr.cast());
        return res;
      },
    ));
  }

  final batch10k = Int32List.sublistView(ints100k, 0, 10000);
  results.add(_measure(
    name: 'frb.batch_10k_single_call',
    module: 'frb',
    warmup: 5,
    iterations: 60,
    body: () {
      final ptr = malloc(10000 * 4).cast<ffi.Int32>();
      ptr.asTypedList(10000).setAll(0, batch10k);
      final res = sumI32Vec(ptr, 10000);
      free(ptr.cast());
      return res;
    },
  ));

  results.add(_measure(
    name: 'frb.single_10k_separate_calls',
    module: 'frb',
    warmup: 3,
    iterations: 30,
    body: () {
      var acc = 0;
      for (var i = 0; i < 10000; i++) {
        acc = scalarAdd(acc, batch10k[i]);
      }
      return acc;
    },
  ));

  results.add(_measure(
    name: 'frb.image_rgba_luma_512x512',
    module: 'frb',
    warmup: 5,
    iterations: 50,
    body: () {
      final ptr = malloc(rgba512.length).cast<ffi.Uint8>();
      ptr.asTypedList(rgba512.length).setAll(0, rgba512);
      final res = rgbaLuma(ptr, rgba512.length);
      free(ptr.cast());
      return res;
    },
  ));

  for (final workers in [1, 4, 8]) {
    results.add(await _measureAsync(
      name: 'frb.async_concurrency_${workers}w',
      module: 'concurrency',
      warmup: 1,
      iterations: 6,
      body: () async {
        final futures = List<Future<int>>.generate(
          workers,
          (_) => Isolate.run(() => _runNativeRgbaInIsolate(libPath, rgba512)),
        );
        final sums = await Future.wait(futures);
        return sums.reduce((a, b) => a + b);
      },
    ));
  }

  final report = {
    'suite': 'frb_bench',
    'platform': platform,
    'timestamp': DateTime.now().toUtc().toIso8601String(),
    'library': libPath,
    'peak_rss_mb': _round2(ProcessInfo.maxRss / (1024 * 1024)),
    'benchmarks': results,
  };

  final outFile = File(outPath);
  outFile.parent.createSync(recursive: true);
  outFile.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));
  stdout.writeln(
    'frb_bench completed: ${results.length} cases -> ${outFile.path}',
  );
}

int _runNativeRgbaInIsolate(String libPath, Uint8List rgba) {
  final dylib = ffi.DynamicLibrary.open(libPath);
  final libc = ffi.DynamicLibrary.process();
  final malloc = libc.lookupFunction<_MallocNative, _MallocDart>('malloc');
  final free = libc.lookupFunction<_FreeNative, _FreeDart>('free');
  final rgbaLuma =
      dylib.lookupFunction<_PayloadBytesNative, _PayloadBytesDart>(
    'perf_rgba_luma_mean',
  );
  final ptr = malloc(rgba.length).cast<ffi.Uint8>();
  ptr.asTypedList(rgba.length).setAll(0, rgba);
  final res = rgbaLuma(ptr, rgba.length);
  free(ptr.cast());
  return res;
}

Map<String, dynamic> _measure({
  required String name,
  required String module,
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
  return _summarize(name, module, samples, sink);
}

Future<Map<String, dynamic>> _measureAsync({
  required String name,
  required String module,
  required int warmup,
  required int iterations,
  required Future<Object?> Function() body,
}) async {
  Object? sink;
  for (var i = 0; i < warmup; i++) {
    sink = await body();
  }
  final samples = List<double>.filled(iterations, 0);
  final sw = Stopwatch();
  for (var i = 0; i < iterations; i++) {
    sw
      ..reset()
      ..start();
    sink = await body();
    sw.stop();
    samples[i] = sw.elapsedMicroseconds.toDouble();
  }
  return _summarize(name, module, samples, sink);
}

Map<String, dynamic> _summarize(
  String name,
  String module,
  List<double> samples,
  Object? sink,
) {
  samples.sort();
  final mean = samples.reduce((a, b) => a + b) / samples.length;
  final variance = samples.fold<double>(
        0.0,
        (acc, v) => acc + (v - mean) * (v - mean),
      ) /
      samples.length;
  double pct(double p) {
    final idx = ((samples.length - 1) * p).round().clamp(0, samples.length - 1);
    return samples[idx];
  }

  return {
    'name': name,
    'module': module,
    'unit': 'us',
    'iterations': samples.length,
    'mean_us': _round2(mean),
    'p50_us': _round2(pct(0.50)),
    'p95_us': _round2(pct(0.95)),
    'p99_us': _round2(pct(0.99)),
    'min_us': _round2(samples.first),
    'max_us': _round2(samples.last),
    'stddev_us': _round2(math.sqrt(variance)),
    'sink_hash': sink.hashCode & 0xFFFF,
  };
}

double _round2(double v) => (v * 100).roundToDouble() / 100.0;

Directory _resolveLabRoot() {
  final script = File.fromUri(Platform.script).parent.parent;
  if (Directory('${script.path}/fixtures').existsSync()) return script;
  return Directory('${Directory.current.path}/performance_lab');
}

String _defaultLibPath(Directory labRoot) {
  final ext = Platform.isMacOS
      ? 'dylib'
      : Platform.isWindows
          ? 'dll'
          : 'so';
  return '${labRoot.path}/rust_bench/target/release/libperf_rust_bench.$ext';
}

String? _argValue(List<String> args, String flag) {
  for (var i = 0; i < args.length - 1; i++) {
    if (args[i] == flag) return args[i + 1];
  }
  return null;
}
