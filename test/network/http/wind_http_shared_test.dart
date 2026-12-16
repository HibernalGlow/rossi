import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/network/http/wind_http_shared.dart';

/// `WindHttp` 的平台无关类型与工具：响应快照、异常、URL / 查询 / body 编解码。
void main() {
  group('FetchResponse', () {
    test('ok 按状态码推导，text / json 解码 UTF-8', () {
      final body = Uint8List.fromList(utf8.encode('{"a":1,"b":"中"}'));
      final response = FetchResponse(
        status: 200,
        statusText: 'OK',
        url: 'https://example.com/api',
        headers: const {'Content-Type': 'application/json'},
        body: body,
      );

      expect(response.ok, isTrue);
      expect(response.text, '{"a":1,"b":"中"}');
      expect(response.json, {'a': 1, 'b': '中'});
      expect(response.statusText, 'OK');
      expect(response.redirected, isFalse);
      // 显式传入时优先于状态码推导。
      expect(FetchResponse(status: 204, ok: false).ok, isFalse);
    });

    test('空 body 时 json 返回 null', () {
      final response = FetchResponse(status: 200);
      expect(response.body, isEmpty);
      expect(response.text, '');
      expect(response.json, isNull);
    });

    test('header 大小写不敏感', () {
      final response = FetchResponse(
        status: 200,
        headers: const {'Content-Type': 'text/plain', 'X-ETag': 'v1'},
      );
      expect(response.header('content-type'), 'text/plain');
      expect(response.header('CONTENT-TYPE'), 'text/plain');
      expect(response.header('x-etag'), 'v1');
      expect(response.header('missing'), isNull);
    });

    test('ensureOk 只对非 2xx 抛 FetchException', () {
      FetchResponse(status: 200).ensureOk();
      FetchResponse(status: 204).ensureOk();
      expect(
        () => FetchResponse(status: 404).ensureOk(),
        throwsA(isA<FetchException>()),
      );
      expect(
        () => FetchResponse(status: 500).ensureOk(),
        throwsA(isA<FetchException>()),
      );
    });
  });

  group('FetchException', () {
    test('携带完整响应并把正文压成一行摘要', () {
      final body = Uint8List.fromList(utf8.encode('boom\n\nsecond   line'));
      final response = FetchResponse(
        status: 502,
        statusText: 'Bad Gateway',
        url: 'https://example.com/x',
        body: body,
      );
      final error = FetchException(response);

      expect(error.status, 502);
      expect(error.statusText, 'Bad Gateway');
      expect(error.url, 'https://example.com/x');
      expect(error.response, same(response));
      expect(error.bodyPreview, 'boom second line');
      expect(error.toString(), contains('HTTP 502 Bad Gateway'));
      expect(error.toString(), contains('boom second line'));
    });

    test('超长正文截断到 300 字符并加省略号', () {
      final text = 'a' * 400;
      final error = FetchException(
        FetchResponse(status: 500, body: Uint8List.fromList(utf8.encode(text))),
      );
      expect(error.bodyPreview.length, 301);
      expect(error.bodyPreview.endsWith('…'), isTrue);
    });
  });

  group('resolveWindHttpUrl', () {
    test('http / https 绝对地址原样返回', () {
      expect(
        resolveWindHttpUrl('http://base', 'https://a.b/c'),
        'https://a.b/c',
      );
      expect(resolveWindHttpUrl('http://base', ' http://a.b '), 'http://a.b');
    });

    test('没有 baseUrl 时原样返回', () {
      expect(resolveWindHttpUrl('', '/api/v1/health'), '/api/v1/health');
    });

    test('baseUrl 尾部斜杠被去掉，按是否以 / 开头拼接', () {
      expect(resolveWindHttpUrl('http://a.b/', '/x'), 'http://a.b/x');
      expect(resolveWindHttpUrl('http://a.b///', 'x'), 'http://a.b/x');
      expect(resolveWindHttpUrl('http://a.b/c/', '/x'), 'http://a.b/c/x');
      expect(resolveWindHttpUrl('http://a.b/c', 'x'), 'http://a.b/c/x');
    });
  });

  group('mergeWindHttpQuery', () {
    test('保留既有参数，同名被覆盖，空格按 RFC 3986 转义', () {
      final uri = mergeWindHttpQuery(Uri.parse('https://a.b/p?q=1&keep=2'), {
        'q': 2,
        'r': 'x y',
      });
      expect(uri.queryParameters['q'], '2');
      expect(uri.queryParameters['keep'], '2');
      expect(uri.queryParameters['r'], 'x y');
      expect(uri.query, contains('r=x%20y'));
    });

    test('没有 query 时原样返回', () {
      final base = Uri.parse('https://a.b/p?q=1');
      expect(mergeWindHttpQuery(base, null), base);
      expect(mergeWindHttpQuery(base, const {}), base);
    });

    test('null 值按空串处理（与 Rust 侧 toString 一致）', () {
      final uri = mergeWindHttpQuery(Uri.parse('https://a.b/p'), {'x': null});
      expect(uri.queryParameters['x'], '');
    });
  });

  group('stringifyWindHttpQuery / encodeWindHttpBody', () {
    test('查询参数转字符串表', () {
      expect(stringifyWindHttpQuery(null), isNull);
      expect(stringifyWindHttpQuery(const {}), isNull);
      expect(stringifyWindHttpQuery({'a': 1, 'b': true, 'c': null}), {
        'a': '1',
        'b': 'true',
        'c': '',
      });
    });

    test('二进制 / 字符串原样转字节，不补 Content-Type', () {
      final headers = <String, String>{};
      final bytes = Uint8List.fromList([1, 2, 3]);
      expect(encodeWindHttpBody(bytes, headers), bytes);
      expect(encodeWindHttpBody(const [9, 8], headers), [9, 8]);
      expect(encodeWindHttpBody('hi', headers), utf8.encode('hi'));
      expect(headers, isEmpty);
      expect(encodeWindHttpBody(null, headers), isNull);
    });

    test('JSON 对象按 UTF-8 编码并补默认 Content-Type', () {
      final headers = <String, String>{};
      final encoded = encodeWindHttpBody({'中': 1}, headers);
      expect(utf8.decode(encoded!), '{"中":1}');
      expect(headers['Content-Type'], 'application/json; charset=utf-8');
    });

    test('已有 Content-Type 时不被覆盖', () {
      final headers = <String, String>{'Content-Type': 'application/json'};
      encodeWindHttpBody({'a': 1}, headers);
      expect(headers['Content-Type'], 'application/json');
    });
  });
}
