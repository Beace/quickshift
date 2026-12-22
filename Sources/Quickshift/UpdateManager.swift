import AppKit
import CryptoKit
import Foundation
import Observation
import os
import QuickshiftCore

@Observable
final class UpdateManager {
    enum State: Equatable {
        case idle
        case checking
        case available(GitHubRelease)
        case downloading(version: String, progress: Double)
        case installing(version: String)
    }

    static let shared = UpdateManager()

    private static let logger = Logger(subsystem: "com.local.quickshift", category: "updater")
    private static let repoSlug = "Beace/quickshift"
    private static let latestReleaseAPI = URL(string: "https://api.github.com/repos/\(repoSlug)/releases/latest")!
    static let releasesPageURL = URL(string: "https://github.com/\(repoSlug)/releases")!
    private static let autoCheckDefaultsKey = "autoCheckUpdates"
    private static let periodicInterval: Duration = .seconds(6 * 3600)
    private static let initialDelay: Duration = .seconds(10)

    private(set) var state: State = .idle
    private(set) var availableRelease: GitHubRelease?
    private(set) var lastCheckDate: Date?

    var autoCheckEnabled: Bool {
        didSet {
            guard autoCheckEnabled != oldValue else { return }
            UserDefaults.standard.set(autoCheckEnabled, forKey: Self.autoCheckDefaultsKey)
            if autoCheckEnabled {
                startScheduledChecks()
            } else {
                scheduleTask?.cancel()
                scheduleTask = nil
            }
        }
    }

    @ObservationIgnored private var scheduleTask: Task<Void, Never>?
    @ObservationIgnored var onStateChange: (() -> Void)?

    var currentVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    var isBusy: Bool {
        switch state {
        case .checking, .downloading, .installing: true
        case .idle, .available: false
        }
    }

    private init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: Self.autoCheckDefaultsKey) == nil {
            self.autoCheckEnabled = true
        } else {
            self.autoCheckEnabled = defaults.bool(forKey: Self.autoCheckDefaultsKey)
        }
    }

    func startScheduledChecks() {
        scheduleTask?.cancel()
        guard autoCheckEnabled else { return }
        scheduleTask = Task { [weak self] in
            try? await Task.sleep(for: Self.initialDelay)
            while !Task.isCancelled {
                guard let self, self.autoCheckEnabled else { return }
                await self.checkForUpdates(interactive: false)
                try? await Task.sleep(for: Self.periodicInterval)
            }
        }
    }

    func checkFromMenu() {
        if let release = availableRelease {
            presentAvailableAlert(release: release)
            return
        }
        guard !isBusy else { return }
        Task {
            await checkForUpdates(interactive: true)
        }
    }

    func checkForUpdates(interactive: Bool) async {
        guard !isBusy else { return }
        setState(.checking)

        do {
            let release = try await fetchLatestRelease()
            lastCheckDate = .now

            if GitHubRelease.isNewer(release, than: currentVersion) {
                availableRelease = release
                setState(.available(release))
                Self.logger.notice("Update available: \(release.tagName, privacy: .public) (current \(self.currentVersion, privacy: .public))")
                if interactive {
                    presentAvailableAlert(release: release)
                }
            } else {
                availableRelease = nil
                setState(.idle)
                if interactive {
                    presentUpToDateAlert(version: currentVersion)
                }
            }
        } catch let error as UpdateError where error == .noPublishedRelease {
            lastCheckDate = .now
            availableRelease = nil
            setState(.idle)
            if interactive {
                presentUpToDateAlert(version: currentVersion)
            }
        } catch {
            setState(availableRelease.map(State.available) ?? .idle)
            let message = (error as? UpdateError)?.localizedMessage ?? error.localizedDescription
            Self.logger.error("Update check failed: \(message, privacy: .public)")
            if interactive {
                presentErrorAlert(message: message)
            }
        }
    }

    func openReleasesPage() {
        NSWorkspace.shared.open(Self.releasesPageURL)
    }

    private func setState(_ newState: State) {
        state = newState
        onStateChange?()
    }

    private func fetchLatestRelease() async throws -> GitHubRelease {
        var request = URLRequest(url: Self.latestReleaseAPI)
        request.timeoutInterval = 15
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Quickshift/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw UpdateError.invalidResponse
        }
        if http.statusCode == 404 {
            throw UpdateError.noPublishedRelease
        }
        guard (200..<300).contains(http.statusCode) else {
            throw UpdateError.httpStatus(http.statusCode)
        }
        let decoder = JSONDecoder()
        return try decoder.decode(GitHubRelease.self, from: data)
    }

    private func installUpdate(from release: GitHubRelease) async {
        guard let archiveAsset = GitHubRelease.selectArchiveAsset(from: release.assets) else {
            presentErrorAlert(message: L10n.shared.updateNoAssetMessage, fallbackURL: release.htmlURL)
            return
        }

        let targetBundleURL = Bundle.main.bundleURL.standardizedFileURL
        let parentDir = targetBundleURL.deletingLastPathComponent()
        guard targetBundleURL.pathExtension == "app",
              FileManager.default.isWritableFile(atPath: parentDir.path)
        else {
            presentErrorAlert(message: L10n.shared.updateNotWritableMessage, fallbackURL: release.htmlURL)
            return
        }

        let version = release.tagName
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("QuickshiftUpdate-\(UUID().uuidString)", isDirectory: true)
        var cleanupTempDir = true
        defer {
            if cleanupTempDir {
                try? FileManager.default.removeItem(at: tempDir)
            }
        }

        do {
            try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
            setState(.downloading(version: version, progress: 0))

            let archiveURL = tempDir.appendingPathComponent(archiveAsset.name)
            try await downloadAsset(from: archiveAsset.browserDownloadURL, to: archiveURL) { [weak self] progress in
                Task { @MainActor [weak self] in
                    guard let self, case .downloading = self.state else { return }
                    self.setState(.downloading(version: version, progress: progress))
                }
            }

            setState(.installing(version: version))

            let expectedDigest = try await resolveExpectedSHA256(for: archiveAsset, in: release.assets)
            if let expectedDigest {
                let actualDigest = try await Self.sha256Hex(of: archiveURL)
                guard actualDigest == expectedDigest else {
                    throw UpdateError.checksumMismatch
                }
            }

            let extractDir = tempDir.appendingPathComponent("extracted", isDirectory: true)
            try FileManager.default.createDirectory(at: extractDir, withIntermediateDirectories: true)
            try await Self.runProcess(
                executable: "/usr/bin/ditto",
                arguments: ["-x", "-k", archiveURL.path, extractDir.path]
            )

            guard let newBundleURL = Self.findAppBundle(in: extractDir) else {
                throw UpdateError.invalidBundle
            }
            try Self.validateBundle(at: newBundleURL)
            try await Self.runProcess(
                executable: "/usr/bin/codesign",
                arguments: ["--verify", "--deep", "--strict", newBundleURL.path]
            )

            let scriptURL = tempDir.appendingPathComponent("apply_update.sh")
            let backupURL = tempDir.appendingPathComponent("Quickshift.old.app", isDirectory: true)
            let pid = ProcessInfo.processInfo.processIdentifier
            let script = """
            #!/bin/sh
            set -eu
            PID="\(pid)"
            TARGET="\(Self.shellEscape(targetBundleURL.path))"
            NEW_APP="\(Self.shellEscape(newBundleURL.path))"
            BACKUP="\(Self.shellEscape(backupURL.path))"
            TEMP_DIR="\(Self.shellEscape(tempDir.path))"

            while kill -0 "$PID" 2>/dev/null; do
              sleep 0.1
            done

            if [ -e "$TARGET" ]; then
              mv "$TARGET" "$BACKUP"
            fi

            if mv "$NEW_APP" "$TARGET"; then
              rm -rf "$BACKUP"
              xattr -dr com.apple.quarantine "$TARGET" 2>/dev/null || true
              open "$TARGET" || true
            else
              if [ -e "$BACKUP" ]; then
                mv "$BACKUP" "$TARGET" || true
              fi
              open "$TARGET" || true
              exit 1
            fi

            rm -rf "$TEMP_DIR"
            """
            try Data(script.utf8).write(to: scriptURL, options: [.atomic])
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: scriptURL.path)

            let launcher = Process()
            launcher.executableURL = URL(fileURLWithPath: "/bin/sh")
            launcher.arguments = [scriptURL.path]
            launcher.standardOutput = Pipe()
            launcher.standardError = Pipe()
            try launcher.run()

            cleanupTempDir = false
            NSApp.terminate(nil)
        } catch {
            setState(.available(release))
            let message = (error as? UpdateError)?.localizedMessage ?? error.localizedDescription
            Self.logger.error("Update installation failed: \(message, privacy: .public)")
            presentErrorAlert(message: message, fallbackURL: release.htmlURL)
        }
    }

    private func resolveExpectedSHA256(
        for archive: GitHubRelease.Asset,
        in assets: [GitHubRelease.Asset]
    ) async throws -> String? {
        if let digest = archive.digest, let parsed = GitHubRelease.parseSHA256Hex(from: digest) {
            return parsed
        }
        if let checksumAsset = GitHubRelease.companionChecksumAsset(for: archive, in: assets) {
            var request = URLRequest(url: checksumAsset.browserDownloadURL)
            request.timeoutInterval = 15
            request.setValue("Quickshift/\(currentVersion)", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
               let text = String(data: data, encoding: .utf8) {
                return GitHubRelease.parseSHA256Hex(from: text)
            }
        }
        return nil
    }

    private func downloadAsset(
        from url: URL,
        to destination: URL,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws {
        var request = URLRequest(url: url)
        request.timeoutInterval = 120
        request.setValue("Quickshift/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        let (asyncBytes, response) = try await URLSession.shared.bytes(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw UpdateError.httpStatus((response as? HTTPURLResponse)?.statusCode ?? -1)
        }

        let expectedLength = http.expectedContentLength
        FileManager.default.createFile(atPath: destination.path, contents: nil)
        let handle = try FileHandle(forWritingTo: destination)
        defer { try? handle.close() }

        var buffer = Data()
        buffer.reserveCapacity(65_536)
        var received: Int64 = 0
        var lastReportedPercent = -1

        for try await byte in asyncBytes {
            buffer.append(byte)
            received += 1
            if buffer.count >= 65_536 {
                try handle.write(contentsOf: buffer)
                buffer.removeAll(keepingCapacity: true)
                if expectedLength > 0 {
                    let fraction = min(1.0, Double(received) / Double(expectedLength))
                    let percent = Int(fraction * 100)
                    if percent != lastReportedPercent {
                        lastReportedPercent = percent
                        onProgress(fraction)
                    }
                }
            }
        }
        if !buffer.isEmpty {
            try handle.write(contentsOf: buffer)
        }
        onProgress(1.0)
    }

    @concurrent
    private static func sha256Hex(of fileURL: URL) async throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 65_536), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func findAppBundle(in root: URL) -> URL? {
        let direct = root.appendingPathComponent("Quickshift.app", isDirectory: true)
        if FileManager.default.fileExists(atPath: direct.path) {
            return direct
        }
        guard let children = try? FileManager.default.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }
        for child in children {
            if child.pathExtension == "app" {
                return child
            }
            let nested = child.appendingPathComponent("Quickshift.app", isDirectory: true)
            if FileManager.default.fileExists(atPath: nested.path) {
                return nested
            }
        }
        return nil
    }

    private static func validateBundle(at bundleURL: URL) throws {
        let infoPlistURL = bundleURL.appendingPathComponent("Contents/Info.plist")
        let executableURL = bundleURL.appendingPathComponent("Contents/MacOS/Quickshift")
        guard let data = try? Data(contentsOf: infoPlistURL),
              let dict = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              dict["CFBundleIdentifier"] as? String == "com.local.quickshift",
              FileManager.default.isExecutableFile(atPath: executableURL.path)
        else {
            throw UpdateError.invalidBundle
        }
    }

    @concurrent
    private static func runProcess(executable: String, arguments: [String]) async throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            if executable.hasSuffix("codesign") {
                throw UpdateError.signatureFailed
            }
            throw UpdateError.processFailed(executable, process.terminationStatus)
        }
    }

    private static func shellEscape(_ path: String) -> String {
        // Inside double quotes in /bin/sh, escape \, ", $, and `
        var escaped = ""
        for ch in path {
            switch ch {
            case "\\", "\"", "$", "`":
                escaped.append("\\")
                escaped.append(ch)
            default:
                escaped.append(ch)
            }
        }
        return escaped
    }

    // MARK: - Alerts

    private func presentUpToDateAlert(version: String) {
        let l10n = L10n.shared
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = l10n.updateUpToDateTitle
        alert.informativeText = l10n.updateUpToDateBody(version)
        alert.addButton(withTitle: l10n.updateOKButton)
        alert.runModal()
    }

    private func presentAvailableAlert(release: GitHubRelease) {
        let l10n = L10n.shared
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = l10n.updateAvailableTitle(release.tagName)
        alert.informativeText = l10n.updateAvailableBody(
            current: currentVersion,
            latest: release.tagName,
            notes: release.body
        )
        alert.addButton(withTitle: l10n.updateInstallButton)
        alert.addButton(withTitle: l10n.updateOpenReleaseButton)
        alert.addButton(withTitle: l10n.updateLaterButton)

        switch alert.runModal() {
        case .alertFirstButtonReturn:
            Task {
                await installUpdate(from: release)
            }
        case .alertSecondButtonReturn:
            NSWorkspace.shared.open(release.htmlURL)
        default:
            break
        }
    }

    private func presentErrorAlert(message: String, fallbackURL: URL = UpdateManager.releasesPageURL) {
        let l10n = L10n.shared
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = l10n.updateErrorTitle
        alert.informativeText = message
        alert.addButton(withTitle: l10n.updateOKButton)
        alert.addButton(withTitle: l10n.updateOpenReleaseButton)
        if alert.runModal() == .alertSecondButtonReturn {
            NSWorkspace.shared.open(fallbackURL)
        }
    }

    private enum UpdateError: Error, Equatable {
        case noPublishedRelease
        case invalidResponse
        case httpStatus(Int)
        case checksumMismatch
        case invalidBundle
        case signatureFailed
        case processFailed(String, Int32)

        @MainActor
        var localizedMessage: String {
            let l10n = L10n.shared
            return switch self {
            case .noPublishedRelease: l10n.updateNoReleaseMessage
            case .invalidResponse: "Invalid response from GitHub."
            case let .httpStatus(code): "GitHub returned HTTP \(code)."
            case .checksumMismatch: l10n.updateChecksumMismatchMessage
            case .invalidBundle: l10n.updateInvalidBundleMessage
            case .signatureFailed: l10n.updateSignatureFailedMessage
            case let .processFailed(cmd, status): "\(cmd) exited with status \(status)."
            }
        }
    }
}
