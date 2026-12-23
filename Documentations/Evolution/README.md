# Evolution 提案

- **项目类型**: App

本目录沿用项目已有的 `Documentations/Evolution/` 路径。编号且使用 kebab-case 文件名的是需要审批的 Evolution 提案；既有 PascalCase 文件为早期演进记录。

## 提案状态

| 编号 | 标题 | 状态 |
|------|------|------|
| 0001 | [更改 Finder 所选符号链接目标](0001-change-symbolic-link-target.md) | Implemented |
| 0002 | [在 herdr 中打开 Finder 文件夹，动作改由 Agent 执行](0002-open-in-herdr.md) | Implemented |
| 0003 | [已挂载的卷改为实时查询，不再写进目录列表](0003-live-mounted-volumes.md) | Implemented |
| 0004 | [应用图标改为分层格式，菜单图标跟随系统图标样式](0004-layered-app-icon.md) | Implemented |

## 早期演进记录

- [访达菜单图标性能优化](FinderMenuIconPerformance.md)
- [Swift 并发隔离改造](SwiftConcurrencyIsolation.md)

## 配套实现说明

- [符号链接目标替换](SymbolicLinkTargetReplacement.md)：记录原子替换、路径表示、配置迁移与验证边界。
- [MenuHelperAgent 与「在 herdr 中打开」](MenuHelperAgent.md)：记录 Mach 服务名的单一来源、launchd plist 的生成、注册指纹、XPC 约束，以及把动作迁到 Agent 的步骤。
