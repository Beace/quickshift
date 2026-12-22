import Foundation

public struct SemanticVersion: Comparable, Hashable, Sendable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int
    public let prerelease: [String]

    public init(major: Int, minor: Int = 0, patch: Int = 0, prerelease: [String] = []) {
        self.major = major
        self.minor = minor
        self.patch = patch
        self.prerelease = prerelease
    }

    public init?(parsing raw: String) {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("v") || trimmed.hasPrefix("V") {
            trimmed.removeFirst()
        }
        if let plusIndex = trimmed.firstIndex(of: "+") {
            trimmed = String(trimmed[..<plusIndex])
        }
        guard !trimmed.isEmpty else { return nil }

        let coreAndPre = trimmed.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let coreParts = coreAndPre[0].split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(coreParts.count) else { return nil }

        var numbers: [Int] = []
        for part in coreParts {
            guard !part.isEmpty, part.allSatisfy(\.isNumber), let value = Int(part) else {
                return nil
            }
            numbers.append(value)
        }

        let preParts: [String]
        if coreAndPre.count == 2 {
            let rawPre = coreAndPre[1]
            let split = rawPre.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            guard !split.isEmpty, split.allSatisfy({ !$0.isEmpty }) else { return nil }
            preParts = split
        } else {
            preParts = []
        }

        self.major = numbers[0]
        self.minor = numbers.count > 1 ? numbers[1] : 0
        self.patch = numbers.count > 2 ? numbers[2] : 0
        self.prerelease = preParts
    }

    public var description: String {
        let core = "\(major).\(minor).\(patch)"
        return prerelease.isEmpty ? core : "\(core)-\(prerelease.joined(separator: "."))"
    }

    public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }

        if lhs.prerelease.isEmpty && rhs.prerelease.isEmpty { return false }
        if lhs.prerelease.isEmpty { return false }
        if rhs.prerelease.isEmpty { return true }

        for (l, r) in zip(lhs.prerelease, rhs.prerelease) {
            if l == r { continue }
            let lNum = Int(l)
            let rNum = Int(r)
            switch (lNum, rNum) {
            case let (a?, b?): return a < b
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return l < r
            }
        }
        return lhs.prerelease.count < rhs.prerelease.count
    }
}

public struct GitHubRelease: Decodable, Equatable, Sendable {
    public struct Asset: Decodable, Equatable, Sendable {
        public let name: String
        public let browserDownloadURL: URL
        public let size: Int64
        public let digest: String?

        public init(name: String, browserDownloadURL: URL, size: Int64 = 0, digest: String? = nil) {
            self.name = name
            self.browserDownloadURL = browserDownloadURL
            self.size = size
            self.digest = digest
        }

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
            case size
            case digest
        }
    }

    public let tagName: String
    public let name: String?
    public let body: String?
    public let htmlURL: URL
    public let draft: Bool
    public let prerelease: Bool
    public let publishedAt: String?
    public let assets: [Asset]

    public init(
        tagName: String,
        name: String? = nil,
        body: String? = nil,
        htmlURL: URL,
        draft: Bool = false,
        prerelease: Bool = false,
        publishedAt: String? = nil,
        assets: [Asset] = []
    ) {
        self.tagName = tagName
        self.name = name
        self.body = body
        self.htmlURL = htmlURL
        self.draft = draft
        self.prerelease = prerelease
        self.publishedAt = publishedAt
        self.assets = assets
    }

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case body
        case htmlURL = "html_url"
        case draft
        case prerelease
        case publishedAt = "published_at"
        case assets
    }

    public static func currentArchitecture() -> String {
        #if arch(arm64)
        "arm64"
        #elseif arch(x86_64)
        "x86_64"
        #else
        "unknown"
        #endif
    }

    public static func isNewer(_ release: GitHubRelease, than currentVersion: String) -> Bool {
        guard !release.draft, !release.prerelease else { return false }
        guard let latest = SemanticVersion(parsing: release.tagName),
              let current = SemanticVersion(parsing: currentVersion)
        else {
            return false
        }
        return latest > current
    }

    public static func selectArchiveAsset(
        from assets: [Asset],
        architecture: String = currentArchitecture()
    ) -> Asset? {
        let zipAssets = assets.filter { asset in
            let lower = asset.name.lowercased()
            return lower.hasSuffix(".zip") && lower.contains("quickshift")
        }
        guard !zipAssets.isEmpty else { return nil }

        let archLower = architecture.lowercased()
        let otherArch = archLower == "arm64" ? "x86_64" : "arm64"

        if let universal = zipAssets.first(where: { $0.name.lowercased().contains("universal") }) {
            return universal
        }
        if let exactArch = zipAssets.first(where: { $0.name.lowercased().contains(archLower) }) {
            return exactArch
        }
        // Prefer an untagged zip (e.g. Quickshift-1.0.0.zip) over the opposite architecture's zip.
        if let neutral = zipAssets.first(where: { !$0.name.lowercased().contains(otherArch) }) {
            return neutral
        }
        return nil
    }

    public static func companionChecksumAsset(for archive: Asset, in assets: [Asset]) -> Asset? {
        let expected = "\(archive.name).sha256".lowercased()
        return assets.first { $0.name.lowercased() == expected }
    }

    public static func parseSHA256Hex(from text: String) -> String? {
        var trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasPrefix("sha256:") {
            trimmed = String(trimmed.dropFirst(7)).trimmingCharacters(in: .whitespaces)
        }
        let candidate = trimmed.split(whereSeparator: { $0.isWhitespace }).first.map(String.init) ?? trimmed
        guard candidate.count == 64 else { return nil }
        let isHex = candidate.unicodeScalars.allSatisfy { scalar in
            (48...57).contains(scalar.value)
                || (65...70).contains(scalar.value)
                || (97...102).contains(scalar.value)
        }
        return isHex ? candidate.lowercased() : nil
    }
}
