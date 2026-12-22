import Foundation

public struct AppItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let displayName: String
    public let fileName: String
    public let url: URL
    public let bundleID: String?
    public let iconFileName: String?
    public let aliases: [String]
    public let locationLabel: String
    public let priorityTier: Int
    public let searchTokens: [SearchToken]

    public struct SearchToken: Hashable, Sendable {
        public let raw: String
        public let normalized: String
        public let compact: String
        public let acronym: String
        public let weight: Int

        public init(raw: String, normalized: String, compact: String, acronym: String, weight: Int) {
            self.raw = raw
            self.normalized = normalized
            self.compact = compact
            self.acronym = acronym
            self.weight = weight
        }
    }

    public init(
        displayName: String,
        fileName: String,
        url: URL,
        bundleID: String?,
        iconFileName: String? = nil,
        aliases: [String],
        locationLabel: String,
        priorityTier: Int,
        searchTokens: [SearchToken]
    ) {
        self.id = url.standardizedFileURL.path
        self.displayName = displayName
        self.fileName = fileName
        self.url = url
        self.bundleID = bundleID
        self.iconFileName = iconFileName
        self.aliases = aliases
        self.locationLabel = locationLabel
        self.priorityTier = priorityTier
        self.searchTokens = searchTokens
    }

    /// Short secondary label shown beside the app title only when it adds clarity.
    public func subtitle(hasDuplicateDisplayName: Bool) -> String? {
        if hasDuplicateDisplayName {
            if fileName.lowercased() != displayName.lowercased() {
                return "\(fileName) · \(locationLabel)"
            }
            return locationLabel
        }
        let lowerDisplay = displayName.lowercased()
        for alias in aliases {
            let trimmed = alias.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let lowerAlias = trimmed.lowercased()
            if lowerAlias != lowerDisplay && !lowerDisplay.contains(lowerAlias) {
                return trimmed
            }
        }
        return nil
    }
}

public struct AppMatch: Identifiable, Hashable, Sendable {
    public let item: AppItem
    public let score: Int

    public var id: String { item.id }

    public init(item: AppItem, score: Int) {
        self.item = item
        self.score = score
    }
}
