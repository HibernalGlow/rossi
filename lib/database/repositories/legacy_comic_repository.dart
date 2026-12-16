import 'package:zephyr/object_box/model.dart';

export 'package:zephyr/database/repositories/legacy_comic_repository_impl_io.dart'
    if (dart.library.js_interop) 'package:zephyr/database/repositories/repository_impl_stub.dart';

/// 旧 Bika/Jm 表只用于 v1→v2 迁移和数据备份恢复，不再参与新业务。
abstract interface class LegacyComicRepository {
  Future<List<BikaComicHistory>> listBikaHistories();

  Future<List<BikaComicDownload>> listBikaDownloads();

  Future<List<JmFavorite>> listJmFavorites();

  Future<List<JmHistory>> listJmHistories();

  Future<List<JmDownload>> listJmDownloads();

  Future<int> clearBikaHistories();

  Future<int> clearBikaDownloads();

  Future<int> clearJmFavorites();

  Future<int> clearJmHistories();

  Future<int> clearJmDownloads();

  Future<int> restoreBikaHistories(List<Map<String, dynamic>> rows);

  Future<int> restoreBikaDownloads(List<Map<String, dynamic>> rows);

  Future<int> restoreJmFavorites(List<Map<String, dynamic>> rows);

  Future<int> restoreJmHistories(List<Map<String, dynamic>> rows);

  Future<int> restoreJmDownloads(List<Map<String, dynamic>> rows);
}
