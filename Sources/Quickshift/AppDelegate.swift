import AppKit
import QuickshiftCore
import Foundation
import os

final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let logger = Logger(subsystem: "com.local.quickshift", category: "app")

    private let viewModel = LauncherViewModel()
    private lazy var hotKeyManager = HotKeyManager { [weak self] in
        self?.toggleLauncher()
    }
    private let spotlightOverride = SpotlightOverrideManager()
    private let launchAtLogin = LaunchAtLoginManager()

    private var windowController: LauncherWindowController?
    private var menuBarController: MenuBarController?
    private var directoryWatcher: DirectoryWatcher?
    private var isHotKeyActive = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        // Ensure single instance so double-launching doesn't collide on Cmd+Space.
        if terminateIfDuplicateRunning() {
            return
        }

        let controller = LauncherWindowController(viewModel: viewModel)
        self.windowController = controller

        // Override native Spotlight Cmd+Space automatically on first launch unless the user opted out.
        let defaults = UserDefaults.standard
        let userDisabledOverride = defaults.bool(forKey: "userOptedOutSpotlightOverride")
        if !userDisabledOverride && !spotlightOverride.isNativeSpotlightDisabled {
            _ = spotlightOverride.disableNativeSpotlight()
        }

        isHotKeyActive = hotKeyManager.registerCommandSpace()
        if !isHotKeyActive && !userDisabledOverride {
            // Brief retry after activateSettings updates WindowServer hotkey bindings.
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(350))
                guard let self else { return }
                self.isHotKeyActive = self.hotKeyManager.registerCommandSpace()
            }
        }

        menuBarController = MenuBarController(
            onOpen: { [weak self] in self?.windowController?.show() },
            onRefresh: { [weak self] in self?.viewModel.reloadApps(invalidateIcons: true, showFeedback: true) },
            onResetPosition: { [weak self] in self?.windowController?.resetPosition() },
            onSelectTheme: { [weak self] theme in
                guard let self else { return }
                self.viewModel.setTheme(theme, showFeedback: true)
            },
            onSelectLanguage: { [weak self] language in
                guard let self else { return }
                L10n.shared.preference = language
                self.viewModel.showTemporaryBanner(
                    L10n.shared.bannerLanguageChanged(L10n.shared.menuLanguageLabel(language))
                )
            },
            onToggleSpotlightOverride: { [weak self] in self?.toggleSpotlightOverride() },
            onToggleLaunchAtLogin: { [weak self] in self?.toggleLaunchAtLogin() },
            onCheckForUpdates: { UpdateManager.shared.checkFromMenu() },
            onToggleAutoCheckUpdates: {
                UpdateManager.shared.autoCheckEnabled.toggle()
            },
            onQuit: { NSApp.terminate(nil) },
            currentTheme: { [weak self] in self?.viewModel.theme ?? .z2x3 },
            currentLanguage: { L10n.shared.preference },
            hasCustomPosition: { [weak self] in self?.windowController?.hasCustomPosition ?? false },
            isSpotlightOverridden: { [weak self] in self?.spotlightOverride.isNativeSpotlightDisabled ?? false },
            isLaunchAtLoginEnabled: { [weak self] in self?.launchAtLogin.isEnabled ?? false },
            isAutoCheckUpdatesEnabled: { UpdateManager.shared.autoCheckEnabled },
            isHotKeyRegistered: { [weak self] in self?.isHotKeyActive ?? false },
            appCount: { [weak self] in self?.viewModel.totalAppCount ?? 0 },
            updateState: { UpdateManager.shared.state }
        )

        L10n.shared.onChange = { [weak self] in
            self?.menuBarController?.refreshLocalizedStrings()
        }
        UpdateManager.shared.onStateChange = { [weak self] in
            self?.menuBarController?.refreshLocalizedStrings()
        }

        viewModel.reloadApps()
        startDirectoryWatcher()
        UpdateManager.shared.startScheduledChecks()

        if CommandLine.arguments.contains("--show") {
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(250))
                self?.windowController?.show()
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        windowController?.show()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeyManager.unregister()
        directoryWatcher?.stop()
    }

    private func terminateIfDuplicateRunning() -> Bool {
        let myPID = ProcessInfo.processInfo.processIdentifier
        let bundleID = Bundle.main.bundleIdentifier ?? "com.local.quickshift"
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .filter { $0.processIdentifier != myPID }
        if !others.isEmpty {
            Self.logger.notice("Another Quickshift instance is already running; exiting")
            NSApp.terminate(nil)
            return true
        }
        return false
    }

    private func toggleLauncher() {
        windowController?.toggle()
    }

    private func toggleSpotlightOverride() {
        let defaults = UserDefaults.standard
        if spotlightOverride.isNativeSpotlightDisabled {
            hotKeyManager.unregister()
            isHotKeyActive = false
            _ = spotlightOverride.restoreNativeSpotlight()
            defaults.set(true, forKey: "userOptedOutSpotlightOverride")
        } else {
            defaults.set(false, forKey: "userOptedOutSpotlightOverride")
            _ = spotlightOverride.disableNativeSpotlight()
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(250))
                guard let self else { return }
                self.isHotKeyActive = self.hotKeyManager.registerCommandSpace()
            }
        }
    }

    private func toggleLaunchAtLogin() {
        let next = !launchAtLogin.isEnabled
        do {
            try launchAtLogin.setEnabled(next)
        } catch {
            Self.logger.error("Failed to toggle Launch at Login: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func startDirectoryWatcher() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let urls = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            URL(fileURLWithPath: "/Applications/Utilities", isDirectory: true),
            home.appendingPathComponent("Applications", isDirectory: true),
            home.appendingPathComponent("Applications/Chrome Apps.localized", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true),
        ]
        directoryWatcher = DirectoryWatcher(urls: urls) { [weak self] in
            self?.viewModel.reloadApps()
        }
    }
}
