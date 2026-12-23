# 0004 - 应用图标改为分层格式，菜单图标跟随系统图标样式

- **状态**: Implemented
- **创建日期**: 2026-12-23
- **最后更新**: 2026-12-23
- **配套文档**: [访达菜单图标性能优化](FinderMenuIconPerformance.md)的「图标样式」一节

## 摘要

换上新的应用图标：文件夹右下角叠一张菜单卡片。图标支持浅色、深色和着色外观。Finder 菜单里的图标，包括 MenuHelper 自己的和其他应用的，都跟随「外观」设置里的图标样式。

## 动机

旧图标是一组固定的 PNG，只有一种外观，在深色图标样式下与其他应用不一致。菜单里的动作项用的是打包进扩展的固定图片，同样不会变化。菜单图标的磁盘缓存只认应用有没有更新，切换图标样式后，其他应用的图标会一直停在旧样式。

## 前期调研

- **Apple 的建议**：Human Interface Guidelines 的 App icons 一页建议使用 Icon Composer 格式，用少量实心、相互叠放的形状，高光和阴影交给系统。
- **`NSWorkspace.icon(forFile:)` 返回的就是当前图标样式的图标**：实测在深色样式下，不论用 `aqua` 还是 `darkAqua` 外观绘制，得到的都是深色版。
- **图标样式存在全局偏好里**：SkyLight 的 `SLSIconAppearanceConfiguration` 读写 `AppleIconAppearanceTheme`、`AppleIconAppearanceTintColor`、`AppleIconAppearanceCustomTintColor`。这几个键没有公开文档。

## 提议方案

- **应用图标**：`MenuHelper/AppIcon.icon`，由主 App 和 `MenuHelperAgent` 共用。macOS 26 及以上跟随系统样式；更早的系统使用 Xcode 编译时生成的浅色版。
- **主窗口与 README 的图片**：从同一份 `.icon` 导出浅色、深色两张 PNG。Icon Composer 的 `ictool` 导出的是 Display P3 色域，要先转成 sRGB 再去掉色彩描述，否则颜色会偏灰。
- **动作菜单项**：改为向系统取 MenuHelper 自己的图标，与其他应用走同一套缓存，扩展不再打包图片。
- **菜单图标缓存**：条目记录生成时的图标样式，不一致就重新生成。Finder 同步等待菜单，所以先返回旧图标，在后台生成新的，下一次菜单更新。

### 非目标

- 不为旧系统提供深色图标：旧系统没有图标样式这个设置。
- 不更新 `MenuHelper-Icon.sketch`：它是旧图标的源文件，新图标直接用 Icon Composer 编辑 `AppIcon.icon`。

## 改动地图

| 文件 / 类型 | 动作 | 改什么 |
|---|---|---|
| `MenuHelper/AppIcon.icon` | 新增 | 五个 SVG 图层与浅色、深色填充 |
| `MenuHelper/Assets.xcassets/AppIcon.appiconset` | 删除 | 由 `AppIcon.icon` 取代 |
| `MenuHelper/Assets.xcassets/icon.imageset` | 修改 | 主窗口图标，浅色与深色各一套 |
| `MenuHelperExtension/Assets.xcassets/icon.imageset` | 删除 | 动作项不再使用固定图片 |
| `MenuHelper.xcodeproj` | 修改 | 两个 target 引用 `AppIcon.icon`；`MenuHelperAgent` 设置 `ASSETCATALOG_COMPILER_APPICON_NAME` |
| `Shared/Cache/AppIconCache.swift` · `AppIconCache` | 修改 | 内存与磁盘缓存记录图标样式，新增 `iconStyleProvider` 注入点 |
| `Shared/Model/ActionMenuItem.swift` · `ActionMenuItem` | 修改 | 图标取自 `iconApplicationLocation`，即 MenuHelper 应用本身 |
| `MenuHelperExtension/FinderSync.swift`、`Shared/Channel/FinderCommChannel.swift` | 修改 | 预热缓存时包含 MenuHelper 自己 |
| `Tests/MenuHelperIconCacheTests/AppIconCacheTests.swift` | 修改 | 样式变化后内存与磁盘缓存都不得沿用旧图标 |

## 架构图

```text
  before
    ActionMenuItem -> bundled light PNG ------------------> menu
    AppMenuItem    -> AppIconCache [path + modified date] -> menu

  after
    ActionMenuItem --+
                     +-> AppIconCache [path + modified date + icon style] -> menu
    AppMenuItem    --+        ^ miss: NSWorkspace.icon(forFile:)
```

## 界面原型图

无：只替换图标，布局不变。

## 实测结果

- 两个缓存测试在旧实现上失败、在新实现上通过；`swift test` 与 MenuHelper scheme 的构建通过。
- 主 App 与 Agent 的产物都含浅色、深色、着色三种图标。
- 正式版扩展在深色图标样式下生成的 12 个菜单图标都是当前样式。
- 未做：实际切换系统图标样式后查看菜单。

## 决策日志

| 日期 | 决定 | 理由 |
|------|------|------|
| 2026-12-23 | 采用「文件夹 + 菜单卡片」 | 用户从三版草图中选定；否决「文件夹 + 命令提示符」与「菜单 + 指针」 |
| 2026-12-23 | 菜单图标缓存按图标样式区分，范围包含其他应用 | 只修动作项的话，切换样式后其他应用的图标仍会停在旧样式 |
| 2026-12-23 | 每次取图标时比较样式，不监听通知 | 对应的通知没有公开；代价是切换后的第一次菜单可能仍是旧图标 |
| 2026-12-23 | Implemented，落地在 `release/4.0`，编号 0004；提案在实现后补写 | 没有新术语；缓存的约束写进已有的菜单图标文档，不另写实现说明 |
