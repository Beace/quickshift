import Foundation
import os

final class SpotlightOverrideManager {
    private static let logger = Logger(subsystem: "com.local.quickshift", category: "spotlight-override")
    private static let hotKeysDomain = "com.apple.symbolichotkeys" as CFString
    private static let hotKeysKey = "AppleSymbolicHotKeys" as CFString
    private static let spotlightKey = "64"
    private static let activateSettingsPath = "/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings"

    private static let backupDataKey = "previousSpotlightHotKey64Data"
    private static let backupWasAbsentKey = "previousSpotlightHotKey64WasAbsent"

    private let defaults = UserDefaults.standard

    /// Returns true if native Spotlight Cmd+Space (symbolic hotkey 64) is currently disabled.
    var isNativeSpotlightDisabled: Bool {
        guard let hotKeys = currentSymbolicHotKeys(),
              let entry = hotKeys[Self.spotlightKey] as? [String: Any],
              let enabled = entry["enabled"]
        else {
            // Absent key means macOS default (Spotlight Cmd+Space enabled).
            return false
        }
        if let boolValue = enabled as? Bool {
            return !boolValue
        }
        if let intValue = enabled as? Int {
            return intValue == 0
        }
        if let numberValue = enabled as? NSNumber {
            return numberValue.intValue == 0
        }
        return false
    }

    @discardableResult
    func disableNativeSpotlight() -> Bool {
        var hotKeys = currentSymbolicHotKeys() ?? [:]

        // Save the original user setting only once so restore is always exact.
        if defaults.object(forKey: Self.backupWasAbsentKey) == nil {
            if let existing = hotKeys[Self.spotlightKey] {
                if let data = try? PropertyListSerialization.data(
                    fromPropertyList: existing,
                    format: .binary,
                    options: 0
                ) {
                    defaults.set(data, forKey: Self.backupDataKey)
                    defaults.set(false, forKey: Self.backupWasAbsentKey)
                }
            } else {
                defaults.removeObject(forKey: Self.backupDataKey)
                defaults.set(true, forKey: Self.backupWasAbsentKey)
            }
        }

        hotKeys[Self.spotlightKey] = [
            "enabled": false,
            "value": [
                "parameters": [32, 49, 1_048_576],
                "type": "standard",
            ],
        ]

        let saved = saveSymbolicHotKeys(hotKeys)
        if saved {
            applySettings()
            Self.logger.notice("Disabled native Spotlight hotkey (64)")
        }
        return saved
    }

    @discardableResult
    func restoreNativeSpotlight() -> Bool {
        var hotKeys = currentSymbolicHotKeys() ?? [:]
        let wasAbsent = defaults.bool(forKey: Self.backupWasAbsentKey)

        if wasAbsent {
            hotKeys.removeValue(forKey: Self.spotlightKey)
        } else if let data = defaults.data(forKey: Self.backupDataKey),
                  let restored = try? PropertyListSerialization.propertyList(
                      from: data,
                      options: [],
                      format: nil
                  ) {
            hotKeys[Self.spotlightKey] = restored
        } else {
            hotKeys.removeValue(forKey: Self.spotlightKey)
        }

        let saved = saveSymbolicHotKeys(hotKeys)
        if saved {
            defaults.removeObject(forKey: Self.backupDataKey)
            defaults.removeObject(forKey: Self.backupWasAbsentKey)
            applySettings()
            Self.logger.notice("Restored native Spotlight hotkey (64)")
        }
        return saved
    }

    private func currentSymbolicHotKeys() -> [String: Any]? {
        CFPreferencesSynchronize(
            Self.hotKeysDomain,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        let raw = CFPreferencesCopyValue(
            Self.hotKeysKey,
            Self.hotKeysDomain,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        return raw as? [String: Any]
    }

    private func saveSymbolicHotKeys(_ hotKeys: [String: Any]) -> Bool {
        CFPreferencesSetValue(
            Self.hotKeysKey,
            hotKeys as CFDictionary,
            Self.hotKeysDomain,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        return CFPreferencesSynchronize(
            Self.hotKeysDomain,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
    }

    private func applySettings() {
        guard FileManager.default.isExecutableFile(atPath: Self.activateSettingsPath) else {
            Self.logger.error("activateSettings not found at \(Self.activateSettingsPath, privacy: .public)")
            return
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: Self.activateSettingsPath)
        process.arguments = ["-u"]
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            Self.logger.error("Failed to invoke activateSettings: \(error.localizedDescription, privacy: .public)")
        }
    }
}
