/// 原生平台：按 FFI 指针宽度判断进程是 32 / 64 位。
library;

import 'dart:ffi';

/// 当前进程是否为 64 位。
bool get is64BitProcess => sizeOf<Pointer>() == 8;
