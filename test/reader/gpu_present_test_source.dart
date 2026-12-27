part of 'gpu_present_controller_test.dart';

class _Source extends PageSource {
  String? pagePath;
  String? readPath;

  @override
  Future<String?> getPageFilePath(int index) async => pagePath;

  /// 换书用：路径变了才算是另一份来源（呈现器按路径判断要不要重新 open）。
  String pathOverride = '/test/book.cbz';

  @override
  String get path => pathOverride;

  @override
  int get pageCount => 10;

  @override
  List<PageRef> get pages => [];

  @override
  RasterTargetRef? rasterTargetFor(int index) =>
      RasterTargetRef(path: readPath ?? path, index: index);

  @override
  Future<PageLoadOutcome> load(
    int index, {
    int? targetWidth,
    PageLoadIntent intent = PageLoadIntent.interactive,
  }) => throw StateError('Cached SR must not reload the source');

  @override
  Future<void> close() async {}
}
