## Context

面板失活会令文件卡片移除宿主视图。

## Decisions

embedded-file-panel。lib/workspace/widgets/cards/file_manager_surface.dart 中的 FileManagerSurface 分离首次挂载与离屏，挂载期间由同一视图持有会话。

## Risks / Trade-offs

暂时离屏时保留原生视图占用的内存，撤销焦点与跨卡片新建标签的回调。返回面板后重新登记原会话的回调。关闭或切换为只读模式时释放视图。
