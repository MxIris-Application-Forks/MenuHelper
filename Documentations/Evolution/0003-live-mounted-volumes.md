# 0003 - 已挂载的卷改为实时查询，不再写进目录列表

- **状态**: Implemented
- **创建日期**: 2026-12-23
- **最后更新**: 2026-12-23
- **配套文档**: 无

## 摘要

设置页「Finder 同步文件夹」列表只保存用户自己加的目录。当前挂载着的可见卷由程序实时查出，和列表合并后交给 Finder，卸载后自动消失。旧版本写进列表的卷在主 App 首次启动时清理一次，清理前备份。

## 动机

旧版扩展每收到一次挂载通知，就把那个卷永久存进 `SYNC_ITEMS`，卸载后也不删除。安装包（DMG）、模拟器运行时、系统更新与 cryptex 的临时挂载点全都混了进来。在一台实际使用的机器上，列表积累到 755 条，其中 717 条的路径已经不存在，用户自己加的目录淹没在里面。

## 前期调研

- **`/` 盖不住其他卷**（推断，读 macOS 27.2 的 Finder 反汇编得出）：Finder 沿父目录逐级向上判断一个项目是否在注册的目录之内，而其他卷的上级是「电脑」，不是 `/`。所以仍然要逐个注册卷。
- **可见卷有现成接口**：`FileManager.mountedVolumeURLs(includingResourceValuesForKeys:options:)` 加 `.skipHiddenVolumes`，会跳过以 `nobrowse` 挂载的卷。实测返回 `/` 和 13 个 `/Volumes` 下的卷，模拟器运行时与 cryptex 都不在其中。
- **云盘里没有右键菜单是 Finder 的限制**：`-[FIFinderSyncExtensionHost_Badging interestedInNode:]` 对由 File Provider 管理的项目（`FPItem`）直接返回否，与注册了哪些目录无关。工具栏菜单不经过这项检查。macOS 26 的 Finder 有同样的判断。

## 提议方案

- **交给 Finder 的目录** = 用户列表 + 当前可见的卷。启动卷 `/` 只有用户自己加了才算，否则右键菜单会默认出现在所有位置。
- **何时重算**：载入或刷新列表时，以及卷挂载、卸载、改名时。结果与上次相同就不通知 Finder，因为隐藏卷的挂载很频繁。
- **默认列表**只剩用户主目录和 `/Applications`。
- **清理旧数据**：旧数据没有记录某一条是谁加的，只能按条目本身判断：
  - 保留 `/`；
  - 删除系统工具专用的挂载位置：`/System/Volumes/`、`/Library/Developer/CoreSimulator/`、`~/Library/Developer/` 之下的条目；
  - 删除本身就是卷的条目，挂载时会被自动包含；
  - 删除路径已不存在的条目，但保留 `/Volumes/<卷>/` 之下的子目录，因为那块磁盘可能只是没接上。
- **清理由主 App 做**，在任何列表载入之前执行一次；已经载入旧列表的实例会在下次保存时把旧数据写回去。原列表存到 `SYNC_ITEMS_BEFORE_VOLUME_REMOVAL`，完成标记是 `REMOVED_RECORDED_VOLUMES`。
- **设置页说明**加两句：已挂载的卷自动包含；Finder 不在 iCloud 云盘和其他云存储中显示右键菜单。

### 非目标

- 不提供排除某个卷的开关：旧版删掉的卷下次挂载时也会回来，没有人依赖这个能力。
- 不解决云盘里没有右键菜单的问题：扩展无法绕过 Finder 的限制。

## 改动地图

| 文件 / 类型 | 动作 | 改什么 |
|---|---|---|
| `Shared/FileSystem/FinderSyncDirectories.swift` · `FinderSyncDirectories` | 新增 | 合并目录与清理旧数据的规则，不依赖 FinderSync，可单独测试 |
| `Shared/ViewModel/FolderItemStore.swift` · `FolderItemStore` | 修改 | 新增 `applyFinderSyncDirectories()` 与 `removeRecordedVolumesIfNeeded()`；删除追加单个卷的 `appendItem(_:)` |
| `Shared/Model/SyncFolderItem.swift` · `SyncFolderItem` | 修改 | 默认列表不再包含卷 |
| `MenuHelperExtension/FinderSync.swift` · `FinderSync` | 修改 | 卷变化时重算目录，不写列表 |
| `MenuHelper/MenuHelperApp.swift` · `MenuHelperApp` | 修改 | 启动时执行一次清理 |
| `MenuHelper/View/SettingView/FolderSettingTab.swift`、`Localizable.xcstrings` | 修改 | 设置页说明 |
| `Tests/MenuHelperFileOperationsTests/FinderSyncDirectoriesTests.swift` | 新增 | 两组规则的测试 |

## 架构图

```text
  before
    volume mounted -> FinderSync -> FolderItemStore.appendItem -> SYNC_ITEMS -> directoryURLs

  after
    SYNC_ITEMS (user folders only) ----------+
                                             +-> FinderSyncDirectories -> directoryURLs
    mountedVolumeURLs (.skipHiddenVolumes) --+
      ^ re-read on mount / unmount / rename

    MenuHelperApp.init -> removeRecordedVolumesIfNeeded   (once, keeps a backup)
```

## 实测结果

- `swift test` 与 MenuHelper scheme 的构建通过。
- 正式版首次启动后，上文那份 755 条的真实列表清理为 `/` 和 iCloud Drive 两条，原列表已备份；交给 Finder 的目录共 15 个。
- 挂载再卸载一个临时磁盘镜像：交给 Finder 的目录随之增减，保存的列表不变。
- 未做：在新挂载的卷里实际打开右键菜单。

## 决策日志

| 日期 | 决定 | 理由 |
|------|------|------|
| 2026-12-23 | Created as Draft | 排查 iCloud 目录没有右键菜单时，发现目录列表积累了大量已卸载的卷 |
| 2026-12-23 | Accepted；否决「仍写进列表，但跳过隐藏卷并在卸载时删除」 | 扩展没有运行时卸载的卷仍会残留，旧数据也要用户自己清 |
| 2026-12-23 | Implemented，直接落地在 `release/4.0`，编号 0003 | 与 0001、0002 的做法相同。约束都写在代码注释与本提案里，不另写实现说明；没有新术语 |
