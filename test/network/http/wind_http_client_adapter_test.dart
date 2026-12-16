import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/network/http/wind_http.dart';
import 'package:zephyr/network/http/wind_http_client_adapter.dart';

/// 只实现 `fetch` / `close` 的替身，把 `WindHttp` 换掉但保留真实适配层。
class _FakeWindHttp implements WindHttpClient {
  _FakeWindHttp(this.handler);

  final Future<FetchResponse> Function(
    String url, {
    String method,
    Map<String, String>? headers,
    Object? body,
    Map<String, dynamic>? query,
    Duration? timeout,
    bool? followRedirects,
  })
  handler;

  int calls = 0;
  bool closed = false;
  String? lastUrl;
  String? lastMethod;
  Map<String, String>? lastHeaders;
  Object? lastBody;

  @override
  Future<FetchResponse> fetch(
    String url, {
    String method = 'GET',
    Map<String, String>? headers,
    Object? body,
    Map<String, dynamic>? query,
    Duration? timeout,
    bool? followRedirects,
  }) {
    calls++;
    lastUrl = url;
    lastMethod = method;
    lastHeaders = headers;
    lastBody = body;
    return handler(
      url,
      method: method,
      headers: headers,
      body: body,
      query: query,
      timeout: timeout,
      followRedirects: followRedirects,
    );
  }

  @override
  void close() {
    closed = true;
  }
}

void main() {
  group('WindHttpAdapterClient', () {
    test('把 http.Request 转发给 WindHttp 并回填响应', () async {
      final fake = _FakeWindHttp((
        url, {
        method = 'GET',
        headers,
        body,
        query,
        timeout,
        followRedirects,
      }) async {
        return FetchResponse(
          status: 201,
          statusText: 'Created',
          url: url,
          headers: const {'content-type': 'application/json'},
          body: Uint8List.fromList(utf8.encode('{"ok":true}')),
        );
      });
      final client = WindHttpAdapterClient(windHttp: fake);

      final response = await client.get(
        Uri.parse('http://server.local:8080/api/v1/health?x=1'),
        headers: {'Accept': 'application/json'},
      );

      expect(fake.calls, 1);
      expect(fake.lastMethod, 'GET');
      expect(fake.lastUrl, 'http://server.local:8080/api/v1/health?x=1');
      expect(fake.lastHeaders?['Accept'], 'application/json');
      expect(response.statusCode, 201);
      expect(response.body, '{"ok":true}');
      expect(response.headers['content-type'], 'application/json');
      client.close();
    });

    test('请求体被完整传给 WindHttp', () async {
      final fake = _FakeWindHttp((
        url, {
        method = 'GET',
        headers,
        body,
        query,
        timeout,
        followRedirects,
      }) async {
        return FetchResponse(status: 200, url: url);
      });
      final client = WindHttpAdapterClient(windHttp: fake);

      await client.post(
        Uri.parse('http://a.b/x'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'a': 1}),
      );

      expect(fake.lastMethod, 'POST');
      expect(utf8.decode(fake.lastBody! as Uint8List), '{"a":1}');
      client.close();
    });

    test('非 2xx 作为响应返回而不是抛异常', () async {
      final fake = _FakeWindHttp((
        url, {
        method = 'GET',
        headers,
        body,
        query,
        timeout,
        followRedirects,
      }) async {
        throw FetchException(
          FetchResponse(
            status: 404,
            statusText: 'Not Found',
            url: url,
            body: Uint8List.fromList(utf8.encode('{"error":"missing"}')),
          ),
        );
      });
      final client = WindHttpAdapterClient(windHttp: fake);

      final response = await client.get(Uri.parse('http://a.b/x'));

      expect(response.statusCode, 404);
      expect(utf8.decode(response.bodyBytes), '{"error":"missing"}');
      client.close();
    });

    test('close 只在自建 WindHttp 时释放', () async {
      final fake = _FakeWindHttp((
        url, {
        method = 'GET',
        headers,
        body,
        query,
        timeout,
        followRedirects,
      }) async {
        return FetchResponse(status: 200, url: url);
      });
      WindHttpAdapterClient(windHttp: fake).close();
      expect(fake.closed, isFalse, reason: '注入的 WindHttp 由调用方负责');
    });
  });
}
