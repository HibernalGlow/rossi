import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/service/app_identity/freya_preferences.dart';

void main() {
  test('salvageFreyaPrefsJson keeps the valid prefix before a stale tail', () {
    final good = jsonEncode({
      'flutter.a': {'t': 'String', 'v': '{"a":1}'},
      'flutter.b': {'t': 'Int', 'v': 2},
    });
    final raw = '$good"flutter.reader_text_indent":2,"flutter.reader_letter_spacing":0.2}';
    Object? failure;
    try {
      jsonDecode(raw);
    } on FormatException catch (e) {
      failure = e;
    }
    expect(failure, isA<FormatException>());
    final out = salvageFreyaPrefsJson(raw, failure);
    expect(out.keys, containsAll(['flutter.a', 'flutter.b']));
  });

  test('salvageFreyaPrefsJson returns empty map for garbage', () {
    expect(salvageFreyaPrefsJson('not json', null), isEmpty);
  });
}
