## Context

Breeze 合并 63da6849 保留了 Rossi 本地呈现链路，并修改了历史后台写入。邻页位图与原生帧有各自的生命周期。

## Decisions

- 在 lib/page/comic_read/widgets/image/read_image_widget.dart 的本地分支及 lib/reader/image_surface.dart 的 ImageSurface 统一位图目标宽度。邻页预取仍走 lib/reader/neighbor_page_prefetch.dart，按目标变化隔离在途请求。
- 只保留视口级位图，避免常驻原图。代价是邻页位图可能占用更多内存，快速连翻时预取仍可能赶不上。
- 在 lib/page/comic_read/controller/reader_history_controller.dart 的 ReaderHistoryController 管理一次性就绪，在 lib/service/reader/reader_history_service.dart 的 ReaderHistoryService 串行结束保存。保留会话隔离和无变化时跳过写入。
- 历史仓库 putInWorker 仅把序列化交给后台，异步写入使用已初始化的数据库句柄。条漫在自动恢复或切换布局时忽略旧视口通知，手动拖动优先。
- 全局本机偏好放在 SharedPreferences，独立于书级配置和同步。未设置时默认开启，已保存的关闭选择继续生效。开启后用系统应用缓存目录，并为每次打开建立独立临时目录。归档整体复制，文件夹只复制 Rust 页表中列出的内容。校验完整性后才交给 CPU 会话和 GPU open。复制失败回到原路径。离开时清理副本，重开重新读取原文件。
- LocalPageSource.path、Doc、历史、封面引用与翻译/超分归属保留原路径。rasterTargetFor、getPageFilePath 和原生读页会话使用副本。页面取消时不得发布过期会话。

## Integration boundaries

- 本地页由 `lib/page/comic_read/bloc/page_bloc.dart` 的 `PageBloc._fetchPages` 和 `method/local_read_source_adapter.dart` 的 `getLocalComicEpInfo` 交接。用当前请求代次与 Bloc 生命周期拒绝过期结果。
- `lib/reader/local_read_copy.dart` 的 `LocalReadCopy.create/release` 管理临时目录。文件分块复制并核对长度、修改时间，目录还需复核页表。取消会清理，异常退出超过一天的遗留目录在后续复制时回收。系统应用缓存通常在内置盘，未根据设备类型自动开关。每个会话独立复制，不长期占用空间。
- `lib/reader/local_page_source.dart` 的 `openForReading` 保留原路径，`lib/reader/gpu_present_controller.dart` 的 `present/prepareNeighbor` 按实际栅格目标打开并按来源实例隔离。页表解析失败或关闭时释放原生会话。
- `widgets/modes/read_mode_slot_builder.dart` 和 `read_mode_image_builder.dart` 保持本地图片从未知到已知尺寸时的组件身份。双页两张都属于当前槽，只有主图驱动纹理。列模式由 `view/parts/comic_read_interaction_part.dart` 与 `widgets/modes/column_mode.dart` 协同忽略布局期间的过期视口。
- `lib/database/repositories/unified_comic_repository_impl_io.dart` 的 `putInWorker` 复用 Rust 连接。阅读设置只在 `widgets/settings/reader_settings_read_extras.dart` 接入 `lib/service/reader/reader_local_copy_preference.dart`，沿用现有设置开关、排版和颜色。
