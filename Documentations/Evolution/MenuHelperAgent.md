# MenuHelperAgent 与「在 herdr 中打开」：实现说明

> 配套提案见 [0002 - 在 herdr 中打开 Finder 文件夹，动作改由 Agent 执行](0002-open-in-herdr.md)。
> 本文记录实际落地的实现、与提案的差异，以及验证边界。面向维护者。

## 背景与目标

Finder 扩展必须留在 App Sandbox（沙盒）里，而「在 herdr 中打开」要运行沙盒外的 `herdr` 命令行。于是新增 `MenuHelperAgent`：嵌在主 App 的 `Contents/Helpers/` 里、由 launchd 按需拉起的 App 形式 LaunchAgent。扩展只把「动作 + 选中的 URL」通过 XPC 发给它，执行和所有用户可见的反馈都在 Agent 里。`Open in herdr` 是第一个走这条路的动作，以后其余动作也会迁过来。

## 关键设计决策

### Mach 服务名只有一个来源

`Configs/Common.xcconfig` 中的 `MENUHELPER_AGENT_MACH_SERVICE_NAME`（`<主 App 的 bundle identifier>.Agent`）展开到下面几处：

- 扩展 entitlement 的 `com.apple.security.temporary-exception.mach-lookup.global-name`；
- 主 App、扩展、Agent 三份 Info.plist 的 `MenuHelperAgentMachServiceName`，代码经 `AgentService.machServiceName(in:)` 读取；
- 主 App 的 Run Script 生成的 launchd plist：文件名、`Label`、`MachServices` 的键。

不要在代码里写死服务名。本机同时装着 Debug 与 Release，两边的名字必须不同：`com.JH.MenuHelperDebug.Agent` 与 `com.JH.MenuHelper.Agent`。

### launchd plist 在构建时用 heredoc 一次写出

`Label` 要随构建配置变化，而放进 bundle 的 plist 文件不会展开构建变量，所以由主 App 的 Run Script 阶段「Generate MenuHelperAgent launchd Property List」写出 `Contents/Library/LaunchAgents/$(MENUHELPER_AGENT_MACH_SERVICE_NAME).plist`，再用 `plutil -lint` 校验。

没有按提案用 `plutil -insert` 逐键插入：`plutil` 的 keypath 是 KVC（Key-Value Coding）键路径，以 `.` 分隔，而 `MachServices` 下的键正是带点的服务名，会被拆成多层字典。

该阶段设为每次构建都运行（`alwaysOutOfDate`）：输出完全由构建变量决定，没有可声明的输入文件；它只写一个小文件。输出路径已声明，所以项目开着 `ENABLE_USER_SCRIPT_SANDBOXING` 时也能写入。

### 注册用「指纹」判断是否过期

`SMAppService.register()` 对已注册的 agent 什么也不做，而 launchd 会一直运行注册时 plist 指向的那个程序。所以主 App 每次启动时，把 launchd plist 的内容和 App 自身路径组成 `AgentRegistrationFingerprint`，与上次注册成功时存进 `UserDefaults.standard`（键 `AGENT_REGISTERED_FINGERPRINT`）的那份比较。决策在 `AgentRegistrationPolicy.launchStep` 里，有单元测试：

- `.notRegistered` / `.notFound` → 注册。`.notFound` 不当成已注册，因为对系统找不到的 agent 调 `unregister()` 会失败。
- `.enabled` 且指纹相同 → 不动；指纹不同（plist 变了，或 App 被移动、换了一份）→ 先 `await unregister()` 再 `register()`。
- `.requiresApproval`（用户在系统设置里关掉了）→ 不动，保留用户的选择。

`SMAppService` 不是 `Sendable`，每次调用都新建实例，不在 `await` 两侧复用同一个。

### 扩展每次请求新建 XPC session，Agent 先回复再执行

- 扩展进程和 Finder 活得一样久。如果第一次连接时 Agent 还没注册，那条 `XPCSession` 会永久失效，所以 `AgentClient.send` 每次都新建 session，收到回复后 `cancel`。
- `AgentRequestListener` 解码请求后立即返回 `AgentRequestAcknowledgement`，然后才执行。扩展从不等待 herdr 命令或 Agent 弹出的对话框。
- `XPCListener` 的回调是 `@Sendable` 的，在 XPC 自己的队列上运行，不能直接碰主 actor 上的状态；执行统一经 `Task { @MainActor in … }` 交给 `AgentRequestPerformer`。
- 不校验来访进程的代码签名，理由见提案。macOS 26 起才有 `XPCPeerRequirement`；以后若要加，只能放在 `#available(macOS 26, *)` 分支里。

### 不依赖 PATH 找 herdr

launchd 拉起的进程 PATH 很短。`HerdrWorkspacePlanner.herdrExecutableCandidateLocations` 按顺序查 `/opt/homebrew/bin`、`/usr/local/bin`、`~/.local/bin`；都没有时弹窗列出查过的位置。

### 同时读两个输出管道

`ProcessCommandRunner` 在后台读 standard error 的同时在当前线程读 standard output。只顺序读一个的话，子进程写满另一个管道的缓冲区后会永远阻塞。

### 共享源码一律显式 `nonisolated`

`Shared/Agent/` 的文件同时编进主 App（默认隔离 `MainActor`）、扩展（`nonisolated`）、Agent（`MainActor`）和 SwiftPM 的 `MenuHelperAgentCore`。类型都显式标 `nonisolated`，不论编进哪个 target 隔离都一样。

### Agent 不用 nib，自己写入口

Xcode 模板的 `AppDelegate.swift`、`MainMenu.xib` 和空的资源目录都已删除。`MenuHelperAgentMain` 手动创建 `NSApplication`，并用 `withExtendedLifetime` 持有 delegate（`NSApplication.delegate` 是 weak）。`LSUIElement = YES`，没有 Dock 图标。Agent 没有自己的图标，弹窗借用外层 MenuHelper.app 的图标。

## 模块结构

```text
Shared/Agent/                          同时是 SwiftPM target MenuHelperAgentCore
├── AgentRequest.swift                 请求、回复，以及从 Info.plist 读取服务名
├── AgentRegistrationPolicy.swift      注册状态 + 指纹 → 启动时的注册动作
├── HerdrWorkspacePlanner.swift        选中项 → 文件夹；workspace list → focus 或 create；查找 herdr；解析报错
├── HerdrWorkspaceOpener.swift         依次运行 herdr 命令，失败时带上 herdr 的原始报错
├── CommandRunner.swift                CommandRunning 协议与基于 Process 的实现
└── TerminalApplication.swift          可提到前台的终端列表与默认选择

Shared/GroupUserDefaults.swift         UserDefaults.group，从 MenuItemStore.swift 挪出，Agent 也要用
MenuHelperExtension/AgentClient.swift  把请求发给 Agent，失败只记日志
MenuHelper/Agent/AgentRegistration.swift  启动时注册 Agent，设置页显示其状态

MenuHelperAgent/                       Agent target，Xcode 同步文件夹，新文件自动加入
├── MenuHelperAgentMain.swift          入口
├── AgentApplicationDelegate.swift     启动 XPCListener
├── AgentRequestListener.swift         接受 session、解码请求、先回复
├── AgentRequestPerformer.swift        执行动作、激活终端、弹窗
├── Localizable.xcstrings
└── Info.plist、MenuHelperAgent.entitlements   被 exception set 排除在 target 成员之外
```

`Shared/` 下的文件按 target 成员分配：

| 文件 | 主 App | 扩展 | Agent |
|------|:---:|:---:|:---:|
| `AgentRequest.swift`、`GroupUserDefaults.swift`、`StringExtension.swift` | ✓ | ✓ | ✓ |
| `AgentRegistrationPolicy.swift` | ✓ | | |
| `TerminalApplication.swift` | ✓ | | ✓ |
| `HerdrWorkspacePlanner.swift`、`HerdrWorkspaceOpener.swift`、`CommandRunner.swift` | | | ✓ |

三个 target 都依赖 FrameworkToolbox 的 `OSToolbox`，新代码用 `@Loggable` 与 `#log` 记日志。

## 核心数据流

1. Finder 中点击「在 herdr 中打开」。扩展调 `AgentClient.send(AgentRequest(action: .openInHerdr, fileLocations:))`。
2. Agent 未运行时，launchd 按 `MachServices` 拉起它。Agent 解码请求并回复。
3. `AgentRequestPerformer.openInHerdr`：
   1. 选中项归一成文件夹：文件夹取本身，文件取所在文件夹，指向文件夹的符号链接按文件夹处理；重复的只保留第一次出现的位置。
   2. 找到 herdr，运行 `herdr workspace list`。
   3. 对每个文件夹：若某个 workspace 的 `worktree.checkout_path` 解析符号链接后与它相同，运行 `herdr workspace focus <id>`；否则运行 `herdr workspace create --cwd <路径> --focus`。
   4. 全部成功后用 `NSWorkspace.openApplication` 激活设置中选定的终端。设置存于 App Group 的 `HERDR_TERMINAL_APPLICATION_BUNDLE_IDENTIFIER`；未设置或已卸载时用 iTerm，再退到 Terminal。
   5. 任何一步失败：`NSAlert` 显示 herdr 的原始报错（例如 herdr 没在运行），剩下的文件夹不再处理。

## 把现有动作迁到 Agent

1. 在 `AgentAction` 加一个 case。扩展与 Agent 来自同一次构建，不需要兼容旧的原始值。
2. 在 `AgentRequestPerformer.perform` 加对应分支，把执行逻辑与弹窗搬过来。
3. 扩展 `MenuItemClickable.performAction` 中对应分支改成调用 `AgentClient.send`。
4. 用到的 `Shared/` 源码加进 Agent target；`MenuHelperAgent/` 下的新文件不用改工程。

## 与提案的差异

- launchd plist 用 heredoc 写出，而不是 `plutil` 逐键插入，原因见上。
- 选中项是指向文件夹的符号链接时，打开它指向的文件夹。提案只写了「选中文件时用它所在的文件夹」，没有覆盖符号链接。
- 「文件夹」设置页的权限说明原先写着主 App 和扩展都是沙盒二进制，并列出主 App 需要的用户选择文件读权限。主 App 去沙盒后这两行不再成立，改为「扩展是沙盒二进制，主 App 不在沙盒中」。
- 设置页的 herdr 一节只在「在 herdr 中打开」动作启用时显示，与「拷贝」「新建文件」两节一致。
- Agent 的部署目标是 macOS 15.0，与主 App 相同；扩展仍是 14.0。

## 验证

- 单元测试在 `Tests/MenuHelperAgentCoreTests/`（Swift Testing，经 `Package.swift` 运行）：
  - `HerdrWorkspaceOpenerTests.swift`：新建；已有 checkout 时 focus；经符号链接的路径也能匹配；herdr 报错原样带出；多个文件夹按顺序执行；选中项归一；herdr 的查找顺序。
  - `AgentRegistrationPolicyTests.swift`：各注册状态与指纹的组合；终端的默认选择。
  - `ProcessCommandRunnerTests.swift`：两个输出流分开收集、退出码；两边各 256 KiB 输出不死锁。
- Debug 与 Release 构建产物核对：Agent 位于 `Contents/Helpers/`；launchd plist 的文件名与内容按配置区分；扩展 entitlement 中的服务名与 plist 一致；主 App 与 Agent 没有 `app-sandbox`、开着 hardened runtime；`codesign --verify --deep --strict` 通过。
- **尚未进行**的人工验证：Agent 注册后由 launchd 拉起；Finder 中点击后 herdr 切到对应 workspace、终端被提到前台；herdr 未运行时弹窗。

## 已知降级

- 扩展发不出请求（Agent 未注册或被用户关掉）时只写日志，Finder 里没有任何提示。这是「扩展只发请求」的直接后果，设置页的 Agent 状态是唯一的可见线索。
- 去重只对 git 仓库有效：herdr 只为 git checkout 报告 `checkout_path`，同一个非 git 文件夹每次都会新建 workspace。
- 只连 herdr 的默认会话。
- Agent 弹窗前调用 `NSApp.activate()`。macOS 14 起激活是协作式的，尚未确认弹窗一定出现在最前面。

## 调试

- Agent 是否已由 launchd 加载：`launchctl print gui/$(id -u)/com.JH.MenuHelperDebug.Agent`（Release 去掉 `Debug`）。
- 日志：`log stream --predicate 'subsystem == "com.JH.MenuHelper"'`，扩展与 Agent 的 `#log` 都在这个 subsystem 下。

## 延伸阅读

- [0002 - 在 herdr 中打开 Finder 文件夹，动作改由 Agent 执行](0002-open-in-herdr.md)
- [`SMAppService`](https://developer.apple.com/documentation/servicemanagement/smappservice)
- [`XPCListener`](https://developer.apple.com/documentation/xpc/xpclistener)
