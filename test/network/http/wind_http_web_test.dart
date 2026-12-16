import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zephyr/network/http/wind_http_web.dart';

/// 记录一次被浏览器实现发出的请求。
class _Recorded {
  _Recorded(this.request, this.body);

  final http.BaseRequest request;
  final List<int> body;

  String get url => request.url.toString();
  String get method => request.method;
  Map<String, String> get headers => request.headers;
  String get textBody => utf8.decode(body, allowMalformed: true);
}

/// 可断言 `close()` 的 `http.Client` 替身。
class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient(this.handler);

  final Future<http.Response> Function(http.BaseRequest request) handler;
  final List<_Recorded> requests = <_Recorded>[];
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final bytes = await request.finalize().toBytes();
    requests.add(_Recorded(request, bytes));
    final response = await handler(request);
    return http.StreamedResponse(
      http.ByteStream.fromBytes(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
      reasonPhrase: response.reasonPhrase,
      request: request,
    );
  }

  @override
  void close() {
    closed = true;
    super.close();
  }
}

void main() {
  group('URL 与查询参数', () {
    test('相对路径按 baseUrl 拼出绝对地址，查询参数合并去重', () async {
      final client = _FakeHttpClient(
        (_) async => http.Response(
          '{}',
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final wind = WindHttp(
        baseUrl: 'http://server.local:8080/api/v1/',
        httpClient: client,
      );

      await wind.fetch('/plugins?q=old&keep=1', query: {'q': 2, 'r': 'x y'});

      final recorded = client.requests.single;
      expect(recorded.method, 'GET');
      expect(
        recorded.url,
        startsWith('http://server.local:8080/api/v1/plugins?'),
      );
      final uri = Uri.parse(recorded.url);
      expect(uri.queryParameters['q'], '2');
      expect(uri.queryParameters['keep'], '1');
      expect(uri.queryParameters['r'], 'x y');
      // Uri 默认会把空格编码成 %20；确认没退化成 form 编码的 `+`。
      expect(uri.query, contains('r=x%20y'));
      wind.close();
    });

    test('绝对地址不被 baseUrl 干扰', () async {
      final client = _FakeHttpClient((_) async => http.Response('ok', 200));
      final wind = WindHttp(baseUrl: 'http://base', httpClient: client);

      await wind.fetch('https://other.example/x');

      expect(client.requests.single.url, 'https://other.example/x');
      wind.close();
    });
  });

  group('请求头', () {
    test('默认头与单次头合并，同名（大小写不同）被覆盖', () async {
      final client = _FakeHttpClient((_) async => http.Response('', 204));
      final wind = WindHttp(
        headers: {'Accept': 'application/json', 'X-Trace': 'default'},
        httpClient: client,
      );

      await wind.fetch(
        'http://a.b/x',
        headers: {'x-trace': 'override', 'X-Extra': 'v'},
      );

      final headers = client.requests.single.headers;
      expect(headers['Accept'], 'application/json');
      expect(headers['X-Extra'], 'v');
      // 只有一份 trace 头，值是覆盖后的。
      final traceKeys = headers.keys.where(
        (key) => key.toLowerCase() == 'x-trace',
      );
      expect(traceKeys.length, 1);
      expect(headers[traceKeys.single], 'override');
      wind.close();
    });

    test('浏览器禁止的请求头被静默过滤，不发也不抛错', () async {
      final client = _FakeHttpClient((_) async => http.Response('', 200));
      final wind = WindHttp(httpClient: client);

      await wind.fetch(
        'http://a.b/x',
        headers: {
          'User-Agent': 'Breeze/1.0',
          'Referer': 'http://a.b',
          'Host': 'a.b',
          'Origin': 'http://a.b',
          'Cookie': 'a=1',
          'Content-Length': '0',
          'Connection': 'keep-alive',
          'Accept-Encoding': 'gzip',
          'Sec-Fetch-Mode': 'cors',
          'Proxy-Authorization': 'x',
          'X-Kept': 'yes',
        },
      );

      final headers = client.requests.single.headers;
      for (final forbidden in const [
        'user-agent',
        'referer',
        'host',
        'origin',
        'cookie',
        'content-length',
        'connection',
        'accept-encoding',
        'sec-fetch-mode',
        'proxy-authorization',
      ]) {
        expect(
          headers.keys.map((key) => key.toLowerCase()),
          isNot(contains(forbidden)),
          reason: '$forbidden should be filtered out',
        );
      }
      expect(headers['X-Kept'], 'yes');
      wind.close();
    });

    test('原生专用开关被接受并忽略', () async {
      final client = _FakeHttpClient((_) async => http.Response('', 200));
      final wind = WindHttp(
        noProxy: true,
        httpProxy: 'http://127.0.0.1:7890',
        dangerAcceptInvalidCerts: true,
        userAgent: 'Breeze/1.0',
        connectTimeout: const Duration(seconds: 1),
        httpClient: client,
      );

      await wind.fetch('http://a.b/x');
      expect(client.requests.single.url, 'http://a.b/x');
      wind.close();
    });
  });

  group('请求体', () {
    test('JSON 对象编码成 UTF-8 并补默认 Content-Type', () async {
      final client = _FakeHttpClient((_) async => http.Response('', 200));
      final wind = WindHttp(httpClient: client);

      await wind.fetch('http://a.b/x', method: 'post', body: {'k': '中'});

      final recorded = client.requests.single;
      expect(recorded.method, 'POST');
      expect(recorded.textBody, '{"k":"中"}');
      expect(
        recorded.headers['content-type'],
        'application/json; charset=utf-8',
      );
      wind.close();
    });

    test('字符串与字节原样发送', () async {
      final client = _FakeHttpClient((_) async => http.Response('', 200));
      final wind = WindHttp(httpClient: client);

      await wind.fetch('http://a.b/x', method: 'PUT', body: 'raw');
      expect(client.requests.single.textBody, 'raw');

      await wind.fetch('http://a.b/y', method: 'PUT', body: [1, 2, 3]);
      expect(client.requests.last.body, [1, 2, 3]);
      wind.close();
    });
  });

  group('响应与错误', () {
    test('2xx 返回内容透传，header 大小写不敏感', () async {
      final client = _FakeHttpClient(
        (_) async => http.Response(
          '{"a":1}',
          200,
          headers: {'content-type': 'application/json', 'X-ETag': 'v1'},
        ),
      );
      final wind = WindHttp(httpClient: client);

      final response = await wind.fetch('http://a.b/x');

      expect(response.status, 200);
      expect(response.ok, isTrue);
      expect(response.redirected, isFalse);
      expect(response.url, 'http://a.b/x');
      expect(response.json, {'a': 1});
      expect(response.header('content-type'), 'application/json');
      expect(response.header('x-etag'), 'v1');
      wind.close();
    });

    test('非 2xx 抛 FetchException 且保留响应体', () async {
      final client = _FakeHttpClient(
        (_) async => http.Response('boom', 404, headers: {'x': '1'}),
      );
      final wind = WindHttp(httpClient: client);

      await expectLater(
        wind.fetch('http://a.b/x'),
        throwsA(
          isA<FetchException>()
              .having((e) => e.status, 'status', 404)
              .having((e) => e.url, 'url', 'http://a.b/x')
              .having((e) => e.response.header('x'), 'header', '1')
              .having((e) => e.bodyPreview, 'preview', 'boom'),
        ),
      );
      wind.close();
    });

    test('WindHttp.direct 与普通客户端的出站行为一致', () async {
      final direct = WindHttp.direct(
        httpClient: _FakeHttpClient((_) async => http.Response('ok', 200)),
      );
      expect((await direct.fetch('http://a.b/x')).text, 'ok');
      direct.close();
    });
  });

  group('下载与关闭', () {
    test('download 抛 UnsupportedError 且不触网', () async {
      final client = _FakeHttpClient((_) async => http.Response('', 200));
      final wind = WindHttp(httpClient: client);

      await expectLater(
        wind.download('http://a.b/x', '/tmp/x'),
        throwsA(
          isA<UnsupportedError>().having(
            (e) => e.message,
            'message',
            'Web 端不支持直接流式写入本地路径',
          ),
        ),
      );
      expect(client.requests, isEmpty);
      wind.close();
    });

    test('close 是幂等的，且不关闭注入进来的 client', () async {
      final injected = _FakeHttpClient((_) async => http.Response('', 200));
      final wind = WindHttp(httpClient: injected);
      wind.close();
      wind.close();
      expect(injected.closed, isFalse, reason: '注入的 client 由调用方负责');
    });
  });

  test('MockClient 也能作为浏览器实现的后端', () async {
    final wind = WindHttp(
      httpClient: MockClient(
        (request) async => http.Response.bytes(utf8.encode('pong'), 200),
      ),
    );
    expect((await wind.fetch('http://a.b/x')).text, 'pong');
    wind.close();
  });
}
