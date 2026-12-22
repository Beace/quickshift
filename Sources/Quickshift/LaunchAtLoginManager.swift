import Foundation
import os

final class LaunchAtLoginManager {
    private static let logger = Logger(subsystem: "com.local.quickshift", category: "login-item")
    static let label = "com.local.quickshift"

    private var plistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(Self.label).plist")
    }

    var isEnabled: Bool {
        FileManager.default.fileExists(atPath: plistURL.path)
    }

    func setEnabled(_ enabled: Bool) throws {
        let fileManager = FileManager.default
        if !enabled {
            if fileManager.fileExists(atPath: plistURL.path) {
                try fileManager.removeItem(at: plistURL)
                Self.logger.notice("Removed LaunchAgent plist")
            }
            return
        }

        guard let executablePath = Bundle.main.executableURL?.path else {
            return
        }
        let dir = plistURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)

        let plist: [String: Any] = [
            "Label": Self.label,
            "ProgramArguments": [executablePath],
            "RunAtLoad": true,
            "KeepAlive": false,
            "ProcessType": "Interactive",
            "LimitLoadToSessionType": "Aqua",
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: plistURL, options: [.atomic])
        Self.logger.notice("Installed LaunchAgent plist for \(executablePath, privacy: .public)")
    }
}
