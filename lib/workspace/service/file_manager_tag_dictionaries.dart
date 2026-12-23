import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/src/rust/api/file_manager/tags.dart';

/// Skwir 的词典按进程生效。所有卡片和设置页共用一次轮询，串行提交偏好，
/// 词典解析过程中若再次更改设置，只广播最后一份结果。
class FileManagerTagDictionaries extends ChangeNotifier {
  static final instance = FileManagerTagDictionaries._();
  FileManagerTagDictionaries._();

  static bool get supported =>
      Platform.isMacOS || Platform.isWindows || Platform.isLinux;

  List<String> _paths = const [];
  String _mode = 'label';
  List<String> errors = const [];
  BigInt? revision;
  Timer? _timer;
  StreamSubscription<GlobalSettingState>? _subscription;
  Future<void>? _pending;
  int _generation = 0;
  bool get enabled => _paths.isNotEmpty;

  Future<void> attach(GlobalSettingCubit cubit, VoidCallback listener) {
    if (!supported) return Future.value();
    addListener(listener);
    _subscription ??= cubit.stream.listen(
      (state) => _update(state.fileManagerSetting),
    );
    _update(cubit.state.fileManagerSetting);
    return _pending ?? Future.value();
  }

  void detach(VoidCallback listener) {
    removeListener(listener);
    if (hasListeners) return;
    _timer?.cancel();
    _timer = null;
    _subscription?.cancel();
    _subscription = null;
  }

  void _update(FileManagerSettingState settings) {
    final changed =
        !listEquals(_paths, settings.tagDictionaries) ||
        _mode != settings.tagDisplayMode;
    _paths = settings.tagDictionaries;
    _mode = settings.tagDisplayMode;
    if (changed) _generation++;
    if (!enabled) {
      _timer?.cancel();
      _timer = null;
      if (changed) unawaited(refresh());
    } else if (changed || _timer == null) {
      _timer ??= Timer.periodic(const Duration(seconds: 2), (_) => refresh());
      unawaited(refresh());
    }
  }

  Future<void> refresh() =>
      _pending ??= _load().whenComplete(() => _pending = null);

  Future<void> _load() async {
    while (true) {
      final generation = _generation;
      FileManagerDictionaryStatus status;
      try {
        status = await fileManagerTagDictionaries(paths: _paths, mode: _mode);
      } catch (error) {
        status = FileManagerDictionaryStatus(
          revision: revision ?? BigInt.zero,
          errors: [error.toString()],
        );
      }
      if (generation != _generation) continue;
      if (revision != status.revision || !listEquals(errors, status.errors)) {
        revision = status.revision;
        errors = status.errors;
        notifyListeners();
      }
      return;
    }
  }
}
