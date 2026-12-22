import AppKit
import Foundation

final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let onOpen: () -> Void
    private let onRefresh: () -> Void
    private let onResetPosition: () -> Void
    private let onSelectTheme: (LauncherTheme) -> Void
    private let onToggleSpotlightOverride: () -> Void
    private let onToggleLaunchAtLogin: () -> Void
    private let onQuit: () -> Void
    private let currentTheme: () -> LauncherTheme
    private let hasCustomPosition: () -> Bool
    private let isSpotlightOverridden: () -> Bool
    private let isLaunchAtLoginEnabled: () -> Bool
    private let isHotKeyRegistered: () -> Bool
    private let appCount: () -> Int

    private let menu = NSMenu()
    private let themeMenu = NSMenu()
    private var themeItems: [LauncherTheme: NSMenuItem] = [:]
    private let statusInfoItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let resetPositionItem = NSMenuItem(title: "重置窗口位置", action: #selector(resetPosition), keyEquivalent: "")
    private let overrideItem = NSMenuItem(title: "接管系统 Spotlight (⌘Space)", action: #selector(toggleOverride), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "登录时自动启动", action: #selector(toggleLogin), keyEquivalent: "")

    init(
        onOpen: @escaping () -> Void,
        onRefresh: @escaping () -> Void,
        onResetPosition: @escaping () -> Void,
        onSelectTheme: @escaping (LauncherTheme) -> Void,
        onToggleSpotlightOverride: @escaping () -> Void,
        onToggleLaunchAtLogin: @escaping () -> Void,
        onQuit: @escaping () -> Void,
        currentTheme: @escaping () -> LauncherTheme,
        hasCustomPosition: @escaping () -> Bool,
        isSpotlightOverridden: @escaping () -> Bool,
        isLaunchAtLoginEnabled: @escaping () -> Bool,
        isHotKeyRegistered: @escaping () -> Bool,
        appCount: @escaping () -> Int
    ) {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.onOpen = onOpen
        self.onRefresh = onRefresh
        self.onResetPosition = onResetPosition
        self.onSelectTheme = onSelectTheme
        self.onToggleSpotlightOverride = onToggleSpotlightOverride
        self.onToggleLaunchAtLogin = onToggleLaunchAtLogin
        self.onQuit = onQuit
        self.currentTheme = currentTheme
        self.hasCustomPosition = hasCustomPosition
        self.isSpotlightOverridden = isSpotlightOverridden
        self.isLaunchAtLoginEnabled = isLaunchAtLoginEnabled
        self.isHotKeyRegistered = isHotKeyRegistered
        self.appCount = appCount
        super.init()

        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "square.grid.2x2.fill",
                accessibilityDescription: "Quickshift"
            )
            button.image?.isTemplate = true
            button.toolTip = "Quickshift — 极简应用搜索 (⌘Space)"
        }

        buildMenu()
    }

    private func buildMenu() {
        menu.delegate = self

        let openItem = NSMenuItem(title: "打开 Quickshift", action: #selector(openLauncher), keyEquivalent: " ")
        openItem.keyEquivalentModifierMask = [.command]
        openItem.target = self
        menu.addItem(openItem)

        let refreshItem = NSMenuItem(title: "刷新应用列表", action: #selector(refreshApps), keyEquivalent: "r")
        refreshItem.keyEquivalentModifierMask = [.command]
        refreshItem.target = self
        menu.addItem(refreshItem)

        resetPositionItem.target = self
        menu.addItem(resetPositionItem)

        let themeParentItem = NSMenuItem(title: "外观主题 (面板内 ⌘T 切换)", action: nil, keyEquivalent: "")
        for theme in LauncherTheme.allCases {
            let item = NSMenuItem(title: theme.displayName, action: #selector(selectTheme(_:)), keyEquivalent: "")
            item.representedObject = theme.rawValue
            item.target = self
            themeItems[theme] = item
            themeMenu.addItem(item)
        }
        themeParentItem.submenu = themeMenu
        menu.addItem(themeParentItem)

        menu.addItem(.separator())

        statusInfoItem.isEnabled = false
        menu.addItem(statusInfoItem)

        overrideItem.target = self
        menu.addItem(overrideItem)

        loginItem.target = self
        menu.addItem(loginItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出 Quickshift", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.keyEquivalentModifierMask = [.command]
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        let count = appCount()
        let hotKeyStatus = isHotKeyRegistered() ? "⌘Space 已接管" : "⌘Space 未注册（存在冲突）"
        statusInfoItem.title = "已索引 \(count) 个应用 · \(hotKeyStatus)"
        let activeTheme = currentTheme()
        for (theme, item) in themeItems {
            item.state = theme == activeTheme ? .on : .off
        }
        resetPositionItem.isEnabled = hasCustomPosition()
        overrideItem.state = isSpotlightOverridden() ? .on : .off
        loginItem.state = isLaunchAtLoginEnabled() ? .on : .off
    }

    @objc private func selectTheme(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let theme = LauncherTheme(rawValue: raw)
        else {
            return
        }
        onSelectTheme(theme)
    }

    @objc private func openLauncher() {
        onOpen()
    }

    @objc private func refreshApps() {
        onRefresh()
    }

    @objc private func resetPosition() {
        onResetPosition()
    }

    @objc private func toggleOverride() {
        onToggleSpotlightOverride()
    }

    @objc private func toggleLogin() {
        onToggleLaunchAtLogin()
    }

    @objc private func quitApp() {
        onQuit()
    }
}
