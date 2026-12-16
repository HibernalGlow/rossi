import 'dart:ffi';

import 'package:ffi/ffi.dart';

/// 对 ncnn 官方 C API（`src/c_api.h`）的薄 `lookupFunction` 封装。
///
/// 句柄（net / option / extractor / mat）在 C 侧都是不透明指针，这里统一用
/// `Pointer<Void>` 表示。只绑定当前用到的函数；新增能力时按同一模式追加。
class NcnnBindings {
  NcnnBindings(DynamicLibrary library)
    : version = library.lookupFunction<Pointer<Utf8> Function(),
          Pointer<Utf8> Function()>('ncnn_version'),
      versionNumber = library.lookupFunction<Int32 Function(), int Function()>(
        'ncnn_version_number',
      ),
      netCreate = library.lookupFunction<Pointer<Void> Function(),
          Pointer<Void> Function()>('ncnn_net_create'),
      netDestroy = library.lookupFunction<Void Function(Pointer<Void>),
          void Function(Pointer<Void>)>('ncnn_net_destroy'),
      netSetOption = library
          .lookupFunction<Void Function(Pointer<Void>, Pointer<Void>),
              void Function(Pointer<Void>, Pointer<Void>)>(
            'ncnn_net_set_option',
          ),
      netLoadParamMemory = library.lookupFunction<
          Int32 Function(Pointer<Void>, Pointer<Utf8>),
          int Function(Pointer<Void>, Pointer<Utf8>)>(
        'ncnn_net_load_param_memory',
      ),
      netLoadModelMemory = library.lookupFunction<
          Size Function(Pointer<Void>, Pointer<Uint8>),
          int Function(Pointer<Void>, Pointer<Uint8>)>(
        'ncnn_net_load_model_memory',
      ),
      optionCreate = library.lookupFunction<Pointer<Void> Function(),
          Pointer<Void> Function()>('ncnn_option_create'),
      optionDestroy = library.lookupFunction<Void Function(Pointer<Void>),
          void Function(Pointer<Void>)>('ncnn_option_destroy'),
      optionSetNumThreads = library
          .lookupFunction<Void Function(Pointer<Void>, Int32),
              void Function(Pointer<Void>, int)>('ncnn_option_set_num_threads'),
      optionSetUseVulkanCompute = library.lookupFunction<
          Void Function(Pointer<Void>, Int32),
          void Function(Pointer<Void>, int)>(
        'ncnn_option_set_use_vulkan_compute',
      ),
      optionSetUsePackingLayout = library.lookupFunction<
          Void Function(Pointer<Void>, Int32),
          void Function(Pointer<Void>, int)>(
        'ncnn_option_set_use_packing_layout',
      ),
      optionSetUseFp16Packed = library.lookupFunction<
          Void Function(Pointer<Void>, Int32),
          void Function(Pointer<Void>, int)>(
        'ncnn_option_set_use_fp16_packed',
      ),
      optionSetUseFp16Storage = library.lookupFunction<
          Void Function(Pointer<Void>, Int32),
          void Function(Pointer<Void>, int)>(
        'ncnn_option_set_use_fp16_storage',
      ),
      optionSetUseFp16Arithmetic = library.lookupFunction<
          Void Function(Pointer<Void>, Int32),
          void Function(Pointer<Void>, int)>(
        'ncnn_option_set_use_fp16_arithmetic',
      ),
      optionSetUseInt8Packed = library.lookupFunction<
          Void Function(Pointer<Void>, Int32),
          void Function(Pointer<Void>, int)>(
        'ncnn_option_set_use_int8_packed',
      ),
      optionSetUseInt8Storage = library.lookupFunction<
          Void Function(Pointer<Void>, Int32),
          void Function(Pointer<Void>, int)>(
        'ncnn_option_set_use_int8_storage',
      ),
      optionSetUseInt8Arithmetic = library.lookupFunction<
          Void Function(Pointer<Void>, Int32),
          void Function(Pointer<Void>, int)>(
        'ncnn_option_set_use_int8_arithmetic',
      ),
      optionSetUseBf16Storage = library.lookupFunction<
          Void Function(Pointer<Void>, Int32),
          void Function(Pointer<Void>, int)>(
        'ncnn_option_set_use_bf16_storage',
      ),
      netSetVulkanDevice = library.providesSymbol(
        'ncnn_net_set_vulkan_device',
      )
          ? library.lookupFunction<Void Function(Pointer<Void>, Int32),
                void Function(Pointer<Void>, int)>(
              'ncnn_net_set_vulkan_device',
            )
          : null,
      netGetOption = library.lookupFunction<Pointer<Void> Function(
          Pointer<Void>), Pointer<Void> Function(Pointer<Void>)>(
        'ncnn_net_get_option',
      ),
      optionGetUseVulkanCompute = library.lookupFunction<
          Int32 Function(Pointer<Void>),
          int Function(Pointer<Void>)>(
        'ncnn_option_get_use_vulkan_compute',
      ),
      // ncnn C API 没有暴露 GPU 数量；Vulkan 版共享库导出了 C++ 符号。
      // 仅用于探针诊断，找不到时返回 null。
      getGpuCount = library.providesSymbol('_ZN4ncnn13get_gpu_countEv')
          ? library.lookupFunction<Int32 Function(), int Function()>(
              '_ZN4ncnn13get_gpu_countEv',
            )
          : null,
      extractorCreate = library.lookupFunction<Pointer<Void> Function(
          Pointer<Void>), Pointer<Void> Function(Pointer<Void>)>(
        'ncnn_extractor_create',
      ),
      extractorDestroy = library.lookupFunction<Void Function(Pointer<Void>),
          void Function(Pointer<Void>)>('ncnn_extractor_destroy'),
      extractorInput = library.lookupFunction<
          Int32 Function(Pointer<Void>, Pointer<Utf8>, Pointer<Void>),
          int Function(Pointer<Void>, Pointer<Utf8>, Pointer<Void>)>(
        'ncnn_extractor_input',
      ),
      extractorExtract = library.lookupFunction<
          Int32 Function(Pointer<Void>, Pointer<Utf8>, Pointer<Pointer<Void>>),
          int Function(Pointer<Void>, Pointer<Utf8>, Pointer<Pointer<Void>>)>(
        'ncnn_extractor_extract',
      ),
      matCreate3d = library.lookupFunction<
          Pointer<Void> Function(Int32, Int32, Int32, Pointer<Void>),
          Pointer<Void> Function(int, int, int, Pointer<Void>)>(
        'ncnn_mat_create_3d',
      ),
      matFromPixels = library.lookupFunction<
          Pointer<Void> Function(
            Pointer<Uint8>,
            Int32,
            Int32,
            Int32,
            Int32,
            Pointer<Void>,
          ),
          Pointer<Void> Function(
            Pointer<Uint8>,
            int,
            int,
            int,
            int,
            Pointer<Void>,
          )>('ncnn_mat_from_pixels'),
      matSubstractMeanNormalize = library.lookupFunction<
          Void Function(Pointer<Void>, Pointer<Float>, Pointer<Float>),
          void Function(Pointer<Void>, Pointer<Float>, Pointer<Float>)>(
        'ncnn_mat_substract_mean_normalize',
      ),
      matGetW = library
          .lookupFunction<Int32 Function(Pointer<Void>), int Function(Pointer<Void>)>(
        'ncnn_mat_get_w',
      ),
      matGetH = library
          .lookupFunction<Int32 Function(Pointer<Void>), int Function(Pointer<Void>)>(
        'ncnn_mat_get_h',
      ),
      matGetC = library
          .lookupFunction<Int32 Function(Pointer<Void>), int Function(Pointer<Void>)>(
        'ncnn_mat_get_c',
      ),
      matGetData = library.lookupFunction<Pointer<Void> Function(Pointer<Void>),
          Pointer<Void> Function(Pointer<Void>)>('ncnn_mat_get_data'),
      matGetChannelData = library.lookupFunction<
          Pointer<Void> Function(Pointer<Void>, Int32),
          Pointer<Void> Function(Pointer<Void>, int)>(
        'ncnn_mat_get_channel_data',
      ),
      matDestroy = library.lookupFunction<Void Function(Pointer<Void>),
          void Function(Pointer<Void>)>('ncnn_mat_destroy');

  final Pointer<Utf8> Function() version;
  final int Function() versionNumber;

  final Pointer<Void> Function() netCreate;
  final void Function(Pointer<Void>) netDestroy;
  final void Function(Pointer<Void>, Pointer<Void>) netSetOption;
  final int Function(Pointer<Void>, Pointer<Utf8>) netLoadParamMemory;
  final int Function(Pointer<Void>, Pointer<Uint8>) netLoadModelMemory;

  final Pointer<Void> Function() optionCreate;
  final void Function(Pointer<Void>) optionDestroy;
  final void Function(Pointer<Void>, int) optionSetNumThreads;
  final void Function(Pointer<Void>, int) optionSetUseVulkanCompute;
  final void Function(Pointer<Void>, int) optionSetUsePackingLayout;
  final void Function(Pointer<Void>, int) optionSetUseFp16Packed;
  final void Function(Pointer<Void>, int) optionSetUseFp16Storage;
  final void Function(Pointer<Void>, int) optionSetUseFp16Arithmetic;
  final void Function(Pointer<Void>, int) optionSetUseInt8Packed;
  final void Function(Pointer<Void>, int) optionSetUseInt8Storage;
  final void Function(Pointer<Void>, int) optionSetUseInt8Arithmetic;
  final void Function(Pointer<Void>, int) optionSetUseBf16Storage;
  final void Function(Pointer<Void>, int)? netSetVulkanDevice;
  final Pointer<Void> Function(Pointer<Void>) netGetOption;
  final int Function(Pointer<Void>) optionGetUseVulkanCompute;
  final int Function()? getGpuCount;

  final Pointer<Void> Function(Pointer<Void>) extractorCreate;
  final void Function(Pointer<Void>) extractorDestroy;
  final int Function(Pointer<Void>, Pointer<Utf8>, Pointer<Void>) extractorInput;
  final int Function(Pointer<Void>, Pointer<Utf8>, Pointer<Pointer<Void>>)
  extractorExtract;

  final Pointer<Void> Function(int width, int height, int channels,
          Pointer<Void> allocator)
  matCreate3d;
  final Pointer<Void> Function(
    Pointer<Uint8> pixels,
    int type,
    int width,
    int height,
    int stride,
    Pointer<Void> allocator,
  )
  matFromPixels;
  final void Function(
    Pointer<Void> mat,
    Pointer<Float> meanVals,
    Pointer<Float> normVals,
  )
  matSubstractMeanNormalize;
  final int Function(Pointer<Void>) matGetW;
  final int Function(Pointer<Void>) matGetH;
  final int Function(Pointer<Void>) matGetC;
  final Pointer<Void> Function(Pointer<Void>) matGetData;
  final Pointer<Void> Function(Pointer<Void>, int) matGetChannelData;
  final void Function(Pointer<Void>) matDestroy;
}
