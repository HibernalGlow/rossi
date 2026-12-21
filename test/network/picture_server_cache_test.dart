import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/network/http/picture/picture.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/service/download/download_asset_store.dart';
import 'package:zephyr/service/download/download_service_manager.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/rust/rust_loader.dart';
import 'package:zephyr/util/storage/get_path.dart';

/// 服务端已解混淆的图片字节（客户端不需要再走 JM 反混淆）。
final Uint8List _serverBytes = Uint8List.fromList(
  List<int>.generate(64, (index) => index + 1),
);

/// 只实现资产 / 下载库端点的假服务端。
http.Client _fakeServer({void Function()? onAsset, int assetStatus = 200}) {
  return MockClient((request) async {
    final path = Uri.decodeComponent(request.url.path);
    if (path == '/api/v1/downloads/comics/breeze/c1') {
      return http.Response(
        jsonEncode({
          'comic': {
            'source': 'breeze',
            'comicId': 'c1',
            'title': '测试漫画',
            'description': '',
            'cover': null,
            'creator': null,
            'titleMeta': const <Object>[],
            'metadata': const <Object>[],
            'totalViews': 0,
            'totalLikes': 0,
            'totalComments': 0,
            'isFavourite': false,
            'isLiked': false,
            'allowComment': false,
            'allowLike': false,
            'allowFavorite': false,
            'allowDownload': true,
            'storageRoot': '',
            'createdAt': 0,
            'updatedAt': 0,
            'downloadedAt': 0,
            'chapterCount': 1,
            'pageCount': 1,
            'chapters': [
              {'key': 'ch1', 'title': '第一话', 'order': 1, 'pageCount': 1},
            ],
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (path == '/api/v1/downloads/comics/breeze/c1/chapters/ch1') {
      return http.Response(
        jsonEncode({
          'source': 'breeze',
          'comicId': 'c1',
          'comicTitle': '测试漫画',
          'chapter': {
            'key': 'ch1',
            'title': '第一话',
            'order': 1,
            'pageCount': 1,
            'pages': [
              {
                'index': 0,
                'url': 'https://img.invalid/1.webp',
                'path': '1.webp',
                'assetUrl':
                    '/api/v1/downloads/assets?source=breeze&comicId=c1'
                    '&chapterId=ch1&path=1.webp',
              },
            ],
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (path == '/api/v1/downloads/assets') {
      onAsset?.call();
      if (assetStatus != 200) {
        return http.Response(
          jsonEncode({
            'error': {'code': assetStatus, 'message': 'asset missing'},
          }),
          assetStatus,
        );
      }
      return http.Response.bytes(
        _serverBytes,
        200,
        headers: {'content-type': 'image/webp', 'etag': '"v1"'},
      );
    }
    return http.Response(
      jsonEncode({
        'error': {'code': 404, 'message': 'not found'},
      }),
      404,
    );
  });
}

void main() {
  late Directory workspace;
  late Directory cacheRoot;
  late Directory downloadRoot;

  setUpAll(() async {
    // DownloadAssetStore 的路径编码走 Rust 侧 `encodePath`。
    await initRustLib(silent: true);
  });

  setUp(() async {
    workspace = await Directory.systemTemp.createTemp('breeze_picture_');
    cacheRoot = Directory('${workspace.path}/cache')..createSync();
    downloadRoot = Directory('${workspace.path}/downloads')..createSync();
    debugCacheRootPath = cacheRoot.path;
    debugDownloadRootPath = downloadRoot.path;
  });

  test('virtual video URLs bypass image cache and super-resolution', () async {
    const videoUrl = 'http://127.0.0.1:62859/session/media?venire_media=video';

    final resolved = await getCachePicture(
      from: 'telegram',
      url: videoUrl,
      path: 'message.mp4',
      cartoonId: 'channel:post',
      chapterId: 'post',
      storageChapterId: 'post',
      pictureType: PictureType.page,
      applyRealSr: true,
      usePlugin: false,
    );

    expect(resolved, videoUrl);
    expect(await Directory(cacheRoot.path).list().toList(), isEmpty);
  });

  test(
    'external telegram-video:// URL resolves via imageFileResolver to local file',
    () async {
      final virtualUrl = Uri(
        scheme: 'telegram-video',
        host: '42',
        path: '/12.mp4',
        queryParameters: const {'venire_media': 'video'},
      ).toString();
      final downloadedVideo = File('${workspace.path}/tg_42_12.mp4')
        ..writeAsBytesSync(const [0, 0, 0, 24, 102, 116, 121, 112]);
      ExternalReaderMediaRegistry.instance.register(
        ExternalReaderMediaEntry(
          sourceId: 'telegram',
          comicId: '42:12',
          title: 'Telegram video',
          pageUrls: [virtualUrl],
          videoUrls: {virtualUrl},
          imageFileResolver: (url) async =>
              url == virtualUrl ? downloadedVideo.path : null,
        ),
      );

      final resolved = await getCachePicture(
        from: 'telegram',
        url: virtualUrl,
        path: '42:12_p0.mp4',
        cartoonId: '42:12',
        chapterId: '42:12::pages',
        storageChapterId: '42:12',
        pictureType: PictureType.page,
        extern: const {'isExternal': true, 'isVideo': true},
        applyRealSr: true,
        usePlugin: false,
      );

      expect(resolved, downloadedVideo.path);
    },
  );

  test(
    'external loopback video stream without query marker passes through when marked as video',
    () async {
      final streamUrl = Uri(
        scheme: 'http',
        host: '127.0.0.1',
        port: 49152,
        path: '/session/media',
      ).toString();
      ExternalReaderMediaRegistry.instance.register(
        ExternalReaderMediaEntry(
          sourceId: 'telegram',
          comicId: '42:13',
          title: 'Telegram stream',
          pageUrls: [streamUrl],
          videoUrls: {streamUrl},
          imageFileResolver: (_) async => null,
        ),
      );

      final resolved = await getCachePicture(
        from: 'telegram',
        url: streamUrl,
        path: '42:13_p0.mp4',
        cartoonId: '42:13',
        chapterId: '42:13::pages',
        storageChapterId: '42:13',
        pictureType: PictureType.page,
        extern: const {'isExternal': true, 'isVideo': true},
        applyRealSr: true,
        usePlugin: false,
      );

      expect(resolved, streamUrl);
      expect(await Directory(cacheRoot.path).list().toList(), isEmpty);
    },
  );

  tearDown(() async {
    DownloadServiceManager.instance = DownloadServiceManager(
      readSetting: () => const GlobalSettingState(),
    );
    debugCacheRootPath = null;
    debugDownloadRootPath = null;
    if (await workspace.exists()) {
      await workspace.delete(recursive: true);
    }
  });

  void useServer({
    http.Client? httpClient,
    String serverUrl = 'http://127.0.0.1:8080',
  }) {
    DownloadServiceManager.instance = DownloadServiceManager(
      readSetting: () => GlobalSettingState(
        serverUrl: serverUrl,
        downloadTargetMode: DownloadTargetMode.server,
      ),
      clientFactory: (baseUrl) => BreezeServerClient(
        baseUrl: baseUrl,
        httpClient: httpClient ?? _fakeServer(),
      ),
    );
  }

  test('本地没有缓存时从服务端资产接口取字节并写入 canonicalCache', () async {
    var assetRequests = 0;
    useServer(httpClient: _fakeServer(onAsset: () => assetRequests++));

    final path = await getCachePicture(
      from: 'breeze',
      // url 故意用不可解析的域名：命中服务端资产就不该再去请求插件。
      url: 'https://img.invalid/1.webp',
      path: '1.webp',
      cartoonId: 'c1',
      chapterId: 'ch1',
      storageChapterId: 'ch1',
      pictureType: PictureType.page,
      applyRealSr: false,
    );

    expect(assetRequests, 1);
    expect(DownloadAssetStore.isWithinRoot(cacheRoot.path, path), isTrue);
    expect(await File(path).readAsBytes(), _serverBytes);

    // 二次访问直接命中本地缓存，不再打服务端。
    final cached = await getCachePicture(
      from: 'breeze',
      url: 'https://img.invalid/1.webp',
      path: '1.webp',
      cartoonId: 'c1',
      chapterId: 'ch1',
      storageChapterId: 'ch1',
      pictureType: PictureType.page,
      applyRealSr: false,
    );
    expect(cached, path);
    expect(assetRequests, 1);
  });

  test('服务端没有这张图时回退在线插件下载', () async {
    var assetRequests = 0;
    useServer(
      httpClient: _fakeServer(assetStatus: 404, onAsset: () => assetRequests++),
    );

    // usePlugin=false 时走 Dart 侧 fetch，域名不可解析会抛错；这里只验证
    // 「服务端 404 不会把流程卡死，也没有把空数据写进缓存」。
    await expectLater(
      getCachePicture(
        from: 'breeze',
        url: 'https://img.invalid/1.webp',
        path: '1.webp',
        cartoonId: 'c1',
        chapterId: 'ch1',
        storageChapterId: 'ch1',
        pictureType: PictureType.page,
        applyRealSr: false,
        usePlugin: false,
      ),
      throwsA(anything),
    );
    expect(assetRequests, 1);
    final cacheEntries = cacheRoot.listSync(recursive: true).whereType<File>();
    expect(cacheEntries, isEmpty);
  });

  test('未配置服务器地址时不访问网络，保持原有 404 行为', () async {
    // 默认单例：serverUrl 为空。
    DownloadServiceManager.instance = DownloadServiceManager(
      readSetting: () => const GlobalSettingState(),
    );

    await expectLater(
      getCachePicture(
        from: 'breeze',
        url: '',
        path: '1.webp',
        cartoonId: 'c1',
        chapterId: 'ch1',
        pictureType: PictureType.page,
        applyRealSr: false,
      ),
      throwsA(isA<Exception>()),
    );
  });
}
