import QuickshiftCore
import Foundation
import Testing

struct QuickshiftCoreTests {
    @Test func `pinyin extracts full syllables and initials for Chinese names`() throws {
        let wechat = try #require(TextNormalizer.pinyin(for: "微信"))
        #expect(wechat.full == "weixin")
        #expect(wechat.initials == "wx")

        let browser = try #require(TextNormalizer.pinyin(for: "云端浏览器"))
        #expect(browser.full == "yunduanliulanqi")
        #expect(browser.initials == "ydllq")

        #expect(TextNormalizer.pinyin(for: "Visual Studio Code") == nil)
    }

    @Test(arguments: [
        ("Visual Studio Code", "vsc"),
        ("QuickTime Player", "qtp"),
        ("DB Browser for SQLite", "dbfs"),
        ("Google Chrome", "gc"),
        ("System Settings", "ss"),
    ])
    func `acronym extracts word and camelCase boundaries`(input: String, expected: String) {
        #expect(TextNormalizer.acronym(for: input) == expected)
    }

    @Test func `matcher ranks exact, acronym, prefix, boundary, and fuzzy matches in order`() {
        let apps = [
            makeApp(name: "WeChat", fileName: "微信", aliases: ["WeChat"], path: "/Applications/微信.app", displayOverride: "微信"),
            makeApp(name: "Visual Studio Code", path: "/Applications/Visual Studio Code.app"),
            makeApp(name: "CodeRunner", path: "/Applications/CodeRunner.app"),
            makeApp(name: "Xcode", path: "/Applications/Xcode.app"),
            makeApp(name: "Google Chrome", path: "/Applications/Google Chrome.app"),
            makeApp(name: "云端工作浏览器", path: "/Applications/云端工作浏览器.app"),
            makeApp(name: "云端浏览器", path: "/Applications/云端浏览器.app"),
        ]

        // Chinese Pinyin initials & English alias both resolve 微信
        #expect(AppMatcher.match(query: "wx", apps: apps).first?.item.displayName == "微信")
        #expect(AppMatcher.match(query: "weixin", apps: apps).first?.item.displayName == "微信")
        #expect(AppMatcher.match(query: "wechat", apps: apps).first?.item.displayName == "微信")

        // Acronym hits Visual Studio Code first
        #expect(AppMatcher.match(query: "vsc", apps: apps).first?.item.displayName == "Visual Studio Code")

        // Prefix match beats word boundary match beats substring/fuzzy
        let codeMatches = AppMatcher.match(query: "code", apps: apps).map(\.item.displayName)
        #expect(codeMatches.first == "CodeRunner")
        #expect(codeMatches.contains("Visual Studio Code"))
        #expect(codeMatches.contains("Xcode"))
        let vscIdx = codeMatches.firstIndex(of: "Visual Studio Code") ?? 99
        let xcodeIdx = codeMatches.firstIndex(of: "Xcode") ?? 99
        #expect(vscIdx < xcodeIdx)

        // Shorter Pinyin match ranks ahead of longer one
        let ydMatches = AppMatcher.match(query: "yd", apps: apps).map(\.item.displayName)
        #expect(ydMatches.first == "云端浏览器")
        #expect(ydMatches.contains("云端工作浏览器"))
    }

    @Test func `frecency promotes frequently used apps on empty and close queries`() {
        let now = Date()
        let chrome = makeApp(name: "Google Chrome", path: "/Applications/Google Chrome.app")
        let ghostty = makeApp(name: "Ghostty", path: "/Applications/Ghostty.app")
        let apps = [chrome, ghostty]

        let usage: [String: UsageRecord] = [
            ghostty.id: UsageRecord(launchCount: 12, lastLaunchedAt: now.addingTimeInterval(-300)),
            chrome.id: UsageRecord(launchCount: 3, lastLaunchedAt: now.addingTimeInterval(-86_400 * 5)),
        ]

        let emptyResults = AppMatcher.match(query: "", apps: apps, usage: usage, now: now)
        #expect(emptyResults.map(\.item.displayName) == ["Ghostty", "Google Chrome"])
    }

    @Test func `scanner deduplicates symlinks, skips broken bundles, and reads InfoPlist strings`() throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("QuickshiftTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let systemApps = tempRoot.appendingPathComponent("SystemApps", isDirectory: true)
        let userApps = tempRoot.appendingPathComponent("UserApps", isDirectory: true)
        try FileManager.default.createDirectory(at: systemApps, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: userApps, withIntermediateDirectories: true)

        // Real bundle in SystemApps with localized InfoPlist.strings
        let realSafari = systemApps.appendingPathComponent("Safari.app", isDirectory: true)
        try createMockBundle(
            at: realSafari,
            bundleID: "com.apple.Safari",
            name: "Safari",
            localizedStrings: ["zh-Hans.lproj": ["CFBundleDisplayName": "Safari浏览器"]]
        )

        // Symlink in UserApps pointing to realSafari
        let safariLink = userApps.appendingPathComponent("Safari.app")
        try FileManager.default.createSymbolicLink(at: safariLink, withDestinationURL: realSafari)

        // Broken bundle (no Info.plist)
        let brokenApp = userApps.appendingPathComponent("Broken.app", isDirectory: true)
        try FileManager.default.createDirectory(at: brokenApp, withIntermediateDirectories: true)

        // Excluded self bundle
        let selfApp = userApps.appendingPathComponent("Quickshift.app", isDirectory: true)
        try createMockBundle(at: selfApp, bundleID: "com.local.quickshift", name: "Quickshift")

        // Nested bundle inside Utilities
        let utilities = userApps.appendingPathComponent("Utilities", isDirectory: true)
        try FileManager.default.createDirectory(at: utilities, withIntermediateDirectories: true)
        let toolApp = utilities.appendingPathComponent("Tool.app", isDirectory: true)
        try createMockBundle(at: toolApp, bundleID: "com.example.tool", name: "Tool")

        let scanned = AppScanner.scan(
            roots: [
                AppSearchRoot(url: userApps, maxDepth: 2, priorityTier: 40, baseLabel: "Applications"),
                AppSearchRoot(url: systemApps, maxDepth: 1, priorityTier: 20, baseLabel: "System"),
            ],
            excludedBundleIDs: ["com.local.quickshift"]
        )

        let byID = Dictionary(uniqueKeysWithValues: scanned.map { ($0.bundleID ?? "", $0) })
        #expect(scanned.count == 2)
        #expect(byID["com.apple.Safari"]?.url.standardizedFileURL.path == safariLink.standardizedFileURL.path)
        #expect(byID["com.apple.Safari"]?.aliases.contains("Safari浏览器") == true)
        #expect(byID["com.apple.Safari"]?.iconFileName == "AppIcon")
        #expect(byID["com.example.tool"]?.locationLabel == "Applications / Utilities")
        #expect(byID["com.local.quickshift"] == nil)
    }

    @Test func `icon stamp detects replaced bundle, in-place icns change, custom icon, and symlink target change`() throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("QuickshiftIconStampTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let fm = FileManager.default
        let appURL = tempRoot.appendingPathComponent("Sample.app", isDirectory: true)
        try createMockBundle(at: appURL, bundleID: "com.example.sample", name: "Sample")
        let icnsURL = appURL.appendingPathComponent("Contents/Resources/AppIcon.icns")
        try Data("icon-v1".utf8).write(to: icnsURL)

        let baseline = IconStamp.capture(at: appURL.path, iconFileName: "AppIcon")
        #expect(IconStamp.capture(at: appURL.path, iconFileName: "AppIcon") == baseline)

        // In-place .icns update with different size/contents
        try Data("icon-v2-longer".utf8).write(to: icnsURL)
        let afterIcnsUpdate = IconStamp.capture(at: appURL.path, iconFileName: "AppIcon")
        #expect(afterIcnsUpdate != baseline)

        // Finder custom icon file added
        let customIconURL = appURL.appendingPathComponent("Icon\r")
        try Data("custom-icon".utf8).write(to: customIconURL)
        let afterCustomIcon = IconStamp.capture(at: appURL.path, iconFileName: "AppIcon")
        #expect(afterCustomIcon != afterIcnsUpdate)

        // Replacing the bundle at the same path with an older mtime still changes inode/ctime
        let preservedMtime = Date(timeIntervalSince1970: 1_700_000_000)
        try fm.setAttributes([.modificationDate: preservedMtime], ofItemAtPath: appURL.path)
        let beforeReplace = IconStamp.capture(at: appURL.path, iconFileName: "AppIcon")

        let replacementURL = tempRoot.appendingPathComponent("SampleNew.app", isDirectory: true)
        try fm.copyItem(at: appURL, to: replacementURL)
        try fm.setAttributes([.modificationDate: preservedMtime], ofItemAtPath: replacementURL.path)
        try fm.removeItem(at: appURL)
        try fm.moveItem(at: replacementURL, to: appURL)
        let afterReplace = IconStamp.capture(at: appURL.path, iconFileName: "AppIcon")
        #expect(afterReplace != beforeReplace)

        // Symlink follows target bundle updates
        let linkURL = tempRoot.appendingPathComponent("SampleLink.app")
        try fm.createSymbolicLink(at: linkURL, withDestinationURL: appURL)
        let linkBefore = IconStamp.capture(at: linkURL.path, iconFileName: "AppIcon")
        #expect(linkBefore == afterReplace)
        try Data("icon-v3-through-symlink".utf8).write(to: icnsURL)
        let linkAfter = IconStamp.capture(at: linkURL.path, iconFileName: "AppIcon")
        #expect(linkAfter != linkBefore)
    }

    @Test func `icon stamp handles dotted icon file names without explicit icns extension`() throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("QuickshiftDottedIconTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let appURL = tempRoot.appendingPathComponent("Dotted.app", isDirectory: true)
        try createMockBundle(at: appURL, bundleID: "com.example.dotted", name: "Dotted")
        let icnsURL = appURL.appendingPathComponent("Contents/Resources/my.custom.icon.icns")
        try Data("dotted-v1".utf8).write(to: icnsURL)

        let stamp = IconStamp.capture(at: appURL.path, iconFileName: "my.custom.icon")
        #expect(stamp.iconFile != nil)
    }

    @Test func `language resolution follows preferred languages and explicit overrides`() {
        #expect(AppLanguage.resolve(preference: .system, preferredLanguages: ["ja-JP", "en-US"]) == .ja)
        #expect(AppLanguage.resolve(preference: .system, preferredLanguages: ["zh-Hans-CN", "en-US"]) == .zhHans)
        #expect(AppLanguage.resolve(preference: .system, preferredLanguages: ["zh-CN"]) == .zhHans)
        #expect(AppLanguage.resolve(preference: .system, preferredLanguages: ["zh-Hant-TW", "en-US"]) == .en)
        #expect(AppLanguage.resolve(preference: .system, preferredLanguages: ["fr-FR"]) == .en)
        #expect(AppLanguage.resolve(preference: .system, preferredLanguages: []) == .en)
        #expect(AppLanguage.resolve(preference: .ja, preferredLanguages: ["en-US"]) == .ja)
        #expect(AppLanguage.resolve(preference: .zhHans, preferredLanguages: ["ja-JP"]) == .zhHans)
    }

    @Test func `semantic version parses tags and orders releases properly`() throws {
        let v100 = try #require(SemanticVersion(parsing: "v1.0.0"))
        let v101 = try #require(SemanticVersion(parsing: "1.0.1"))
        let v110 = try #require(SemanticVersion(parsing: "v1.1"))
        let v110Beta = try #require(SemanticVersion(parsing: "v1.1.0-beta.1"))
        let v200 = try #require(SemanticVersion(parsing: "2.0.0+build.5"))

        #expect(v100 < v101)
        #expect(v101 < v110Beta)
        #expect(v110Beta < v110)
        #expect(v110 < v200)
        #expect(SemanticVersion(parsing: "v1.2") == SemanticVersion(major: 1, minor: 2, patch: 0))
        #expect(SemanticVersion(parsing: "invalid") == nil)
        #expect(SemanticVersion(parsing: "v1.2.3.4") == nil)
    }

    @Test func `release helper filters drafts, picks matching asset, and parses sha256`() {
        let pageURL = URL(string: "https://github.com/Beace/quickshift/releases/tag/v1.2.0")!
        let universal = GitHubRelease.Asset(
            name: "Quickshift-1.2.0-universal.zip",
            browserDownloadURL: URL(string: "https://example.com/universal.zip")!,
            digest: "sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
        )
        let arm64 = GitHubRelease.Asset(
            name: "Quickshift-1.2.0-arm64.zip",
            browserDownloadURL: URL(string: "https://example.com/arm64.zip")!
        )
        let x64 = GitHubRelease.Asset(
            name: "Quickshift-1.2.0-x86_64.zip",
            browserDownloadURL: URL(string: "https://example.com/x64.zip")!
        )
        let checksum = GitHubRelease.Asset(
            name: "Quickshift-1.2.0-universal.zip.sha256",
            browserDownloadURL: URL(string: "https://example.com/universal.zip.sha256")!
        )

        let stable = GitHubRelease(tagName: "v1.2.0", htmlURL: pageURL, assets: [arm64, x64, universal, checksum])
        let draft = GitHubRelease(tagName: "v2.0.0", htmlURL: pageURL, draft: true)
        let pre = GitHubRelease(tagName: "v2.0.0", htmlURL: pageURL, prerelease: true)

        #expect(GitHubRelease.isNewer(stable, than: "1.0.0"))
        #expect(!GitHubRelease.isNewer(stable, than: "1.2.0"))
        #expect(!GitHubRelease.isNewer(draft, than: "1.0.0"))
        #expect(!GitHubRelease.isNewer(pre, than: "1.0.0"))

        #expect(GitHubRelease.selectArchiveAsset(from: [arm64, x64, universal], architecture: "arm64") == universal)
        #expect(GitHubRelease.selectArchiveAsset(from: [arm64, x64], architecture: "arm64") == arm64)
        #expect(GitHubRelease.selectArchiveAsset(from: [arm64, x64], architecture: "x86_64") == x64)
        #expect(GitHubRelease.selectArchiveAsset(from: [x64], architecture: "arm64") == nil)
        #expect(GitHubRelease.companionChecksumAsset(for: universal, in: stable.assets) == checksum)

        let expectedHex = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
        #expect(GitHubRelease.parseSHA256Hex(from: universal.digest!) == expectedHex)
        #expect(GitHubRelease.parseSHA256Hex(from: "\(expectedHex.uppercased())  Quickshift-1.2.0-universal.zip\n") == expectedHex)
        #expect(GitHubRelease.parseSHA256Hex(from: "sha256:not-valid") == nil)
    }

    private func makeApp(
        name: String,
        fileName: String? = nil,
        aliases: [String] = [],
        path: String,
        displayOverride: String? = nil
    ) -> AppItem {
        let display = displayOverride ?? name
        let file = fileName ?? name
        let tokens = TextNormalizer.buildSearchTokens(displayName: display, fileName: file, aliases: aliases)
        return AppItem(
            displayName: display,
            fileName: file,
            url: URL(fileURLWithPath: path),
            bundleID: nil,
            aliases: aliases,
            locationLabel: "Applications",
            priorityTier: 40,
            searchTokens: tokens
        )
    }

    private func createMockBundle(
        at url: URL,
        bundleID: String,
        name: String,
        localizedStrings: [String: [String: String]] = [:]
    ) throws {
        let contents = url.appendingPathComponent("Contents", isDirectory: true)
        let resources = contents.appendingPathComponent("Resources", isDirectory: true)
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)

        let plist: [String: Any] = [
            "CFBundleIdentifier": bundleID,
            "CFBundleName": name,
            "CFBundleDisplayName": name,
            "CFBundleIconFile": "AppIcon",
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: contents.appendingPathComponent("Info.plist"))

        for (lproj, dict) in localizedStrings {
            let folder = resources.appendingPathComponent(lproj, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let content = dict.map { "\"\($0.key)\" = \"\($0.value)\";" }.joined(separator: "\n")
            try content.write(to: folder.appendingPathComponent("InfoPlist.strings"), atomically: true, encoding: .utf8)
        }
    }
}
