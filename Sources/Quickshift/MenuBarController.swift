import AppKit
import Foundation
import QuickshiftCore

final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let onOpen: () -> Void
    private let onRefresh: () -> Void
    private let onResetPosition: () -> Void
    private let onSelectTheme: (LauncherTheme) -> Void
    private let onSelectLanguage: (AppLanguage) -> Void
    private let onToggleSpotlightOverride: () -> Void
    private let onToggleLaunchAtLogin: () -> Void
    private let onCheckForUpdates: () -> Void
    private let onToggleAutoCheckUpdates: () -> Void
    private let onQuit: () -> Void
    private let currentTheme: () -> LauncherTheme
    private let currentLanguage: () -> AppLanguage
    private let hasCustomPosition: () -> Bool
    private let isSpotlightOverridden: () -> Bool
    private let isLaunchAtLoginEnabled: () -> Bool
    private let isAutoCheckUpdatesEnabled: () -> Bool
    private let isHotKeyRegistered: () -> Bool
    private let appCount: () -> Int
    private let updateState: () -> UpdateManager.State

    private let menu = NSMenu()
    private let themeMenu = NSMenu()
    private let languageMenu = NSMenu()
    private var themeItems: [LauncherTheme: NSMenuItem] = [:]
    private var languageItems: [AppLanguage: NSMenuItem] = [:]

    private let openItem = NSMenuItem(title: "", action: #selector(openLauncher), keyEquivalent: " ")
    private let refreshItem = NSMenuItem(title: "", action: #selector(refreshApps), keyEquivalent: "r")
    private let resetPositionItem = NSMenuItem(title: "", action: #selector(resetPosition), keyEquivalent: "")
    private let themeParentItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let languageParentItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let statusInfoItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let overrideItem = NSMenuItem(title: "", action: #selector(toggleOverride), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "", action: #selector(toggleLogin), keyEquivalent: "")
    private let autoCheckUpdatesItem = NSMenuItem(title: "", action: #selector(toggleAutoCheckUpdates), keyEquivalent: "")
    private let checkUpdatesItem = NSMenuItem(title: "", action: #selector(checkForUpdates), keyEquivalent: "")
    private let quitItem = NSMenuItem(title: "", action: #selector(quitApp), keyEquivalent: "q")

    init(
        onOpen: @escaping () -> Void,
        onRefresh: @escaping () -> Void,
        onResetPosition: @escaping () -> Void,
        onSelectTheme: @escaping (LauncherTheme) -> Void,
        onSelectLanguage: @escaping (AppLanguage) -> Void,
        onToggleSpotlightOverride: @escaping () -> Void,
        onToggleLaunchAtLogin: @escaping () -> Void,
        onCheckForUpdates: @escaping () -> Void,
        onToggleAutoCheckUpdates: @escaping () -> Void,
        onQuit: @escaping () -> Void,
        currentTheme: @escaping () -> LauncherTheme,
        currentLanguage: @escaping () -> AppLanguage,
        hasCustomPosition: @escaping () -> Bool,
        isSpotlightOverridden: @escaping () -> Bool,
        isLaunchAtLoginEnabled: @escaping () -> Bool,
        isAutoCheckUpdatesEnabled: @escaping () -> Bool,
        isHotKeyRegistered: @escaping () -> Bool,
        appCount: @escaping () -> Int,
        updateState: @escaping () -> UpdateManager.State
    ) {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.onOpen = onOpen
        self.onRefresh = onRefresh
        self.onResetPosition = onResetPosition
        self.onSelectTheme = onSelectTheme
        self.onSelectLanguage = onSelectLanguage
        self.onToggleSpotlightOverride = onToggleSpotlightOverride
        self.onToggleLaunchAtLogin = onToggleLaunchAtLogin
        self.onCheckForUpdates = onCheckForUpdates
        self.onToggleAutoCheckUpdates = onToggleAutoCheckUpdates
        self.onQuit = onQuit
        self.currentTheme = currentTheme
        self.currentLanguage = currentLanguage
        self.hasCustomPosition = hasCustomPosition
        self.isSpotlightOverridden = isSpotlightOverridden
        self.isLaunchAtLoginEnabled = isLaunchAtLoginEnabled
        self.isAutoCheckUpdatesEnabled = isAutoCheckUpdatesEnabled
        self.isHotKeyRegistered = isHotKeyRegistered
        self.appCount = appCount
        self.updateState = updateState
        super.init()

        if let button = statusItem.button {
            let symbolConfig = NSImage.SymbolConfiguration(pointSize: 17.5, weight: .regular)
            let image = NSImage(
                systemSymbolName: "square.grid.2x2.fill",
                accessibilityDescription: "Quickshift"
            )?.withSymbolConfiguration(symbolConfig)
            image?.isTemplate = true
            button.image = image
            button.imagePosition = .imageOnly
        }

        buildMenu()
        refreshLocalizedStrings()
    }

    private func buildMenu() {
        menu.delegate = self

        openItem.keyEquivalentModifierMask = [.command]
        openItem.target = self
        menu.addItem(openItem)

        refreshItem.keyEquivalentModifierMask = [.command]
        refreshItem.target = self
        menu.addItem(refreshItem)

        resetPositionItem.target = self
        menu.addItem(resetPositionItem)

        for theme in LauncherTheme.allCases {
            let item = NSMenuItem(title: "", action: #selector(selectTheme(_:)), keyEquivalent: "")
            item.representedObject = theme.rawValue
            item.target = self
            themeItems[theme] = item
            themeMenu.addItem(item)
        }
        themeParentItem.submenu = themeMenu
        menu.addItem(themeParentItem)

        for option in AppLanguage.allCases {
            let item = NSMenuItem(title: "", action: #selector(selectLanguage(_:)), keyEquivalent: "")
            item.representedObject = option.rawValue
            item.target = self
            languageItems[option] = item
            languageMenu.addItem(item)
        }
        languageParentItem.submenu = languageMenu
        menu.addItem(languageParentItem)

        menu.addItem(.separator())

        statusInfoItem.isEnabled = false
        menu.addItem(statusInfoItem)

        overrideItem.target = self
        menu.addItem(overrideItem)

        loginItem.target = self
        menu.addItem(loginItem)

        menu.addItem(.separator())

        checkUpdatesItem.target = self
        menu.addItem(checkUpdatesItem)

        autoCheckUpdatesItem.target = self
        menu.addItem(autoCheckUpdatesItem)

        menu.addItem(.separator())

        quitItem.keyEquivalentModifierMask = [.command]
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    func refreshLocalizedStrings() {
        let l10n = L10n.shared
        statusItem.button?.toolTip = l10n.menuBarTooltip

        openItem.title = l10n.menuOpen
        refreshItem.title = l10n.menuRefresh
        resetPositionItem.title = l10n.menuResetPosition
        themeParentItem.title = l10n.menuTheme
        languageParentItem.title = l10n.menuLanguage
        overrideItem.title = l10n.menuOverrideSpotlight
        loginItem.title = l10n.menuLaunchAtLogin
        autoCheckUpdatesItem.title = l10n.menuAutoCheckUpdates
        quitItem.title = l10n.menuQuit

        let activeTheme = currentTheme()
        for (theme, item) in themeItems {
            item.title = l10n.themeDisplayName(theme)
            item.state = theme == activeTheme ? .on : .off
        }

        let activeLanguage = currentLanguage()
        for (option, item) in languageItems {
            item.title = l10n.menuLanguageLabel(option)
            item.state = option == activeLanguage ? .on : .off
        }

        statusInfoItem.title = l10n.menuStatusInfo(
            appCount: appCount(),
            hotKeyRegistered: isHotKeyRegistered()
        )
        resetPositionItem.isEnabled = hasCustomPosition()
        overrideItem.state = isSpotlightOverridden() ? .on : .off
        loginItem.state = isLaunchAtLoginEnabled() ? .on : .off
        autoCheckUpdatesItem.state = isAutoCheckUpdatesEnabled() ? .on : .off

        switch updateState() {
        case .idle:
            checkUpdatesItem.title = l10n.menuCheckForUpdates
            checkUpdatesItem.isEnabled = true
        case .checking:
            checkUpdatesItem.title = l10n.menuCheckingUpdates
            checkUpdatesItem.isEnabled = false
        case let .available(release):
            checkUpdatesItem.title = l10n.menuUpdateAvailable(release.tagName)
            checkUpdatesItem.isEnabled = true
        case let .downloading(_, progress):
            checkUpdatesItem.title = l10n.menuDownloadingUpdate(Int((progress * 100).rounded()))
            checkUpdatesItem.isEnabled = false
        case .installing:
            checkUpdatesItem.title = l10n.menuInstallingUpdate
            checkUpdatesItem.isEnabled = false
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshLocalizedStrings()
    }

    @objc private func selectTheme(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let theme = LauncherTheme(rawValue: raw)
        else {
            return
        }
        onSelectTheme(theme)
    }

    @objc private func selectLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let option = AppLanguage(rawValue: raw)
        else {
            return
        }
        onSelectLanguage(option)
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

    @objc private func checkForUpdates() {
        onCheckForUpdates()
    }

    @objc private func toggleAutoCheckUpdates() {
        onToggleAutoCheckUpdates()
    }

    @objc private func quitApp() {
        onQuit()
    }
}
