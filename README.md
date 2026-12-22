<p align="center">
  <img src="docs/images/app-icon.png" width="96" height="96" alt="Quickshift icon" />
</p>

<h1 align="center">Quickshift</h1>

<p align="center">
  A minimal, zero-index macOS app launcher replacing <code>⌘Space</code> with WSBK-inspired Liquid Glass themes.
</p>

<p align="center">
  <strong>English</strong> · <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <a href="https://github.com/Beace/quickshift/releases/latest"><img src="https://img.shields.io/github/v/release/Beace/quickshift?label=download" alt="Download" /></a>
  <a href="https://github.com/Beace/quickshift/actions/workflows/ci.yml"><img src="https://github.com/Beace/quickshift/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <img src="https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple" alt="macOS 14+" />
</p>

<p align="center">
  <img src="docs/images/screenshot-z2x3.png" width="760" alt="Quickshift Z2×Z3 theme" />
</p>

## Install

Download the latest release from [GitHub Releases](https://github.com/Beace/quickshift/releases/latest), unzip, and drag `Quickshift.app` to `/Applications`.

## Screenshots

| Z1 · Blade Blue TFT | Z3 · WSBK Live Timing |
| :---: | :---: |
| <img src="docs/images/screenshot-z1.png" alt="Z1 Blade Blue TFT" /> | <img src="docs/images/screenshot-z3.png" alt="Z3 WSBK Live Timing" /> |

<p align="center">
  <img src="docs/images/screenshot-z4.png" width="600" alt="Z4 500RR Twin Blade" />
</p>

## Features

- **Zero Spotlight dependency** — scans app bundles directly on disk (including Finder aliases and symlinks)
- **Multilingual search** — English, Chinese Pinyin & initials, Japanese localized names, acronyms, and frecency ranking
- **Localized UI** — English, 简体中文, and 日本語 (auto-detected or switchable in menu bar)
- **5 WSBK themes** — switch live with `⌘T`
- **Auto icon refresh & auto-update** — stays up to date automatically
- **Native Liquid Glass** — flicker-free `NSPanel` on macOS 26+, draggable with position memory

## Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘Space` | Toggle Quickshift |
| `↑` / `↓` · `Ctrl+P` / `Ctrl+N` | Move selection |
| `↵` | Launch selected app |
| `⌘1` – `⌘9` | Quick-launch result 1–9 |
| `⌘↵` | Reveal in Finder |
| `⌘⇧C` | Copy app path |
| `⌘T` | Cycle themes |
| `⌘R` | Rescan apps |
| `Esc` | Dismiss |
