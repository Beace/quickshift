import Foundation
import Observation
import QuickshiftCore

@Observable
final class L10n {
    static let shared = L10n()

    @ObservationIgnored private static let defaultsKey = "selectedLanguage"

    var preference: AppLanguage {
        didSet {
            guard preference != oldValue else { return }
            UserDefaults.standard.set(preference.rawValue, forKey: Self.defaultsKey)
            resolved = AppLanguage.resolve(preference: preference)
            onChange?()
        }
    }

    private(set) var resolved: AppLanguage

    @ObservationIgnored var onChange: (() -> Void)?

    private init() {
        let saved = UserDefaults.standard.string(forKey: Self.defaultsKey)
        let initial = saved.flatMap(AppLanguage.init(rawValue:)) ?? .system
        self.preference = initial
        self.resolved = AppLanguage.resolve(preference: initial)
    }

    private func pick(_ en: String, _ zh: String, _ ja: String) -> String {
        switch resolved {
        case .en, .system: en
        case .zhHans: zh
        case .ja: ja
        }
    }

    // MARK: - Search Panel

    var searchPlaceholder: String {
        pick("Search Apps", "搜索应用", "アプリを検索")
    }

    var clearTooltip: String {
        pick("Clear", "清空", "クリア")
    }

    var noMatchesTitle: String {
        pick("No matching apps", "没有找到匹配的应用", "一致するアプリがありません")
    }

    var rescanButton: String {
        pick("Rescan", "重新扫描", "再スキャン")
    }

    var footerOpen: String {
        pick("Open", "打开", "開く")
    }

    var footerReveal: String {
        pick("Reveal", "定位", "表示")
    }

    var runningTooltip: String {
        pick("Running", "运行中", "実行中")
    }

    // MARK: - Status Banners

    func bannerTheme(_ name: String) -> String {
        pick("Theme: \(name)", "主题：\(name)", "テーマ：\(name)")
    }

    func bannerRefreshed(_ count: Int) -> String {
        pick(
            "Refreshed \(count) app\(count == 1 ? "" : "s")",
            "已刷新 \(count) 个应用",
            "\(count) 個のアプリを更新しました"
        )
    }

    var bannerPathCopied: String {
        pick("Path copied", "已复制路径", "パスをコピーしました")
    }

    func bannerLanguageChanged(_ name: String) -> String {
        pick("Language: \(name)", "语言：\(name)", "言語：\(name)")
    }

    // MARK: - Themes

    func themeDisplayName(_ theme: LauncherTheme) -> String {
        switch theme {
        case .z2x3:
            pick("WSBK Factory Fusion (Z2×Z3)", "WSBK 厂队融合 (Z2×Z3)", "WSBK ファクトリー融合 (Z2×Z3)")
        case .z1:
            pick("Z1 · Blade Blue TFT", "Z1 · 雪刃蓝 TFT 仪表", "Z1 · ブレードブルー TFT")
        case .z2:
            pick("Z2 · 820RR-RS Lava Red", "Z2 · 820RR-RS 熔岩红厂队", "Z2 · 820RR-RS ラヴァレッド")
        case .z3:
            pick("Z3 · WSBK Live Timing", "Z3 · WSBK 官方计时塔", "Z3 · WSBK ライブタイミング")
        case .z4:
            pick("Z4 · 500RR Twin Blade", "Z4 · 500RR 极简双刃", "Z4 · 500RR ツインブレード")
        }
    }

    // MARK: - Menu Bar

    var menuBarTooltip: String {
        pick(
            "Quickshift — Minimal app launcher (⌘Space)",
            "Quickshift — 极简应用搜索 (⌘Space)",
            "Quickshift — ミニマルアプリランチャー (⌘Space)"
        )
    }

    var menuOpen: String {
        pick("Open Quickshift", "打开 Quickshift", "Quickshift を開く")
    }

    var menuRefresh: String {
        pick("Refresh App List", "刷新应用列表", "アプリ一覧を更新")
    }

    var menuResetPosition: String {
        pick("Reset Window Position", "重置窗口位置", "ウィンドウ位置をリセット")
    }

    var menuTheme: String {
        pick("Theme (⌘T in panel)", "外观主题 (面板内 ⌘T 切换)", "テーマ (パネル内で ⌘T)")
    }

    var menuLanguage: String {
        pick("Language", "语言", "言語")
    }

    var menuLanguageSystem: String {
        pick("System Default", "跟随系统", "システム設定に従う")
    }

    func menuLanguageLabel(_ option: AppLanguage) -> String {
        option.nativeDisplayName ?? menuLanguageSystem
    }

    func menuStatusInfo(appCount: Int, hotKeyRegistered: Bool) -> String {
        let hotKeyText = hotKeyRegistered
            ? pick("⌘Space active", "⌘Space 已接管", "⌘Space 有効")
            : pick("⌘Space conflict", "⌘Space 未注册（存在冲突）", "⌘Space 未登録（競合）")
        return pick(
            "\(appCount) app\(appCount == 1 ? "" : "s") indexed · \(hotKeyText)",
            "已索引 \(appCount) 个应用 · \(hotKeyText)",
            "\(appCount) 個のアプリを登録 · \(hotKeyText)"
        )
    }

    var menuOverrideSpotlight: String {
        pick(
            "Override Spotlight (⌘Space)",
            "接管系统 Spotlight (⌘Space)",
            "Spotlight (⌘Space) を置き換える"
        )
    }

    var menuLaunchAtLogin: String {
        pick("Launch at Login", "登录时自动启动", "ログイン時に起動")
    }

    var menuAutoCheckUpdates: String {
        pick("Check for Updates Automatically", "自动检查更新", "アップデートを自動確認")
    }

    var menuCheckForUpdates: String {
        pick("Check for Updates…", "检查更新…", "アップデートを確認…")
    }

    func menuUpdateAvailable(_ version: String) -> String {
        pick("Update Available (\(version))…", "发现新版本 (\(version))…", "アップデートあり (\(version))…")
    }

    var menuCheckingUpdates: String {
        pick("Checking for Updates…", "正在检查更新…", "アップデートを確認中…")
    }

    func menuDownloadingUpdate(_ percent: Int) -> String {
        pick("Downloading Update… \(percent)%", "正在下载更新… \(percent)%", "アップデートをダウンロード中… \(percent)%")
    }

    var menuInstallingUpdate: String {
        pick("Installing Update…", "正在安装更新…", "アップデートをインストール中…")
    }

    var menuQuit: String {
        pick("Quit Quickshift", "退出 Quickshift", "Quickshift を終了")
    }

    // MARK: - Updater Alerts

    var updateUpToDateTitle: String {
        pick("You're Up to Date", "当前已是最新版本", "最新バージョンです")
    }

    func updateUpToDateBody(_ version: String) -> String {
        pick(
            "Quickshift \(version) is currently the newest version available.",
            "Quickshift \(version) 已是当前发布的最新版本。",
            "Quickshift \(version) は現在利用可能な最新バージョンです。"
        )
    }

    func updateAvailableTitle(_ version: String) -> String {
        pick(
            "Quickshift \(version) Is Available",
            "发现 Quickshift 新版本 \(version)",
            "Quickshift \(version) が利用可能です"
        )
    }

    func updateAvailableBody(current: String, latest: String, notes: String?) -> String {
        let header = pick(
            "Current version: \(current)\nLatest version: \(latest)",
            "当前版本：\(current)\n最新版本：\(latest)",
            "現在のバージョン：\(current)\n最新バージョン：\(latest)"
        )
        guard let notes = notes?.trimmingCharacters(in: .whitespacesAndNewlines), !notes.isEmpty else {
            return header
        }
        let preview = notes.count > 400 ? String(notes.prefix(400)) + "…" : notes
        return "\(header)\n\n\(preview)"
    }

    var updateInstallButton: String {
        pick("Install & Relaunch", "下载并重启更新", "インストールして再起動")
    }

    var updateOpenReleaseButton: String {
        pick("View on GitHub", "前往 GitHub 下载", "GitHub で開く")
    }

    var updateLaterButton: String {
        pick("Later", "稍后提醒", "あとで")
    }

    var updateOKButton: String {
        pick("OK", "好", "OK")
    }

    var updateErrorTitle: String {
        pick("Update Failed", "更新失败", "アップデートに失敗しました")
    }

    var updateNoReleaseMessage: String {
        pick(
            "No published GitHub Release was found yet.",
            "尚未找到已发布的 GitHub Release。",
            "公開済みの GitHub Release が見つかりませんでした。"
        )
    }

    var updateNoAssetMessage: String {
        pick(
            "The latest release does not contain a compatible macOS .zip archive.",
            "最新版本未包含兼容当前架构的 macOS .zip 安装包。",
            "最新リリースに互換性のある macOS .zip が見つかりませんでした。"
        )
    }

    var updateNotWritableMessage: String {
        pick(
            "Quickshift is not running from a writable .app bundle. Please download and replace it from GitHub Releases.",
            "当前 Quickshift 不是从可写的 .app 包启动的，请前往 GitHub Releases 手动下载替换。",
            "Quickshift は書き込み可能な .app バンドルから実行されていないため、GitHub Releases から手動で更新してください。"
        )
    }

    var updateChecksumMismatchMessage: String {
        pick(
            "SHA-256 verification failed for the downloaded archive. Update aborted.",
            "下载包的 SHA-256 校验未通过，已取消更新。",
            "ダウンロードしたアーカイブの SHA-256 検証に失敗したため中止しました。"
        )
    }

    var updateInvalidBundleMessage: String {
        pick(
            "The downloaded archive did not contain a valid Quickshift.app bundle.",
            "下载的安装包中未找到有效的 Quickshift.app。",
            "ダウンロードしたアーカイブに有効な Quickshift.app が含まれていません。"
        )
    }

    var updateSignatureFailedMessage: String {
        pick(
            "Code signature verification failed for the downloaded Quickshift.app.",
            "新版本 Quickshift.app 签名校验失败，已取消更新。",
            "新しい Quickshift.app のコード署名検証に失敗しました。"
        )
    }
}
