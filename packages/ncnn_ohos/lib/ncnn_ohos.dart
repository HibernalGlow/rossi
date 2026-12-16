library;

import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'package:ncnn_ohos/src/ncnn_bindings.dart';

export 'src/ncnn_bindings.dart';

/// ncnn `NCNN_MAT_PIXEL_RGB`。
const int _pixelRgb = 1;

/// waifu2x 推理结果（RGB888，行优先）。
class Waifu2xResult {
  const Waifu2xResult({
    required this.rgb,
    required this.width,
    required this.height,
    required this.inputWidth,
    required this.inputHeight,
    required this.elapsed,
    required this.vulkanActive,
  });

  final Uint8List rgb;
  final int width;
  final int height;
  final int inputWidth;
  final int inputHeight;
  final Duration elapsed;

  /// ncnn 在 load_param 后实际保留的 Vulkan 开关。
  ///
  /// 请求 Vulkan 但设备无效时 ncnn 会静默回退 CPU，这里为 false。
  final bool vulkanActive;
}

/// ncnn C API 调用失败。
class NcnnException implements Exception {
  const NcnnException(this.message);

  final String message;

  @override
  String toString() => 'NcnnException: $message';
}

/// ncnn 的 Dart FFI 门面。
///
/// 只在鸿蒙侧加载 `libncnn.so`；其它平台不调用 [open] 就不会 `dlopen`。
class Ncnn {
  Ncnn._(this._bindings);

  static Ncnn? _instance;

  /// 打开并缓存 `libncnn.so`（需随 HAP 打包到 `libs/<abi>/`）。
  static Ncnn open({String library = 'libncnn.so'}) =>
      _instance ??= Ncnn._(NcnnBindings(DynamicLibrary.open(library)));

  final NcnnBindings _bindings;

  String get version => _bindings.version().toDartString();

  int get versionNumber => _bindings.versionNumber();

  /// ncnn 枚举到的 Vulkan 设备数；-1 表示当前库没有导出该诊断符号。
  int get gpuCount => _bindings.getGpuCount?.call() ?? -1;

  /// 当前加载的 `libncnn.so` 是否编入了 Vulkan 支持。
  bool get supportsVulkan => _bindings.netSetVulkanDevice != null;

  /// 跑一个单层 ReLU 图，验证 param/model/extractor/mat 全链路。
  ///
  /// param 用内存加载，不依赖模型文件；返回值应与
  /// `max(0, values)` 逐项相等。
  List<double> runRelu(
    List<double> values, {
    int width = 2,
    int height = 2,
    int channels = 1,
    int threads = 2,
  }) {
    if (values.length != width * height * channels) {
      throw ArgumentError(
        'values.length (${values.length}) != '
        '$width * $height * $channels',
      );
    }

    final net = _bindings.netCreate();
    if (net == nullptr) throw const NcnnException('ncnn_net_create failed');
    final option = _bindings.optionCreate();
    if (option == nullptr) {
      _bindings.netDestroy(net);
      throw const NcnnException('ncnn_option_create failed');
    }

    final param = '7767517\n1 2\nReLU relu 1 1 input output\n'.toNativeUtf8();
    // ReLU 没有权重，ncnn 仍要求走一次 load_model；给一个空 buffer 即可。
    final model = calloc<Uint8>(1);
    final inputName = 'input'.toNativeUtf8();
    final outputName = 'output'.toNativeUtf8();
    final outputSlot = calloc<Pointer<Void>>();

    Pointer<Void>? inputMat;
    Pointer<Void>? outputMat;
    Pointer<Void>? extractor;
    try {
      _bindings.optionSetNumThreads(option, threads);
      _bindings.optionSetUseVulkanCompute(option, 0);
      _bindings.netSetOption(net, option);

      final paramCode = _bindings.netLoadParamMemory(net, param);
      if (paramCode != 0) {
        throw NcnnException('ncnn_net_load_param_memory = $paramCode');
      }
      _bindings.netLoadModelMemory(net, model);

      // 不能用 external Mat 作为网络输入：ncnn 的 inplace 分支会直接解引用
      // Mat::refcount，而 external Mat 的 refcount 为 null，会 SIGSEGV。
      inputMat = _bindings.matCreate3d(width, height, channels, nullptr);
      if (inputMat == nullptr) {
        throw const NcnnException('ncnn_mat_create_3d failed');
      }
      final inputData = _bindings.matGetData(inputMat).cast<Float>();
      for (var i = 0; i < values.length; i++) {
        inputData[i] = values[i];
      }

      extractor = _bindings.extractorCreate(net);
      if (extractor == nullptr) {
        throw const NcnnException('ncnn_extractor_create failed');
      }
      final inputCode = _bindings.extractorInput(
        extractor,
        inputName,
        inputMat,
      );
      if (inputCode != 0) {
        throw NcnnException('ncnn_extractor_input = $inputCode');
      }
      final extractCode = _bindings.extractorExtract(
        extractor,
        outputName,
        outputSlot,
      );
      if (extractCode != 0) {
        throw NcnnException('ncnn_extractor_extract = $extractCode');
      }
      outputMat = outputSlot.value;
      if (outputMat == nullptr) {
        throw const NcnnException('output mat is null');
      }

      final outputData = _bindings.matGetData(outputMat).cast<Float>();
      return List<double>.generate(values.length, (i) => outputData[i]);
    } finally {
      if (outputMat != null) _bindings.matDestroy(outputMat);
      if (extractor != null) _bindings.extractorDestroy(extractor);
      if (inputMat != null) _bindings.matDestroy(inputMat);
      _bindings.netDestroy(net);
      _bindings.optionDestroy(option);
      calloc.free(outputSlot);
      calloc.free(model);
      malloc.free(param);
      malloc.free(inputName);
      malloc.free(outputName);
    }
  }

  /// 加载一次模型并返回可复用的推理会话。
  ///
  /// 分块超分时必须复用同一个 net，避免每块都重新加载模型和编译 Vulkan
  /// pipeline；使用完调用 [Waifu2xModel.dispose]。
  Waifu2xModel openWaifu2x({
    required Uint8List param,
    required Uint8List model,
    int threads = 4,
    bool useVulkan = false,
    String inputName = 'Input1',
    String outputName = 'Eltwise4',
  }) {
    final net = _bindings.netCreate();
    if (net == nullptr) throw const NcnnException('ncnn_net_create failed');
    final option = _bindings.optionCreate();
    if (option == nullptr) {
      _bindings.netDestroy(net);
      throw const NcnnException('ncnn_option_create failed');
    }

    final paramText = utf8.decode(param).toNativeUtf8();
    final modelPtr =
        model.isEmpty ? calloc<Uint8>(1) : malloc<Uint8>(model.length);
    if (model.isNotEmpty) {
      modelPtr.asTypedList(model.length).setAll(0, model);
    }
    final inputNamePtr = inputName.toNativeUtf8();
    final outputNamePtr = outputName.toNativeUtf8();
    var keep = false;
    try {
      _bindings.optionSetNumThreads(option, threads);
      _bindings.optionSetUseVulkanCompute(option, useVulkan ? 1 : 0);
      _bindings.optionSetUsePackingLayout(option, 0);
      _bindings.optionSetUseFp16Packed(option, 0);
      _bindings.optionSetUseFp16Storage(option, 0);
      _bindings.optionSetUseFp16Arithmetic(option, 0);
      _bindings.optionSetUseInt8Packed(option, 0);
      _bindings.optionSetUseInt8Storage(option, 0);
      _bindings.optionSetUseInt8Arithmetic(option, 0);
      _bindings.optionSetUseBf16Storage(option, 0);
      _bindings.netSetOption(net, option);
      if (useVulkan) {
        final setVulkanDevice = _bindings.netSetVulkanDevice;
        if (setVulkanDevice == null) {
          throw const NcnnException('libncnn was built without Vulkan');
        }
        setVulkanDevice(net, 0);
      }

      final paramCode = _bindings.netLoadParamMemory(net, paramText);
      if (paramCode != 0) {
        throw NcnnException('ncnn_net_load_param_memory = $paramCode');
      }
      final modelBytes = _bindings.netLoadModelMemory(net, modelPtr);
      if (modelBytes == 0) {
        throw const NcnnException('ncnn_net_load_model_memory = 0');
      }

      final netOption = _bindings.netGetOption(net);
      final vulkanActive = netOption != nullptr &&
          _bindings.optionGetUseVulkanCompute(netOption) != 0;

      keep = true;
      return Waifu2xModel._(
        bindings: _bindings,
        net: net,
        option: option,
        paramPtr: paramText,
        modelPtr: modelPtr,
        inputNamePtr: inputNamePtr,
        outputNamePtr: outputNamePtr,
        vulkanActive: vulkanActive,
      );
    } finally {
      if (!keep) {
        _bindings.netDestroy(net);
        _bindings.optionDestroy(option);
        malloc.free(paramText);
        malloc.free(modelPtr);
        malloc.free(inputNamePtr);
        malloc.free(outputNamePtr);
      }
    }
  }

  /// 用 waifu2x ncnn 模型做一次 2x 超分。
  ///
  /// [param]/[model] 是 ncnn 模型文件内容；[rgb] 是行优先 RGB888。
  /// 输入 blob 名默认 `Input1`、输出 `Eltwise4`，对应
  /// `waifu2x-ncnn-vulkan` 的 `models-upconv_7_anime_style_art_rgb`。
  ///
  /// [useVulkan] 需要设备 Vulkan 驱动可用；20261020 的 Vulkan 版在 OHOS
  /// 模拟器上会在 `ncnn::VkBlobAllocator` 里 SIGSEGV，默认走 CPU。
  Waifu2xResult waifu2x({
    required Uint8List param,
    required Uint8List model,
    required Uint8List rgb,
    required int width,
    required int height,
    int threads = 4,
    bool useVulkan = false,
    String inputName = 'Input1',
    String outputName = 'Eltwise4',
  }) {
    if (rgb.length != width * height * 3) {
      throw ArgumentError(
        'rgb.length (${rgb.length}) != $width * $height * 3',
      );
    }

    final net = _bindings.netCreate();
    if (net == nullptr) throw const NcnnException('ncnn_net_create failed');
    final option = _bindings.optionCreate();
    if (option == nullptr) {
      _bindings.netDestroy(net);
      throw const NcnnException('ncnn_option_create failed');
    }

    final paramText = utf8.decode(param).toNativeUtf8();
    final modelPtr = malloc<Uint8>(model.length);
    if (model.isNotEmpty) {
      modelPtr.asTypedList(model.length).setAll(0, model);
    }
    final rgbPtr = malloc<Uint8>(rgb.length);
    rgbPtr.asTypedList(rgb.length).setAll(0, rgb);
    final inputNamePtr = inputName.toNativeUtf8();
    final outputNamePtr = outputName.toNativeUtf8();
    final outputSlot = calloc<Pointer<Void>>();
    final meanVals = calloc<Float>(3);
    final normVals = calloc<Float>(3);
    for (var i = 0; i < 3; i++) {
      normVals[i] = 1 / 255;
    }

    Pointer<Void>? inputMat;
    Pointer<Void>? outputMat;
    Pointer<Void>? extractor;
    final stopwatch = Stopwatch()..start();
    try {
      _bindings.optionSetNumThreads(option, threads);
      _bindings.optionSetUseVulkanCompute(option, useVulkan ? 1 : 0);
      // x86/CPU 上必须用 fp32 planar 输出；fp16/int8 storage 或 packing
      // 会让 to_pixels 读到错误布局（实测呈棋盘噪点）。
      _bindings.optionSetUsePackingLayout(option, 0);
      _bindings.optionSetUseFp16Packed(option, 0);
      _bindings.optionSetUseFp16Storage(option, 0);
      _bindings.optionSetUseFp16Arithmetic(option, 0);
      _bindings.optionSetUseInt8Packed(option, 0);
      _bindings.optionSetUseInt8Storage(option, 0);
      _bindings.optionSetUseInt8Arithmetic(option, 0);
      _bindings.optionSetUseBf16Storage(option, 0);
      _bindings.netSetOption(net, option);
      if (useVulkan) {
        final setVulkanDevice = _bindings.netSetVulkanDevice;
        if (setVulkanDevice == null) {
          throw const NcnnException('libncnn was built without Vulkan');
        }
        setVulkanDevice(net, 0);
      }

      final paramCode = _bindings.netLoadParamMemory(net, paramText);
      if (paramCode != 0) {
        throw NcnnException('ncnn_net_load_param_memory = $paramCode');
      }
      final modelBytes = _bindings.netLoadModelMemory(net, modelPtr);
      if (modelBytes == 0) {
        throw const NcnnException('ncnn_net_load_model_memory = 0');
      }

      // ncnn 在 Vulkan 设备无效时会静默把 use_vulkan_compute 改成 false，
      // 因此 load 之后必须回读 net 的实际 option，不能只看请求参数。
      final netOption = _bindings.netGetOption(net);
      final vulkanActive = netOption != nullptr &&
          _bindings.optionGetUseVulkanCompute(netOption) != 0;

      inputMat = _bindings.matFromPixels(
        rgbPtr,
        _pixelRgb,
        width,
        height,
        width * 3,
        nullptr,
      );
      if (inputMat == nullptr) {
        throw const NcnnException('ncnn_mat_from_pixels failed');
      }
      final inputW = _bindings.matGetW(inputMat);
      final inputH = _bindings.matGetH(inputMat);
      // waifu2x 模型输入是 0..1，不是 0..255；CLI 里同样乘 1/255。
      _bindings.matSubstractMeanNormalize(inputMat, meanVals, normVals);

      extractor = _bindings.extractorCreate(net);
      if (extractor == nullptr) {
        throw const NcnnException('ncnn_extractor_create failed');
      }
      final inputCode = _bindings.extractorInput(
        extractor,
        inputNamePtr,
        inputMat,
      );
      if (inputCode != 0) {
        throw NcnnException('ncnn_extractor_input = $inputCode');
      }
      final extractCode = _bindings.extractorExtract(
        extractor,
        outputNamePtr,
        outputSlot,
      );
      if (extractCode != 0) {
        throw NcnnException('ncnn_extractor_extract = $extractCode');
      }
      outputMat = outputSlot.value;
      if (outputMat == nullptr) {
        throw const NcnnException('output mat is null');
      }

      final outW = _bindings.matGetW(outputMat);
      final outH = _bindings.matGetH(outputMat);
      final outC = _bindings.matGetC(outputMat);
      if (outW <= 0 || outH <= 0 || outC != 3) {
        throw NcnnException('unexpected output shape ${outW}x$outH x$outC');
      }

      final rPtr = _bindings.matGetChannelData(outputMat, 0).cast<Float>();
      final gPtr = _bindings.matGetChannelData(outputMat, 1).cast<Float>();
      final bPtr = _bindings.matGetChannelData(outputMat, 2).cast<Float>();
      final result = Uint8List(outW * outH * 3);
      for (var i = 0; i < outW * outH; i++) {
        final d = i * 3;
        // 模型输出是 0..1，转回 0..255 后再 clamp；CLI 里是 *255 + 0.5。
        result[d] = (rPtr[i] * 255).round().clamp(0, 255);
        result[d + 1] = (gPtr[i] * 255).round().clamp(0, 255);
        result[d + 2] = (bPtr[i] * 255).round().clamp(0, 255);
      }
      stopwatch.stop();
      return Waifu2xResult(
        rgb: result,
        width: outW,
        height: outH,
        inputWidth: inputW,
        inputHeight: inputH,
        elapsed: stopwatch.elapsed,
        vulkanActive: vulkanActive,
      );
    } finally {
      if (outputMat != null) _bindings.matDestroy(outputMat);
      if (extractor != null) _bindings.extractorDestroy(extractor);
      if (inputMat != null) _bindings.matDestroy(inputMat);
      _bindings.netDestroy(net);
      _bindings.optionDestroy(option);
      calloc.free(outputSlot);
      calloc.free(meanVals);
      calloc.free(normVals);
      malloc.free(modelPtr);
      malloc.free(rgbPtr);
      malloc.free(paramText);
      malloc.free(inputNamePtr);
      malloc.free(outputNamePtr);
    }
  }
}

/// 保持 net / option / 模型内存存活的 waifu2x 推理会话。
///
/// 一个会话可以被同一 isolate 顺序调用多次；不要跨 isolate 共享。
class Waifu2xModel {
  Waifu2xModel._({
    required NcnnBindings bindings,
    required Pointer<Void> net,
    required Pointer<Void> option,
    required Pointer<Utf8> paramPtr,
    required Pointer<Uint8> modelPtr,
    required Pointer<Utf8> inputNamePtr,
    required Pointer<Utf8> outputNamePtr,
    required bool vulkanActive,
  })  : _bindings = bindings,
        _net = net,
        _option = option,
        _paramPtr = paramPtr,
        _modelPtr = modelPtr,
        _inputNamePtr = inputNamePtr,
        _outputNamePtr = outputNamePtr,
        _vulkanActive = vulkanActive;

  final NcnnBindings _bindings;
  final Pointer<Void> _net;
  final Pointer<Void> _option;
  final Pointer<Utf8> _paramPtr;
  final Pointer<Uint8> _modelPtr;
  final Pointer<Utf8> _inputNamePtr;
  final Pointer<Utf8> _outputNamePtr;
  final bool _vulkanActive;
  bool _disposed = false;

  /// ncnn load 之后实际保留的 Vulkan 开关。
  bool get vulkanActive => _vulkanActive;

  /// 对一块 RGB888 输入做一次 2x 推理。
  Waifu2xResult infer({
    required Uint8List rgb,
    required int width,
    required int height,
  }) {
    if (_disposed) {
      throw StateError('Waifu2xModel already disposed');
    }
    if (rgb.length != width * height * 3) {
      throw ArgumentError(
        'rgb.length (${rgb.length}) != $width * $height * 3',
      );
    }

    final rgbPtr = malloc<Uint8>(rgb.length);
    rgbPtr.asTypedList(rgb.length).setAll(0, rgb);
    final outputSlot = calloc<Pointer<Void>>();
    final meanVals = calloc<Float>(3);
    final normVals = calloc<Float>(3);
    for (var i = 0; i < 3; i++) {
      normVals[i] = 1 / 255;
    }

    Pointer<Void>? inputMat;
    Pointer<Void>? outputMat;
    Pointer<Void>? extractor;
    final stopwatch = Stopwatch()..start();
    try {
      inputMat = _bindings.matFromPixels(
        rgbPtr,
        _pixelRgb,
        width,
        height,
        width * 3,
        nullptr,
      );
      if (inputMat == nullptr) {
        throw const NcnnException('ncnn_mat_from_pixels failed');
      }
      final inputW = _bindings.matGetW(inputMat);
      final inputH = _bindings.matGetH(inputMat);
      _bindings.matSubstractMeanNormalize(inputMat, meanVals, normVals);

      extractor = _bindings.extractorCreate(_net);
      if (extractor == nullptr) {
        throw const NcnnException('ncnn_extractor_create failed');
      }
      final inputCode = _bindings.extractorInput(
        extractor,
        _inputNamePtr,
        inputMat,
      );
      if (inputCode != 0) {
        throw NcnnException('ncnn_extractor_input = $inputCode');
      }
      final extractCode = _bindings.extractorExtract(
        extractor,
        _outputNamePtr,
        outputSlot,
      );
      if (extractCode != 0) {
        throw NcnnException('ncnn_extractor_extract = $extractCode');
      }
      outputMat = outputSlot.value;
      if (outputMat == nullptr) {
        throw const NcnnException('output mat is null');
      }

      final outW = _bindings.matGetW(outputMat);
      final outH = _bindings.matGetH(outputMat);
      final outC = _bindings.matGetC(outputMat);
      if (outW <= 0 || outH <= 0 || outC != 3) {
        throw NcnnException('unexpected output shape ${outW}x$outH x$outC');
      }

      final rPtr = _bindings.matGetChannelData(outputMat, 0).cast<Float>();
      final gPtr = _bindings.matGetChannelData(outputMat, 1).cast<Float>();
      final bPtr = _bindings.matGetChannelData(outputMat, 2).cast<Float>();
      final output = Uint8List(outW * outH * 3);
      for (var i = 0; i < outW * outH; i++) {
        final d = i * 3;
        output[d] = (rPtr[i] * 255).round().clamp(0, 255);
        output[d + 1] = (gPtr[i] * 255).round().clamp(0, 255);
        output[d + 2] = (bPtr[i] * 255).round().clamp(0, 255);
      }
      stopwatch.stop();
      return Waifu2xResult(
        rgb: output,
        width: outW,
        height: outH,
        inputWidth: inputW,
        inputHeight: inputH,
        elapsed: stopwatch.elapsed,
        vulkanActive: _vulkanActive,
      );
    } finally {
      if (outputMat != null) _bindings.matDestroy(outputMat);
      if (extractor != null) _bindings.extractorDestroy(extractor);
      if (inputMat != null) _bindings.matDestroy(inputMat);
      calloc.free(outputSlot);
      calloc.free(meanVals);
      calloc.free(normVals);
      malloc.free(rgbPtr);
    }
  }

  /// 释放 net、option 和模型内存；重复调用无副作用。
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _bindings.netDestroy(_net);
    _bindings.optionDestroy(_option);
    malloc.free(_paramPtr);
    malloc.free(_modelPtr);
    malloc.free(_inputNamePtr);
    malloc.free(_outputNamePtr);
  }
}
