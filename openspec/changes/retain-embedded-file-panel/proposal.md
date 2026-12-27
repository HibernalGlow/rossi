## Why

面板失活会令文件卡片移除宿主视图。

## What Changes

BUGFIX / BEHAVIOR / INTEGRATION。文件卡片的会话随面板保留。

## Capabilities

### New Capabilities

- embedded-file-panel，内嵌文件卡片的生命周期

## Impact

lib/workspace/widgets/cards/file_manager_surface.dart 中的 FileManagerSurface 分离首次挂载与离屏，挂载期间由同一视图持有会话。

本次不改变界面样式或发布版本。
