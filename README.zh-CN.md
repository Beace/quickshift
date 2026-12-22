<p align="center">
  <img src="docs/images/app-icon.png" width="96" height="96" alt="Quickshift 图标" />
</p>

<h1 align="center">Quickshift</h1>

<p align="center">
  极简、不依赖 Spotlight 索引的 macOS 应用启动器，接管 <code>⌘Space</code>，内置赛车涂装风格 Liquid Glass 主题。
</p>

<p align="center">
  <a href="README.md">English</a> · <strong>简体中文</strong>
</p>

<p align="center">
  <a href="https://github.com/Beace/quickshift/actions/workflows/ci.yml"><img src="https://github.com/Beace/quickshift/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <a href="https://github.com/Beace/quickshift/releases"><img src="https://img.shields.io/github/v/release/Beace/quickshift?include_prereleases&label=release" alt="Release" /></a>
  <img src="https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2" />
</p>

---

Quickshift 只做好一件事：**毫秒级搜索并打开本机已安装的 `.app` 应用**。没有网页搜索、计算器或插件系统，也**不依赖系统 Spotlight（`mds`）索引**。

视觉上致敬 **张雪机车（ZXMOTO）× WSBK / WorldSSP** 赛道涂装，基于零闪动透明 `NSPanel` 与 macOS 26 原生 Liquid Glass（`NSGlassEffectView`）打造，内置 5 套可实时切换的主题。

设计规范与工程细节见 [docs/DESIGN.md](docs/DESIGN.md)。

## 特性

- **直接磁盘扫描，不依赖 Spotlight 索引**：覆盖 `/Applications`、`~/Applications`（含 Chrome Apps）、`/System/Applications`、Cryptex、`CoreServices/Applications` 与 `Finder.app`，支持符号链接去重及 **Finder 替身 `.app`**。
- **中英日多语言匹配**：支持中文全拼与首字母（如 `wx` / `weixin` / `wechat` → `微信`）、日文本地化名称（`ja.lproj`）、英文缩写（如 `vsc` → `Visual Studio Code`）以及 Frecency 频次排序。
- **多语言界面（English / 简体中文 / 日本語）**：默认跟随 macOS 系统语言，也可在菜单栏 **语言** 子菜单实时切换，无需重启。
- **5 套 ZXMOTO × WSBK 主题一键切换**：在面板内按 `⌘T` 循环或通过菜单栏选择：`Z2×Z3`（默认）、`Z1`、`Z2`、`Z3`、`Z4`。
- **图标变更自动刷新**：基于轻量 POSIX `stat()` 指纹（`inode`、`size`、`mtime`、`ctime`）与 `@Observable` 修订号，自动检测应用替换、包内图标更新或 Finder 自定义图标。
- **零闪动 + 原生 Liquid Glass + 位置记忆**：固定尺寸透明 `NSPanel` + `NSGlassEffectView`，阴影区点击穿透，支持原生拖拽与相对位置记忆。
- **零权限接管 `⌘Space`**：通过 Carbon `RegisterEventHotKey` 注册全局热键，备份原始 `AppleSymbolicHotKeys["64"]` 设置，关闭接管或卸载时无损恢复系统 Spotlight。
- **内置自动更新**：定时检查 GitHub Releases，安装前校验 SHA-256 与代码签名，原子替换 `Quickshift.app`（失败自动回滚）并自动重启。

## 环境要求

- macOS 14.0+（macOS 26+ 自动启用原生 `NSGlassEffectView` Liquid Glass；低版本自动回退至 `NSVisualEffectView`）
- Xcode 26 / Swift 6.2+（仅从源码编译时需要）

## 安装

### 方式一：从 GitHub Releases 下载

1. 前往 [GitHub Releases](https://github.com/Beace/quickshift/releases) 下载最新的 `Quickshift-*-universal.zip`。
2. 解压并将 `Quickshift.app` 拖入 `/Applications`。
3. 由于 Release 采用 ad-hoc 签名，首次打开若被 macOS 拦截，可执行以下命令移除隔离属性：
   ```bash
   xattr -dr com.apple.quarantine /Applications/Quickshift.app
   ```
4. 启动 Quickshift。首次运行会自动接管 `⌘Space`（可随时在菜单栏开关）。

### 方式二：从源码编译安装

```bash
git clone https://github.com/Beace/quickshift.git
cd quickshift

# 运行单元测试（Swift Testing）
swift test

# 编译打包、安装到 /Applications/Quickshift.app、配置开机自启并接管 ⌘Space
./scripts/install.sh
```

### 卸载

停止 Quickshift，移除 LaunchAgent 与 `/Applications/Quickshift.app`，并无损恢复系统原生 Spotlight `⌘Space`：

```bash
./scripts/uninstall.sh
```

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
| `⌘R` | 强制重新扫描应用列表并重建图标缓存 |
| `Esc` | 关闭并恢复原应用焦点 |

> 输入法安全：中文/日文输入法选词阶段（`hasMarkedText()`）绝不误触发回车、上下键或 `Esc`。

## 主题一览

| 编号 | 名称 | 特色 |
| --- | --- | --- |
| `z2x3` | WSBK 厂队融合（默认） | 熔岩红顶饰条、`53` 赛号牌、`P1/P2` 斜切名次块、碳纤维微纹理与整流罩拉花 |
| `z1` | Z1 · 雪刃蓝 TFT 仪表 | 随输入长度扫动的 16 段换挡转速灯、Z/X 徽标、雪刃蓝强调色 |
| `z2` | Z2 · 820RR-RS 熔岩红厂队 | 厂队拉花、`53` 赛号牌、斜体数字赛道序号列 |
| `z3` | Z3 · WSBK 官方计时塔 | `WorldSSP` 顶栏、进度分隔线、紫/绿/红三段 Sector 条 |
| `z4` | Z4 · 500RR 极简双刃 | 最亮拉丝枪灰底色、红蓝极简双斜杠 |

## 自动更新与发布 CI

- 启动 10 秒后自动检查 `https://api.github.com/repos/Beace/quickshift/releases/latest`，之后每 6 小时静默检查一次（可在菜单栏开关**自动检查更新**）。
- 也可随时点击菜单栏**检查更新…**手动触发。
- 下载后校验 SHA-256（来自 GitHub API digest 或同名 `.sha256` 文件）、`CFBundleIdentifier` 与 `codesign --verify --deep --strict`，确认无误后原子替换并重启。

### 发布新版本（CI）

推送符合语义化版本号的 `v*` tag 即可自动触发 [`.github/workflows/release.yml`](.github/workflows/release.yml)：

```bash
git tag v1.0.0
git push origin v1.0.0
```

工作流会在 `macos-26` 上运行 `swift test`，构建 Universal（`arm64` + `x86_64`）`Quickshift.app`，校验 `lipo` 与 `codesign`，打包 `Quickshift-<version>-universal.zip` 与 `.sha256` 校验文件，并自动生成 Release Notes 发布到 GitHub Releases。

## 目录结构

```text
.
├── Package.swift
├── Sources/
│   ├── QuickshiftCore/          # 应用扫描、拼音/缩写匹配、图标指纹、多语言解析、Release 信息、Frecency 存储
│   └── Quickshift/              # macOS 原生 App（NSPanel、Liquid Glass、主题、L10n、全局热键、IconCache、UpdateManager）
├── Tests/
│   └── QuickshiftCoreTests/     # Swift Testing 单元测试
├── docs/
│   ├── DESIGN.md                # 设计规范与工程实现细节
│   └── images/app-icon.png
├── scripts/
│   ├── build_app.sh             # 编译与签名 Quickshift.app（支持 BUILD_UNIVERSAL=1）
│   ├── generate_icon.swift      # 程序化生成 AppIcon.icns
│   ├── install.sh               # 安装 /Applications/Quickshift.app 与 LaunchAgent
│   └── uninstall.sh             # 彻底卸载并恢复 Spotlight ⌘Space
└── .github/workflows/
    ├── ci.yml                   # main / PR 自动测试与 Release 编译检查
    └── release.yml              # v* tag 自动打包 Universal Release
```
