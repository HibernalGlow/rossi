/// OHOS 端的 waifu2x 2x 超分。
///
/// 走 `ohos_ncnn_upscaler_io.dart`（`package:ncnn_ohos` 的 `dart:ffi` 绑定），
/// Web（WASM）用 `ohos_ncnn_upscaler_stub.dart` 的空实现，
/// `libraryAvailable` 恒为 false。
library;

export 'package:zephyr/page/setting/real_sr/service/ohos_ncnn_upscaler_io.dart'
    if (dart.library.js_interop) 'package:zephyr/page/setting/real_sr/service/ohos_ncnn_upscaler_stub.dart';
