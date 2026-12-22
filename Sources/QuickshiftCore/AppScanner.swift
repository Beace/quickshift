import Foundation

public struct AppSearchRoot: Hashable, Sendable {
    public let url: URL
    public let maxDepth: Int
    public let priorityTier: Int
    public let baseLabel: String

    public init(url: URL, maxDepth: Int, priorityTier: Int, baseLabel: String) {
        self.url = url
        self.maxDepth = maxDepth
        self.priorityTier = priorityTier
        self.baseLabel = baseLabel
    }

    public static func defaultRoots(homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) -> [AppSearchRoot] {
        [
            AppSearchRoot(
                url: URL(fileURLWithPath: "/Applications", isDirectory: true),
                maxDepth: 2,
                priorityTier: 40,
                baseLabel: "Applications"
            ),
            AppSearchRoot(
                url: homeDirectory.appendingPathComponent("Applications", isDirectory: true),
                maxDepth: 3,
                priorityTier: 35,
                baseLabel: "~/Applications"
            ),
            AppSearchRoot(
                url: URL(fileURLWithPath: "/System/Applications", isDirectory: true),
                maxDepth: 2,
                priorityTier: 25,
                baseLabel: "System"
            ),
            AppSearchRoot(
                url: URL(fileURLWithPath: "/System/Volumes/Preboot/Cryptexes/App/System/Applications", isDirectory: true),
                maxDepth: 2,
                priorityTier: 20,
                baseLabel: "System"
            ),
            AppSearchRoot(
                url: URL(fileURLWithPath: "/System/Library/CoreServices/Applications", isDirectory: true),
                maxDepth: 1,
                priorityTier: 10,
                baseLabel: "CoreServices"
            ),
            AppSearchRoot(
                url: URL(fileURLWithPath: "/System/Library/CoreServices", isDirectory: true),
                maxDepth: 0,
                priorityTier: 15,
                baseLabel: "CoreServices"
            ),
        ]
    }
}

public enum AppScanner {
    private static let localizationFolders = [
        "en.lproj",
        "Base.lproj",
        "zh-Hans.lproj",
        "zh_CN.lproj",
        "zh-Hant.lproj",
        "ja.lproj",
    ]

    /// Directly scans standard macOS application directories without using Spotlight metadata indexes.
    public static func scan(
        roots: [AppSearchRoot] = AppSearchRoot.defaultRoots(),
        excludedBundleIDs: Set<String> = []
    ) -> [AppItem] {
        let fileManager = FileManager.default
        var candidatesByCanonicalPath: [String: (item: AppItem, pathScore: Int)] = [:]

        for root in roots {
            let rootURL = root.url.standardizedFileURL
            guard fileManager.fileExists(atPath: rootURL.path) else { continue }
            var visited: [URL] = []
            collectAppBundles(
                in: rootURL,
                depth: 0,
                maxDepth: root.maxDepth,
                fileManager: fileManager,
                into: &visited
            )

            for appURL in visited {
                guard let resolvedInfo = validResolvedBundleURL(for: appURL, fileManager: fileManager) else {
                    continue
                }
                let resolved = resolvedInfo.url
                let canonicalPath = resolved.standardizedFileURL.path
                let info = readBundleMetadata(
                    at: resolved,
                    displayURL: appURL,
                    isAliasFile: resolvedInfo.isAliasFile,
                    fileManager: fileManager
                )

                if let bundleID = info.bundleID, excludedBundleIDs.contains(bundleID) {
                    continue
                }

                let locationLabel = makeLocationLabel(for: appURL, root: root)
                let tokens = TextNormalizer.buildSearchTokens(
                    displayName: info.displayName,
                    fileName: info.fileName,
                    aliases: info.aliases
                )

                // Use the resolved bundle URL for Finder Alias files so icon loading & launch are reliable.
                // Keep symlink paths (e.g. /Applications/Safari.app) intact for cleaner display.
                let launchURL = resolvedInfo.isAliasFile ? resolved : URL(fileURLWithPath: appURL.path, isDirectory: true)

                let item = AppItem(
                    displayName: info.displayName,
                    fileName: info.fileName,
                    url: launchURL,
                    bundleID: info.bundleID,
                    iconFileName: info.iconFileName,
                    aliases: info.aliases,
                    locationLabel: locationLabel,
                    priorityTier: root.priorityTier,
                    searchTokens: tokens
                )

                // Prefer user-facing symlink paths like /Applications/Safari.app over Cryptex paths.
                let pathScore = root.priorityTier * 1_000 - appURL.path.count
                if let existing = candidatesByCanonicalPath[canonicalPath] {
                    if pathScore > existing.pathScore {
                        candidatesByCanonicalPath[canonicalPath] = (item, pathScore)
                    }
                } else {
                    candidatesByCanonicalPath[canonicalPath] = (item, pathScore)
                }
            }
        }

        return candidatesByCanonicalPath.values
            .map(\.item)
            .sorted { lhs, rhs in
                let cmp = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
                if cmp != .orderedSame {
                    return cmp == .orderedAscending
                }
                return lhs.id < rhs.id
            }
    }

    private static func collectAppBundles(
        in directory: URL,
        depth: Int,
        maxDepth: Int,
        fileManager: FileManager,
        into results: inout [URL]
    ) {
        guard let children = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }

        for child in children {
            let ext = child.pathExtension.lowercased()
            if ext == "app" {
                // Only include Finder.app directly from /System/Library/CoreServices (maxDepth == 0),
                // avoiding dozens of internal system helper agents in CoreServices.
                if directory.path == "/System/Library/CoreServices" && child.lastPathComponent != "Finder.app" {
                    continue
                }
                results.append(child)
                continue
            }

            guard depth < maxDepth else { continue }
            guard let values = try? child.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
                  values.isDirectory == true,
                  values.isSymbolicLink != true
            else {
                continue
            }

            // Do not descend into other macOS bundles such as .framework, .plugin, .prefPane, .appex.
            if !ext.isEmpty && ext != "localized" {
                continue
            }

            collectAppBundles(
                in: child,
                depth: depth + 1,
                maxDepth: maxDepth,
                fileManager: fileManager,
                into: &results
            )
        }
    }

    private static func validResolvedBundleURL(
        for url: URL,
        fileManager: FileManager
    ) -> (url: URL, isAliasFile: Bool)? {
        var isAlias = false
        let candidate: URL
        if let values = try? url.resourceValues(forKeys: [.isAliasFileKey, .isSymbolicLinkKey]),
           values.isAliasFile == true,
           values.isSymbolicLink != true,
           let target = try? URL(resolvingAliasFileAt: url, options: [.withoutUI, .withoutMounting]) {
            candidate = target
            isAlias = true
        } else {
            candidate = url
        }

        let resolved = candidate.resolvingSymlinksInPath()
        var isDir: ObjCBool = false
        guard fileManager.fileExists(atPath: resolved.path, isDirectory: &isDir), isDir.boolValue else {
            return nil
        }

        let macOSInfoPlist = resolved.appendingPathComponent("Contents/Info.plist")
        let iosStyleInfoPlist = resolved.appendingPathComponent("Info.plist")
        let wrappedInfoPlist = resolved.appendingPathComponent("WrappedBundle/Info.plist")

        if fileManager.fileExists(atPath: macOSInfoPlist.path)
            || fileManager.fileExists(atPath: iosStyleInfoPlist.path)
            || fileManager.fileExists(atPath: wrappedInfoPlist.path) {
            return (url: resolved, isAliasFile: isAlias)
        }
        return nil
    }

    private struct BundleMetadata {
        let displayName: String
        let fileName: String
        let bundleID: String?
        let iconFileName: String?
        let aliases: [String]
    }

    private static func readBundleMetadata(
        at resolvedURL: URL,
        displayURL: URL,
        isAliasFile: Bool,
        fileManager: FileManager
    ) -> BundleMetadata {
        let fileName = displayURL.deletingPathExtension().lastPathComponent
        let infoPlistURL = [
            resolvedURL.appendingPathComponent("Contents/Info.plist"),
            resolvedURL.appendingPathComponent("WrappedBundle/Info.plist"),
            resolvedURL.appendingPathComponent("Info.plist"),
        ].first { fileManager.fileExists(atPath: $0.path) }

        let infoDict: [String: Any] = if let infoPlistURL,
                                         let data = try? Data(contentsOf: infoPlistURL),
                                         let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] {
            plist
        } else {
            [:]
        }

        let bundleID = (infoDict["CFBundleIdentifier"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let bundleDisplayName = (infoDict["CFBundleDisplayName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let bundleName = (infoDict["CFBundleName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let iconFileName = nonEmpty(infoDict["CFBundleIconFile"] as? String)

        let rawSystemDisplayName = fileManager.displayName(atPath: displayURL.path)
        let systemDisplayName = rawSystemDisplayName.hasSuffix(".app")
            ? String(rawSystemDisplayName.dropLast(4))
            : rawSystemDisplayName

        let primaryName: String = if isAliasFile {
            nonEmpty(fileName) ?? nonEmpty(systemDisplayName) ?? nonEmpty(bundleDisplayName) ?? fileName
        } else {
            nonEmpty(systemDisplayName)
                ?? nonEmpty(bundleDisplayName)
                ?? nonEmpty(bundleName)
                ?? fileName
        }

        var aliasSet = Set<String>()
        var aliases: [String] = []
        func addAlias(_ value: String?) {
            guard let trimmed = nonEmpty(value) else { return }
            let key = trimmed.lowercased()
            guard key != primaryName.lowercased(), !aliasSet.contains(key) else { return }
            aliasSet.insert(key)
            aliases.append(trimmed)
        }

        addAlias(fileName)
        if isAliasFile {
            addAlias(resolvedURL.deletingPathExtension().lastPathComponent)
        }
        addAlias(bundleDisplayName)
        addAlias(bundleName)

        let resourcesURL = resolvedURL.appendingPathComponent("Contents/Resources", isDirectory: true)
        if fileManager.fileExists(atPath: resourcesURL.path) {
            for folder in localizationFolders {
                let stringsURL = resourcesURL
                    .appendingPathComponent(folder, isDirectory: true)
                    .appendingPathComponent("InfoPlist.strings")
                guard fileManager.fileExists(atPath: stringsURL.path),
                      let dict = readStringsDictionary(at: stringsURL)
                else {
                    continue
                }
                addAlias(dict["CFBundleDisplayName"])
                addAlias(dict["CFBundleName"])
            }
        }

        return BundleMetadata(
            displayName: primaryName,
            fileName: fileName,
            bundleID: nonEmpty(bundleID),
            iconFileName: iconFileName,
            aliases: aliases
        )
    }

    private static func readStringsDictionary(at url: URL) -> [String: String]? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let dict = try? PropertyListSerialization.propertyList(
            from: data,
            options: [],
            format: nil
        ) as? [String: String] {
            return dict
        }
        if let dict = NSDictionary(contentsOf: url) as? [String: String] {
            return dict
        }
        return nil
    }

    private static func makeLocationLabel(for appURL: URL, root: AppSearchRoot) -> String {
        let parent = appURL.deletingLastPathComponent()
        if parent.standardizedFileURL.path == root.url.standardizedFileURL.path {
            return root.baseLabel
        }
        let folderName = parent.lastPathComponent
            .replacingOccurrences(of: ".localized", with: "")
        return "\(root.baseLabel) / \(folderName)"
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
