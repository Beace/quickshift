# Quickshift 设计系统与视觉规范

> 极简 macOS 应用启动器 · **张雪机车（ZXMOTO）× WSBK / WorldSSP** 视觉体系

## 1. 产品定位

只做一件事：**快速、稳定、零干扰地搜索并打开本机已安装的 `.app` 应用**，直接覆盖系统原生 Spotlight 的 `⌘Space` 快捷键。

- 不依赖系统 `mds` / Spotlight 索引，直接扫描应用目录（含 Finder 替身 `.app` 与双语 `InfoPlist.strings`）。
- 不做网页搜索、计算器、文件检索或花哨插件，保持单一焦点。
- **零闪动**：固定尺寸透明 `NSPanel`，输入过程中永不调用窗口 `setFrame`。
- **暗黑窗口可读性优先**：所有主题都针对暗黑聊天应用 / 终端 / VS Code 背景做了玻璃底色提亮与高光边缘强化。

## 2. 最终默认风格（Z2 × Z3 融合版）

结合 **Z2（820RR-RS 熔岩红厂队涂装）** 的整体车身气质与 **Z3（WSBK 官方计时塔）** 的 **`P1 / P2 / P3` 斜切名次块**：

- **顶部饰带**：`3.5pt` 红白冠军条（熔岩红 `68%` + 竞赛瓷白 `14%` + 碳黑余段）。
- **搜索栏**：左侧斜切 **`53`** 赛号牌（致敬 EASTROC ZXMOTO 车手 Valentin Debise）、右侧斜切 **`ZXMOTO`** 厂队标，熔岩红输入光标。
- **机身材质**：`NSGlassEffectView`（macOS 26 原生 Liquid Glass）+ 提亮碳钛着色 + `16×16` GPU 平铺碳纤维微纹理 + 右侧斜切红白整流罩拉花。
- **列表序号**：斜切平行四边形 **`P1`、`P2`、`P3`…** 名次块（选中项反转为瓷白底 + 黑字），搭配 `CenteredShear` 几何修饰器绕垂直中心斜切，确保视觉居中不偏移。
- **选中行**：熔岩红渐变底 + 左侧 `3pt` 红刃条 + 熔岩红 `↵` 按钮；运行中应用的圆点在选中态亮起红光。

## 3. 核心色板与设计 Token

| Token | 色值 | 来源与用途 |
| --- | --- | --- |
| 雪刃蓝 `bladeBlue` | `#2B90FF` | ZXMOTO VI 品牌原色，用于 `Z1`、`Z4` 主强调与光标 |
| 熔岩红 `lavaRed` | `#E61E2A` | WSBK 820RR-RS 荷兰站冠军红，用于 `Z2×Z3`、`Z2`、`Z3` 主强调 |
| 竞赛瓷白 `raceWhite` | `#F5F6F8` | 赛号底色、`P1` 选中块、拉花高光 |
| 碳墨黑 `carbonInk` | `#111318` | 瓷白赛号与 `P1` 块上的高对比文字 |
| 换挡琥珀 `shiftAmber` | `#F59E0B` | `Z1` 转速换挡灯中高转速段 |
| 紫快圈 `sectorPurple` | `#A855F7` | `Z3` WSBK 最快单圈 / `FL` 标志 |
| 绿分段 `sectorGreen` | `#22C55E` | `Z3` `LIVE` 呼吸点 / 运行中 Sector |
| 通用斜切 `shearSlope` | `-0.26` | 约 `-15°` 竞速斜切，所有徽标与名次块共享 |

## 4. 5 套可切换主题矩阵

在 Quickshift 打开状态下按 **`⌘T`** 即可实时循环切换（自动持久化至 `UserDefaults`），也可从菜单栏 **Quickshift → 外观主题** 直接点选。

| 主题编号 | 名称 | 圆角 | 顶部区域 | 分隔线 | 左侧标识 | 列表序号 | 特色元素 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `z2x3` | **WSBK 厂队融合 (Z2×Z3)**（默认） | `15pt` | `3.5pt` 红白饰带 | `1pt` 红→白→灰 | 斜切 `53` | **`P1 / P2…`** | 碳纤维 + 右侧红白拉花 + `ZXMOTO` 标 |
| `z1` | **Z1 · 雪刃蓝 TFT 仪表** | `18pt` | `14pt` 16段换挡灯 | `1pt` 蓝→灰→红 | Z/X 几何标 | 无 | 输入长度驱动换挡灯扫动 + `820RR` 标 |
| `z2` | **Z2 · 820RR-RS 熔岩红厂队** | `15pt` | `3.5pt` 红白饰带 | `1pt` 红→白→灰 | 斜切 `53` | 斜体 `1 / 2…` | 碳纤维 + 右侧红白拉花 + `ZXMOTO` 标 |
| `z3` | **Z3 · WSBK 官方计时塔** | `12pt` | `28pt` `WorldSSP` 顶栏 | `1.5pt` 进度条 | 放大镜 | **`P1 / P2…`** | `LIVE` 计数 + 紫/绿/红 Sector 条 + `FL` 标 |
| `z4` | **Z4 · 500RR 极简双刃** | `22pt` | 无 | `0.5pt` 细线 | 蓝/红双斜杠 | 无 | 最亮拉丝枪灰底 + 红点应用数（日常耐看） |

## 5. 应用图标

![Quickshift 应用图标](./images/app-icon.png)

## 6. 关键工程实现细节

- **防闪动架构**：[LauncherPanel.swift](../Sources/Quickshift/LauncherPanel.swift) 使用固定最大尺寸的透明 `NSPanel`（按 `LauncherTheme.maxTopAreaHeight = 28pt` 预留），输入与切换主题时仅在 `CATransaction.setDisableActions(true)` 内同步更新 `NSGlassEffectView.frame`、`cornerRadius`、`tintColor` 和 `shadowLayer.shadowPath`。
- **透明区点击穿透**：`CardPassthroughContainerView.hitTest` 仅放行 `cardView.frame` 内的事件，卡片外透明阴影区点击直达下层窗口并自动收起面板。
- **零重绘纹理**：碳纤维微纹理（`16×16`）与拉丝金属纹（`8×4`）均在 [LauncherTheme.swift](../Sources/Quickshift/LauncherTheme.swift) 中一次生成为静态 `NSImage` 并用 `.resizable(resizingMode: .tile)` GPU 平铺。
- **图标预光栅化与自动刷新**：[IconCache.swift](../Sources/Quickshift/IconCache.swift) 将应用图标提前解码为 `64×64` 单层位图，避免快打时反复缩放 `.icns`，并通过 [IconStamp.swift](../Sources/QuickshiftCore/IconStamp.swift) 轻量 `stat()` 指纹与 `@Observable` 修订号自动刷新变更图标。
- **拖动与位置记忆**：`WindowDragArea` 调用原生 `window?.performDrag(with: event)`，拖动后按屏幕相对比例保存顶边坐标，支持菜单栏一键重置。
- **中文输入法安全**：[SearchInputField.swift](../Sources/Quickshift/SearchInputField.swift) 检查 `textView.hasMarkedText()`，拼音选词阶段绝不误触发回车、上下键或 `Esc`。
