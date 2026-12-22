import AppKit
import QuickshiftCore
import Foundation
import Observation
import os

@Observable
final class LauncherViewModel {
    private static let logger = Logger(subsystem: "com.local.quickshift", category: "launcher")
    private static let maxRenderedMatches = 30
    private static let themeDefaultsKey = "selectedTheme"

    var theme: LauncherTheme {
        didSet {
            if theme != oldValue {
                UserDefaults.standard.set(theme.rawValue, forKey: Self.themeDefaultsKey)
                onLayoutChange?()
            }
        }
    }

    var query: String = "" {
        didSet {
            if query != oldValue {
                recomputeMatches(resetSelection: true, fromQueryChange: true)
            }
        }
    }

    private(set) var matches: [AppMatch] = []
    private(set) var selectedIndex: Int = 0
    private(set) var totalAppCount: Int = 0
    private(set) var isScanning: Bool = false
    private(set) var duplicateDisplayNames: Set<String> = []
    private(set) var runningBundleIDs: Set<String> = []
    private(set) var runningURLs: Set<String> = []
    private(set) var statusBanner: String?

    var focusRequestToken: Int = 0
    var scrollToSelectionToken: Int = 0
    var scrollToTopToken: Int = 0

    private var allApps: [AppItem] = []
    private var usage: [String: UsageRecord]
    private let usageStore = UsageStore()
    private var scanGeneration: Int = 0
    private var iconRefreshTask: Task<Void, Never>?
    private var statusClearTask: Task<Void, Never>?

    var onRequestDismiss: (() -> Void)?
    var onLayoutChange: (() -> Void)?

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.themeDefaultsKey)
        self.theme = saved.flatMap(LauncherTheme.init(rawValue:)) ?? .z2x3
        self.usage = usageStore.load()
        refreshRunningApps()
    }

    func setTheme(_ newTheme: LauncherTheme, showFeedback: Bool = true) {
        theme = newTheme
        if showFeedback {
            showTemporaryBanner(L10n.shared.bannerTheme(newTheme.displayName))
        }
    }

    func cycleTheme() {
        setTheme(theme.next, showFeedback: true)
    }

    var selectedMatch: AppMatch? {
        guard matches.indices.contains(selectedIndex) else { return nil }
        return matches[selectedIndex]
    }

    func prepareForPresentation() {
        statusBanner = nil
        refreshRunningApps()
        if !query.isEmpty {
            query = ""
        } else {
            recomputeMatches(resetSelection: true, fromQueryChange: true)
        }
        focusRequestToken &+= 1
        refreshStaleIcons()
    }

    func refreshRunningApps() {
        let running = NSWorkspace.shared.runningApplications
        var bundleIDs = Set<String>()
        var urls = Set<String>()
        for app in running where app.activationPolicy == .regular {
            if let bid = app.bundleIdentifier {
                bundleIDs.insert(bid)
            }
            if let url = app.bundleURL {
                urls.insert(url.standardizedFileURL.path)
            }
        }
        runningBundleIDs = bundleIDs
        runningURLs = urls
    }

    func isRunning(_ item: AppItem) -> Bool {
        if let bid = item.bundleID, runningBundleIDs.contains(bid) {
            return true
        }
        return runningURLs.contains(item.url.standardizedFileURL.path)
    }

    func reloadApps(invalidateIcons: Bool = false, showFeedback: Bool = false) {
        scanGeneration &+= 1
        iconRefreshTask?.cancel()
        iconRefreshTask = nil
        let generation = scanGeneration
        let excludedIDs: Set<String> = if let selfID = Bundle.main.bundleIdentifier {
            [selfID]
        } else {
            ["com.local.quickshift"]
        }

        isScanning = true
        if invalidateIcons {
            IconCache.shared.invalidateAll()
        }

        Task {
            let result = await Self.scanAppsInBackground(excludedBundleIDs: excludedIDs)
            guard generation == scanGeneration else { return }
            let scanned = result.apps
            let iconStamps = result.stamps
            allApps = scanned
            totalAppCount = scanned.count

            var counts: [String: Int] = [:]
            for app in scanned {
                counts[app.displayName.lowercased(), default: 0] += 1
            }
            duplicateDisplayNames = Set(counts.filter { $0.value > 1 }.keys)

            let changedPaths = IconCache.shared.reconcile(
                latestStamps: iconStamps,
                pruneMissing: true
            )
            if !changedPaths.isEmpty {
                Self.logger.notice("Invalidated \(changedPaths.count) changed app icon(s)")
            }

            isScanning = false
            recomputeMatches(resetSelection: false, fromQueryChange: false)
            onLayoutChange?()
            IconCache.shared.prewarm(apps: scanned, stamps: iconStamps)
            Self.logger.notice("Indexed \(scanned.count) applications")

            if showFeedback {
                showTemporaryBanner(L10n.shared.bannerRefreshed(scanned.count))
            }
        }
    }

    private func refreshStaleIcons() {
        guard !allApps.isEmpty else { return }
        iconRefreshTask?.cancel()
        let targets = allApps.map { (path: $0.url.path, iconFileName: $0.iconFileName) }
        let appsSnapshot = allApps
        iconRefreshTask = Task {
            let latestStamps = await Self.captureIconStamps(for: targets)
            guard !Task.isCancelled else { return }
            let changedPaths = IconCache.shared.reconcile(
                latestStamps: latestStamps,
                pruneMissing: false,
                warmImmediatelyLimit: 8
            )
            guard !changedPaths.isEmpty else { return }
            Self.logger.notice("Refreshed \(changedPaths.count) stale app icon(s)")
            if changedPaths.count > 8 {
                IconCache.shared.prewarm(apps: appsSnapshot, stamps: latestStamps)
            }
        }
    }

    @concurrent
    private static func scanAppsInBackground(excludedBundleIDs: Set<String>) async -> (apps: [AppItem], stamps: [String: IconStamp]) {
        let apps = AppScanner.scan(excludedBundleIDs: excludedBundleIDs)
        var stamps: [String: IconStamp] = [:]
        stamps.reserveCapacity(apps.count)
        for app in apps {
            stamps[app.url.path] = IconStamp.capture(at: app.url.path, iconFileName: app.iconFileName)
        }
        return (apps, stamps)
    }

    @concurrent
    private static func captureIconStamps(for targets: [(path: String, iconFileName: String?)]) async -> [String: IconStamp] {
        var stamps: [String: IconStamp] = [:]
        stamps.reserveCapacity(targets.count)
        for target in targets {
            stamps[target.path] = IconStamp.capture(at: target.path, iconFileName: target.iconFileName)
        }
        return stamps
    }

    func recomputeMatches(resetSelection: Bool, fromQueryChange: Bool = false) {
        let rawUpdated = AppMatcher.match(
            query: query,
            apps: allApps,
            usage: usage,
            emptyQueryLimit: 8
        )
        let updated = rawUpdated.count > Self.maxRenderedMatches
            ? Array(rawUpdated.prefix(Self.maxRenderedMatches))
            : rawUpdated

        let listUnchanged = matches.count == updated.count
            && zip(matches, updated).allSatisfy { $0.id == $1.id }
        let previousID = selectedMatch?.id

        if !listUnchanged {
            matches = updated
            onLayoutChange?()
        }

        if updated.isEmpty {
            if selectedIndex != 0 {
                selectedIndex = 0
            }
            return
        }

        if resetSelection {
            if selectedIndex != 0 {
                selectedIndex = 0
            }
            if fromQueryChange && !listUnchanged {
                scrollToTopToken &+= 1
            }
        } else if let previousID, let restoredIndex = updated.firstIndex(where: { $0.id == previousID }) {
            if selectedIndex != restoredIndex {
                selectedIndex = restoredIndex
            }
        } else {
            let clamped = min(selectedIndex, updated.count - 1)
            if selectedIndex != clamped {
                selectedIndex = clamped
            }
        }
    }

    func moveSelection(by delta: Int) {
        guard !matches.isEmpty else { return }
        let next = max(0, min(matches.count - 1, selectedIndex + delta))
        if next != selectedIndex {
            selectedIndex = next
            scrollToSelectionToken &+= 1
        }
    }

    func select(index: Int) {
        guard matches.indices.contains(index) else { return }
        selectedIndex = index
    }

    func launchSelected() {
        guard let target = selectedMatch else { return }
        launch(item: target.item)
    }

    func launchMatch(atOneBasedIndex index: Int) {
        let zeroBased = index - 1
        guard matches.indices.contains(zeroBased) else { return }
        launch(item: matches[zeroBased].item)
    }

    func launch(item: AppItem) {
        recordLaunch(for: item)
        onRequestDismiss?()

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        configuration.addsToRecentItems = false

        let targetURL = item.url
        let appName = item.displayName
        NSWorkspace.shared.openApplication(at: targetURL, configuration: configuration) { _, error in
            if let error {
                Task { @MainActor in
                    Self.logger.error("Failed to launch \(appName, privacy: .public): \(error.localizedDescription, privacy: .public)")
                }
            }
        }
    }

    func revealSelectedInFinder() {
        guard let target = selectedMatch else { return }
        onRequestDismiss?()
        NSWorkspace.shared.activateFileViewerSelecting([target.item.url])
    }

    func copySelectedPath() {
        guard let target = selectedMatch else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(target.item.url.path, forType: .string)
        showTemporaryBanner(L10n.shared.bannerPathCopied)
    }

    func showTemporaryBanner(_ text: String) {
        statusClearTask?.cancel()
        statusBanner = text
        statusClearTask = Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            statusBanner = nil
        }
    }

    private func recordLaunch(for item: AppItem) {
        let existing = usage[item.id]
        let updated = UsageRecord(
            launchCount: (existing?.launchCount ?? 0) + 1,
            lastLaunchedAt: .now
        )
        usage[item.id] = updated
        let snapshot = usage
        let store = usageStore
        Task {
            try? await Self.persistUsage(snapshot, store: store)
        }
    }

    @concurrent
    private static func persistUsage(_ records: [String: UsageRecord], store: UsageStore) async throws {
        try store.save(records)
    }
}
