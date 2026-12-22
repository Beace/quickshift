<p align="center">
  <img src="docs/images/app-icon.png" width="96" height="96" alt="Quickshift icon" />
</p>

<h1 align="center">Quickshift</h1>

<p align="center">
  A minimal, zero-index macOS app launcher that takes over <code>⌘Space</code> with motorsport-inspired Liquid Glass themes.
</p>

<p align="center">
  <strong>English</strong> · <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <a href="https://github.com/Beace/quickshift/actions/workflows/ci.yml"><img src="https://github.com/Beace/quickshift/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <a href="https://github.com/Beace/quickshift/releases"><img src="https://img.shields.io/github/v/release/Beace/quickshift?include_prereleases&label=release" alt="Release" /></a>
  <img src="https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2" />
</p>

---

Quickshift does one thing well: **find and launch installed `.app` bundles instantly**. No web search, no calculators, no plugins, and **no dependency on Spotlight (`mds`) indexing**.

Inspired by **ZXMOTO × WSBK / WorldSSP** racing liveries, it pairs a flicker-free native `NSPanel` and macOS 26 Liquid Glass (`NSGlassEffectView`) with 5 switchable themes.

For visual tokens and engineering details, see [docs/DESIGN.md](docs/DESIGN.md).

## Features

- **Direct disk scanning (zero Spotlight dependency)** — Scans `/Applications`, `~/Applications` (including Chrome Apps), `/System/Applications`, Cryptex apps, `CoreServices/Applications`, and `Finder.app`. Handles symlink deduplication and Finder alias `.app` files.
- **Smart multilingual matching** — Supports English, Chinese (full Pinyin & initials, e.g. `wx` / `weixin` / `wechat` → `微信`), Japanese localized names (`ja.lproj`), acronyms (e.g. `vsc` → `Visual Studio Code`), and frecency ranking.
- **Multi-language UI (English / 简体中文 / 日本語)** — Automatically follows macOS system language, or switch live from the menu bar (**Language**) without restarting.
- **5 switchable motorsport themes** — Cycle live inside the panel with `⌘T` or from the menu bar: `Z2×Z3` (default), `Z1`, `Z2`, `Z3`, `Z4`.
- **Automatic icon refresh** — Tracks lightweight POSIX `stat()` fingerprints (`inode`, `size`, `mtime`, `ctime`) and an `@Observable` cache revision so updated app bundles and custom Finder icons refresh automatically.
- **Flicker-free Liquid Glass & draggable position memory** — Fixed-size transparent `NSPanel` with `NSGlassEffectView`, click-through shadow margin, native window dragging, and remembered relative screen position.
- **Zero-permission `⌘Space` takeover** — Uses Carbon `RegisterEventHotKey`, backs up your original `AppleSymbolicHotKeys["64"]` entry, and cleanly restores native Spotlight on disable or uninstall.
- **Built-in auto-updater** — Periodically checks GitHub Releases, verifies SHA-256 checksums and code signatures, atomically swaps `Quickshift.app` with rollback protection, and relaunches.

## Requirements

- macOS 14.0+ (native `NSGlassEffectView` Liquid Glass is used automatically on macOS 26+; earlier macOS versions fall back to `NSVisualEffectView`)
- Xcode 26 / Swift 6.2+ (only required when building from source)

## Installation

### Option 1: Download from GitHub Releases

1. Download the latest `Quickshift-*-universal.zip` from [GitHub Releases](https://github.com/Beace/quickshift/releases).
2. Unzip and move `Quickshift.app` to `/Applications`.
3. Since releases are ad-hoc signed, if macOS blocks the first launch, clear the quarantine attribute:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Quickshift.app
   ```
4. Launch Quickshift. On first launch it takes over `⌘Space` (you can toggle this anytime from the menu bar).

### Option 2: Build and install from source

```bash
git clone https://github.com/Beace/quickshift.git
cd quickshift

# Run unit tests (Swift Testing)
swift test

# Build release bundle, install to /Applications/Quickshift.app, enable LaunchAgent, and launch
./scripts/install.sh
```

### Uninstall

Stop Quickshift, remove the LaunchAgent and `/Applications/Quickshift.app`, and restore native Spotlight `⌘Space`:

```bash
./scripts/uninstall.sh
```

## Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘Space` | Toggle Quickshift globally |
| `↑` / `↓` or `Ctrl+P` / `Ctrl+N` | Move selection |
| `↵` | Launch or activate selected app |
| `⌘1` – `⌘9` | Quick-launch result 1–9 |
| `⌘↵` | Reveal selected `.app` in Finder |
| `⌘⇧C` | Copy selected app path |
| `⌘T` | Cycle through ZXMOTO / WSBK themes |
| `⌘R` | Force rescan apps and rebuild icon cache |
| `Esc` | Dismiss and restore focus to previous app |

> IME-safe: candidate selection in Chinese/Japanese input methods (`hasMarkedText()`) never accidentally submits, navigates, or dismisses.

## Themes

| ID | Name | Highlights |
| --- | --- | --- |
| `z2x3` | WSBK Factory Fusion (default) | Lava-red top stripe, `53` plate, `P1/P2` skewed badges, carbon weave & fairing stripes |
| `z1` | Z1 · Blade Blue TFT | 16-segment query-reactive RPM shift-light bar, Z/X emblem, Blade Blue accents |
| `z2` | Z2 · 820RR-RS Lava Red | Factory fairing stripes, `53` plate, italic numeric track column |
| `z3` | Z3 · WSBK Live Timing | `WorldSSP` live timing header, progress divider, purple/green/red sector bars |
| `z4` | Z4 · 500RR Twin Blade | Brightest brushed titanium surface, minimal red/blue twin slashes |

## Auto-Update & Releases

- Quickshift checks `https://api.github.com/repos/Beace/quickshift/releases/latest` 10 seconds after launch and every 6 hours thereafter (toggle **Check for Updates Automatically** in the menu bar).
- You can also click **Check for Updates…** in the menu bar at any time.
- Downloads are verified against the release SHA-256 checksum (via GitHub's asset digest or companion `.sha256` file), `CFBundleIdentifier`, and `codesign --verify --deep --strict` before replacing the bundle and relaunching.

### Cutting a Release (CI)

Push a semantic version tag matching `v*` to trigger [`.github/workflows/release.yml`](.github/workflows/release.yml):

```bash
git tag v1.0.0
git push origin v1.0.0
```

The workflow runs `swift test` on `macos-26`, builds a Universal (`arm64` + `x86_64`) `Quickshift.app`, verifies `lipo` and `codesign`, packages `Quickshift-<version>-universal.zip` with a `.sha256` checksum, and publishes the GitHub Release with generated notes.

## Project Structure

```text
.
├── Package.swift
├── Sources/
│   ├── QuickshiftCore/          # Scanning, Pinyin/acronym matching, IconStamp, AppLanguage, ReleaseInfo, UsageStore
│   └── Quickshift/              # Native macOS app (NSPanel, Liquid Glass, themes, L10n, HotKey, IconCache, UpdateManager)
├── Tests/
│   └── QuickshiftCoreTests/     # Swift Testing unit tests
├── docs/
│   ├── DESIGN.md                # Visual system & engineering notes
│   └── images/app-icon.png
├── scripts/
│   ├── build_app.sh             # Builds & signs Quickshift.app (supports BUILD_UNIVERSAL=1)
│   ├── generate_icon.swift      # Renders AppIcon.icns procedurally
│   ├── install.sh               # Installs /Applications/Quickshift.app & LaunchAgent
│   └── uninstall.sh             # Clean uninstall + restores Spotlight ⌘Space
└── .github/workflows/
    ├── ci.yml                   # Test & release build on main / PRs
    └── release.yml              # Universal release packaging on v* tags
```
