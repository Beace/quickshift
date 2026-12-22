# Quickshift

极简 macOS 应用启动器，**只搜索本机安装的 `.app` 应用**，直接接管系统原生 Spotlight 的 `⌘Space` 快捷键。采用 **张雪机车（ZXMOTO）× WSBK / WorldSSP** 视觉风格，内置 5 套可实时切换的赛道主题。

设计规范与视觉预览见 [docs/DESIGN.md](docs/DESIGN.md)。

## 特性

- **直接磁盘扫描，不依赖 Spotlight 索引**：覆盖 `/Applications`、`~/Applications`（含 Chrome Apps）、`/System/Applications`、Cryptex、CoreServices/Applications 与 `Finder.app`，支持符号链接去重及 **Finder 替身 `.app`**。
- **中英双语 + 拼音首字母 + 缩写匹配**：支持 `wx` / `weixin` / `wechat` 命中 `微信`，`vsc` 命中 `Visual Studio Code`，结合 Frecency 频次排序。
- **5 套 ZXMOTO × WSBK 主题一键切换**（`⌘T` 循环或菜单栏选择）：`Z2×Z3`（默认）、`Z1`、`Z2`、`Z3`、`Z4`。
- **零闪动 + 原生 Liquid Glass + 可拖动位置记忆**：固定透明 `NSPanel` + `NSGlassEffectView` + `WindowDragArea` 原生拖拽。
- **零权限全局快捷键**：Carbon `RegisterEventHotKey` 接管 `⌘Space`，备份原始 `AppleSymbolicHotKeys["64"]` 设置，随时可一键恢复。
- **图标变更自动刷新**：基于轻量 `stat()` 指纹与 `@Observable` 缓存修订号检测应用替换、包内图标更新或 Finder 自定义图标。

## 快捷键

| 快捷键 | 功能 |
| --- | --- |
| `⌘Space` | 全局呼出 / 关闭 |
| `↑` / `↓` 或 `Ctrl+P` / `Ctrl+N` | 上下选择 |
| `↵` | 打开或切换到选中应用 |
| `⌘1` ~ `⌘9` | 快速打开前 9 个结果 |
| `⌘↵` | 在 Finder 中定位 `.app` |
| `⌘⇧C` | 复制应用路径 |
| `⌘T` | 实时循环切换 ZXMOTO / WSBK 主题 |
| `⌘R` | 强制重新扫描应用列表 |
| `Esc` | 关闭并恢复原应用焦点 |

## 开发、安装与卸载

```bash
# 运行单元测试（Swift Testing）
swift test

# 编译打包、安装到 /Applications/Quickshift.app、设置开机自启并接管 ⌘Space
./scripts/install.sh

# 彻底卸载并无损恢复系统原生 Spotlight ⌘Space
./scripts/uninstall.sh
```

## 目录结构

- `Sources/QuickshiftCore/`：纯核心库（扫描、标准化/拼音、匹配排序、图标指纹、Frecency 存储）
- `Sources/Quickshift/`：macOS 原生 App（`LauncherTheme`、`LauncherPanel`、`LauncherView`、`SearchInputField`、`HotKeyManager`、`SpotlightOverrideManager`、`IconCache`、`MenuBarController`）
- `Tests/QuickshiftCoreTests/`：Swift Testing 单元测试
- `docs/`：[DESIGN.md](docs/DESIGN.md) 与应用图标
- `scripts/`：图标生成、打包、安装与卸载脚本
