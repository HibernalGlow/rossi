/// 原生平台的系统信息：直接转发 `dart:io` 的 `Platform`。
library;

import 'dart:io';

String get operatingSystem => Platform.operatingSystem;

String get operatingSystemVersion => Platform.operatingSystemVersion;

Map<String, String> get environment => Platform.environment;

String get pathSeparator => Platform.pathSeparator;

int get numberOfProcessors => Platform.numberOfProcessors;

String get resolvedExecutable => Platform.resolvedExecutable;
