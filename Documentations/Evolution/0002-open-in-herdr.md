# 0002 - 在 herdr 中打开 Finder 文件夹，动作改由 Agent 执行

- **状态**: Implemented
- **创建日期**: 2026-10-07
- **最后更新**: 2026-10-08
- **配套文档**: [MenuHelperAgent 与「在 herdr 中打开」实现说明](MenuHelperAgent.md)

## 摘要

新增内置动作「在 herdr 中打开」（`Open in herdr`）：在 Finder 右键菜单或工具栏菜单点击后，让正在运行的 herdr 以该文件夹为工作目录新建一个 workspace 并切过去，再把终端 App 提到前台。它替代现在「在 herdr 里手动新建 workspace 再 `cd` 到项目」的流程。

为此引入一个不在沙盒里、以 App 形式存在的 LaunchAgent：`MenuHelperAgent`。Finder 扩展只负责发请求，动作由 Agent 执行。这是长期方向：之后要把扩展里现有的全部动作都迁到 Agent，本批次只让新动作走这条路。同一批次去掉主 App 的 App Sandbox。

## 方案

**进程分工**

| 进程 | 沙盒 | 做什么 |
|---|---|---|
| Finder 扩展 | 在 | 生成菜单；点击后把「哪个动作 + 选中的 URL」发给 Agent，不执行任何操作 |
| `MenuHelperAgent`（`Contents/Helpers/MenuHelperAgent.app`） | 不在 | LaunchAgent，launchd 按需拉起。`LSUIElement`，没有 Dock 图标；执行动作，失败时由它弹窗 |
| 主 App | 去掉 | 设置界面；启动时注册或更新 Agent |

做成 App 而不是命令行工具，是为了以后迁过来的动作能弹窗口和打开面板（例如「更改符号链接目标」用到的 `NSOpenPanel`）。

**通信**

- 扩展的 entitlement 加 `com.apple.security.temporary-exception.mach-lookup.global-name`，值为 Agent 的 mach 服务名。这与 ReverseEngineeringToolbox 的 FinderSyncHelper 是同一套结构，已在本机验证可行。
- 用系统 `XPC` 框架的 Swift API：扩展用 `XPCSession(machService:)`，Agent 用 `XPCListener(service:)`，消息是 `Codable` 类型，不加第三方依赖。
- 请求为 `AgentRequest { action, fileLocations }`，`action` 是枚举，本批次只有 `openInHerdr`，以后迁过来的动作往里加分支。
- 沿用 ReverseEngineeringToolbox 的两条经验：
  - 扩展每次请求新建一个 session：如果第一次连接时 Agent 还没注册，那条连接会失效且不再恢复，而扩展进程和 Finder 活得一样久。
  - Agent 收下请求就回复，然后才执行动作；用户看到的反馈全部来自 Agent。
- 不校验来访进程的代码签名：Agent 以同一用户身份运行，能发请求的进程本来就能自己做这些操作。

**Debug 与 Release 分开**

本机同时装着 MenuHelper 和 MenuHelperDebug，所以 Agent 的 label 和 mach 服务名都取 `<主 App 的 bundle identifier>.Agent`，即 `com.JH.MenuHelper.Agent` 与 `com.JH.MenuHelperDebug.Agent`：

- 扩展的 entitlement 和 Info.plist 都用构建变量展开出这个名字，代码从 Info.plist 读取，不写死。
- launchd plist 不展开构建变量，由 Run Script 构建阶段在构建时用 `plutil` 写出 `Contents/Library/LaunchAgents/<名字>.plist`。

**注册**（主 App，`SMAppService.agent(plistName:)`）

- 主 App 启动时：
  - 未注册（`.notRegistered` / `.notFound`）→ 注册。
  - 已启用（`.enabled`）但 plist 与上次注册时存下的不同 → 先注销再注册。原因是 `register()` 对已注册的 agent 什么也不做。
  - 被用户在系统设置里关掉（`.requiresApproval`）→ 不动，保留用户的选择。
- 设置页显示 Agent 状态；被关掉时给出「打开登录项设置」按钮（`SMAppService.openSystemSettingsLoginItems()`）。
- 以后所有动作都依赖 Agent，所以启动时自动注册，不像 ReverseEngineeringToolbox 那样让用户手动安装。

**`Open in herdr` 动作**

- 入口：新增 `ActionMenuItem`，key 为 `Open in herdr`，`actionIndex` 为 5。`MenuItemStore` 已有按 key 补齐缺失内置动作的逻辑，老用户会自动在动作列表末尾看到它。
- 目录：没有选中项时用 `targetedURL()`；选中文件夹时每个各开一个 workspace；选中文件时用它所在的文件夹。
- Agent 调用 `herdr` 命令行，按顺序在 `/opt/homebrew/bin`、`/usr/local/bin`、`~/.local/bin` 中查找。launchd 拉起的进程 PATH 很短，不能依赖 PATH。
  - 先运行 `herdr workspace list`。若某个 workspace 的 `worktree.checkout_path` 等于目标路径，就运行 `herdr workspace focus <id>`，不重复创建。去重只对 git 仓库有效，因为 `WorkspaceInfo` 没有 cwd 字段。
  - 否则运行 `herdr workspace create --cwd <路径> --focus`。workspace 名称由 herdr 自动生成。
  - 带 `--focus` 时，herdr 会把所有已连接的 TUI 客户端切到新 workspace（herdr v0.9.3 `src/server/headless/client_views.rs` 中的 `focus_all_shell_clients_on_default_target`）。
- 成功后激活设置里选定的终端 App（默认 iTerm，未安装时用 Terminal）。设置项存在 App Group 的 `UserDefaults.group` 里，Agent 带 App Group entitlement 读取。
- 找不到 `herdr` 或命令失败（包括 herdr 没在运行）：Agent 弹 `NSAlert`，写明原因。

**主 App 去沙盒**

- 主 App 的 `ENABLE_APP_SANDBOX` 改为 `NO`，并删掉 entitlement 中的 `app-sandbox` 与 `files.user-selected.read-only`；保留 `application-groups` 和 `ubiquity-kvstore-identifier`。
- 影响面：
  - 主 App 自己的 standard defaults 会从容器移到 `~/Library/Preferences/`。现有内容只有窗口位置这类 UI 状态，不做迁移。
  - 共享设置走 App Group，不受影响。
  - 文件夹书签由扩展创建；主 App 解析失败时已有回退分支，不受影响。

**测试与验证**

- 纯逻辑放进 `Package.swift` 下的新 target，用 Swift Testing 测试：
  - 请求的编解码；
  - 选中项到目录的归一；
  - 由 `workspace list` 的输出决定 focus 还是 create；
  - 查找 `herdr` 的顺序；
  - Agent 注册时该不该先注销。
  - 运行命令和查询系统状态都经协议注入，测试里换成假实现。
- 构建后核对产物：
  - Agent 在 `Contents/Helpers/`；
  - launchd plist 的名字与内容按 Debug / Release 区分；
  - 扩展 entitlement 里的 mach 服务名与 plist 一致；
  - Agent 和主 App 不在沙盒、开着 hardened runtime；
  - `codesign --verify --deep --strict` 通过。
- 只能人工验证（需要用户在 Finder 里操作）：Agent 注册后被 launchd 拉起，点击菜单后 herdr 切到新 workspace、iTerm 到前台，herdr 没运行时弹窗。

**未经询问即采用的假设**

- 本批次只把新动作放进 Agent，现有五个动作留在扩展里，迁移另起提案；请求格式已为多动作预留。
- 只连 herdr 的默认会话。
- 继续在 `release/4.0` 上实现，与提案 0001 相同。

## 决策日志

| 日期 | 决定 | 理由 |
|------|------|------|
| 2026-10-07 | Created as Draft | 用户原始描述：「功能直接写进 MenuHelper，这是我自己的 fork 可以顺便改，主 App 去掉沙盒，Extension 必须要沙盒就用 entitlement 解决」 |
| 2026-10-07 | 不做独立的包装 App | 上一轮提出过「AppleScript 小程序 + shell 脚本，由 MenuHelper 当普通 App 打开」，用户要求直接集成进 MenuHelper |
| 2026-10-07 | 否决扩展用 `temporary-exception.sbpl` 直连 herdr socket | 该 entitlement 没有文档，在开发证书签名的扩展里能否生效未经验证；`mach-lookup.global-name` 有文档，且已在 ReverseEngineeringToolbox 中验证可行 |
| 2026-10-07 | 动作由 App 形式的 LaunchAgent 执行，扩展只发请求 | 用户要求，并计划之后把全部动作迁到 Agent；做成 App 是为了迁过来的动作能弹窗口和面板 |
| 2026-10-07 | Agent 调 herdr 命令行，不实现 socket 协议 | Agent 不在沙盒里；命令行是 herdr 对外的稳定接口，socket 协议版本会随 herdr 升级变化 |
| 2026-10-07 | 用系统 XPC 框架的 Swift API，不用 SwiftyXPC | 部署目标 macOS 14 已覆盖 `XPCSession` / `XPCListener`，无需新增依赖 |
| 2026-10-07 | Accepted；MenuHelperAgent target 由用户在 Xcode 中用 macOS App 模板创建，其余工程改动由 agent 直接编辑 `project.pbxproj` | 用户在唯一一轮澄清提问中选择自己建 target，未对方案中列出的假设提出异议 |
| 2026-10-08 | Implemented，落地到 `release/4.0` 时编号为 0002 | 用户要求「弄完直接提交推送」。代码、测试与文档在同一个 commit；与本提案的差异记在配套实现说明的「与提案的差异」一节。Finder 中的人工验证尚未进行 |
| 2026-10-08 | 配套一份实现说明，不新建术语表 | 实现里有多处代码看不出的约束：服务名的单一来源、launchd plist 的生成方式、注册指纹、XPC 回调的隔离。项目没有术语表，新名词 `MenuHelperAgent` 在两份文档里就地解释 |
