import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/plugin/plugin_runtime_bridge.dart';
import 'package:zephyr/plugin/plugin_runtime_bridge_server.dart';

import 'support/fake_breeze_server.dart';

/// Web 端插件桥：所有调用转发到 `POST /api/v1/plugins/{uuid}/call`。
void main() {
  late FakeBreezeServer server;
  late BreezeServerClient client;
  late ServerPluginRuntimeBridge bridge;

  setUp(() {
    server = FakeBreezeServer();
    client = BreezeServerClient(
      baseUrl: 'http://127.0.0.1:8080',
      httpClient: server.client,
    );
    bridge = ServerPluginRuntimeBridge(client: client);
  });

  tearDown(() => client.close());

  test('实现与原生桥接口同名同签名', () {
    expect(bridge, isA<PluginRuntimeBridge>());
  });

  test('taskCall 把服务端 JSON data 原样编码成 UTF-8 字节', () async {
    server.onPluginCall = (_) => httpJsonResponse(<String, dynamic>{
      'source': 'uuid-1',
      'data': <String, dynamic>{'title': '你好', 'n': 2},
    });

    final result = await bridge.taskCall(
      runtimeName: 'runtime-1',
      source: 'uuid-1',
      taskGroupKey: 'g1',
      isOnce: true,
      fnPath: 'getInfo',
      argsJson: '{"a":1}',
    );

    expect(result.source, 'uuid-1');
    expect(jsonDecode(utf8.decode(result.bytes)), <String, dynamic>{
      'title': '你好',
      'n': 2,
    });

    // 请求体带 fnPath / args / runtimeName。
    final call = server.requests.singleWhere(
      (item) => item.path == '/api/v1/plugins/uuid-1/call',
    );
    final body = jsonDecode(call.body) as Map<String, dynamic>;
    expect(body['fnPath'], 'getInfo');
    expect(body['args'], <String, dynamic>{'a': 1});
    expect(body['runtimeName'], 'runtime-1');
  });

  test('taskCall 遇到二进制响应直接透传', () async {
    server.onPluginCall = (_) => httpBytesResponse(<int>[1, 2, 3, 4]);
    final result = await bridge.taskCall(
      runtimeName: 'r',
      source: 'uuid-1',
      taskGroupKey: 'g',
      isOnce: false,
      fnPath: 'img',
      argsJson: '{}',
    );
    expect(result.bytes, <int>[1, 2, 3, 4]);
  });

  test('fetchImage preserves upstream status, headers, and bytes', () async {
    server.onPluginImage = (request) {
      expect(request.request.method, 'GET');
      expect(
        request.request.url.queryParameters['url'],
        'https://img.test/a.png',
      );
      return http.Response.bytes(
        <int>[137, 80, 78, 71],
        206,
        headers: <String, String>{
          'content-type': 'image/png',
          'x-origin': 'upstream',
        },
      );
    };

    final result = await bridge.fetchImage(
      source: 'uuid-1',
      url: 'https://img.test/a.png',
      timeoutMs: 12000,
      runtimeName: 'runtime-1',
    );

    expect(result.statusCode, 206);
    expect(result.bytes, <int>[137, 80, 78, 71]);
    expect(result.responseHeaders['x-origin'], 'upstream');
    expect(result.responseBodyLength, 4);
  });

  test('init 由服务端首次真实调用的 ensure_ready 执行，客户端请求不重复派发', () async {
    final result = await bridge.taskCall(
      runtimeName: 'uuid-1',
      source: 'uuid-1',
      taskGroupKey: '',
      isOnce: false,
      fnPath: 'init',
      argsJson: '{}',
    );

    expect(result.source, 'uuid-1');
    expect(result.bytes, isEmpty);
    expect(server.requests, isEmpty);
  });

  test('source 为空时退回 runtimeName 作为插件标识', () async {
    server.onPluginCall = (_) => httpJsonResponse(<String, dynamic>{'data': 1});
    await bridge.taskCall(
      runtimeName: 'runtime-x',
      source: '   ',
      taskGroupKey: 'g',
      isOnce: false,
      fnPath: 'f',
      argsJson: '{}',
    );
    expect(
      server.requests.any(
        (item) => item.path == '/api/v1/plugins/runtime-x/call',
      ),
      isTrue,
    );
  });

  test('runtime 生命周期由服务端维护：始终就绪，buildRuntime 是空操作', () async {
    expect(await bridge.isRuntimeInitialized(name: 'any'), isTrue);
    expect(await bridge.currentBundle(runtimeName: 'r'), 'r');
    expect(await bridge.dropRuntime(runtimeName: 'r'), isTrue);
    await expectLater(
      bridge.initializeRuntime(runtimeName: 'global', injectFilesystem: false),
      completes,
    );

    final install = await bridge.buildRuntime(
      runtimeName: 'r',
      injectFilesystem: false,
      bundleName: 'bundle',
      bundleJs: 'var a = 1;',
    );
    expect(install.usedBytecode, isFalse);
  });

  test('取消按任务组返回全零统计（服务端无该端点）', () async {
    final result = await bridge.cancelTasksByGroup(
      runtimeName: 'r',
      taskGroupKey: 'g',
    );
    expect(result.cancelled, 0);
    expect(result.notFound, 0);
    expect(result.failedRuntimeGroups, isEmpty);
  });

  test('浏览器没有本地字节码缓存：编译报不支持，版本为 0', () {
    expect(bridge.bytecodeVersion(), 0);
    expect(
      () => bridge.setBytecodeAppVersion(version: '1.0.0'),
      returnsNormally,
    );
    expect(
      () => bridge.compileBundleBytecode(bundleName: 'b', source: 's'),
      throwsUnsupportedError,
    );
  });
}
