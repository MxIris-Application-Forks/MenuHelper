# MenuHelper 内部文档

- [Evolution 提案状态](Evolution/README.md)：列出需要审批的功能与架构提案，并保留早期演进记录入口。
- [更改 Finder 所选符号链接目标](Evolution/0001-change-symbolic-link-target.md)：设计选择新目标、确认旧/新位置、原子替换链接及结果提示的完整流程。
- [在 herdr 中打开 Finder 文件夹，动作改由 Agent 执行](Evolution/0002-open-in-herdr.md)：引入不在沙盒里的 App 形式 LaunchAgent 执行 Finder 动作，扩展只发请求；首个动作是在 herdr 中新建或切换 workspace，同时去掉主 App 的沙盒。
- [已挂载的卷改为实时查询，不再写进目录列表](Evolution/0003-live-mounted-volumes.md)：目录列表只存用户自己加的目录，可见的卷实时合并，并清理旧版本写入的卷。
- [应用图标改为分层格式，菜单图标跟随系统图标样式](Evolution/0004-layered-app-icon.md)：新图标支持浅色、深色与着色外观，菜单图标缓存按系统图标样式区分。
- [MenuHelperAgent 与「在 herdr 中打开」实现说明](Evolution/MenuHelperAgent.md)：记录服务名来源、launchd plist 生成、注册指纹、XPC 约束、迁移动作的步骤与调试方法。
- [符号链接目标替换实现说明](Evolution/SymbolicLinkTargetReplacement.md)：记录为何使用 Darwin `rename`、如何保留旧链接以及配置迁移边界。
- [访达菜单图标性能优化](Evolution/FinderMenuIconPerformance.md)：说明菜单图标缓存的延迟原因、缩略图方案、图标样式的处理、迁移方式与回归测试。
- [Swift 并发隔离改造](Evolution/SwiftConcurrencyIsolation.md)：记录主应用与 Finder 扩展采用不同隔离策略的原因、实现边界和验证方式。
