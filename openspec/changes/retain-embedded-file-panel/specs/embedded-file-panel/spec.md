## ADDED Requirements

### Requirement: 文件卡片的会话随面板保留
系统 SHALL 在文件卡片首次可见时挂载原生会话，随面板临时离屏时保留同一会话。

#### Scenario: 暂时离屏
- **WHEN** 已经打开的卡片随面板隐藏
- **THEN** 停止展示与接收输入，回来沿用原会话

#### Scenario: 权限或生命周期结束
- **WHEN** 卡片被移除或文件操作被关闭
- **THEN** 释放原生会话并注销回调
