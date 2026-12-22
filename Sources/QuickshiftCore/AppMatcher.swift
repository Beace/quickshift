import Foundation

public struct UsageRecord: Codable, Hashable, Sendable {
    public var launchCount: Int
    public var lastLaunchedAt: Date

    public init(launchCount: Int, lastLaunchedAt: Date) {
        self.launchCount = launchCount
        self.lastLaunchedAt = lastLaunchedAt
    }

    public func frecencyScore(now: Date = .now) -> Int {
        let ageHours = max(0, now.timeIntervalSince(lastLaunchedAt) / 3600)
        let recencyMultiplier: Double = if ageHours < 1 {
            4.0
        } else if ageHours < 24 {
            2.5
        } else if ageHours < 24 * 7 {
            1.5
        } else if ageHours < 24 * 30 {
            1.0
        } else {
            0.5
        }
        let cappedCount = Double(min(launchCount, 40))
        return Int((cappedCount * recencyMultiplier * 10).rounded())
    }
}

public enum AppMatcher {
    public static func match(
        query rawQuery: String,
        apps: [AppItem],
        usage: [String: UsageRecord] = [:],
        now: Date = .now,
        emptyQueryLimit: Int = 8
    ) -> [AppMatch] {
        let query = TextNormalizer.normalize(rawQuery)
        let compactQuery = TextNormalizer.compact(query)

        if query.isEmpty {
            return apps
                .compactMap { app -> AppMatch? in
                    guard let record = usage[app.id], record.launchCount > 0 else {
                        return nil
                    }
                    return AppMatch(item: app, score: record.frecencyScore(now: now) + app.priorityTier)
                }
                .sorted(by: compareMatches)
                .prefix(emptyQueryLimit)
                .map { $0 }
        }

        var results: [AppMatch] = []
        results.reserveCapacity(min(apps.count, 32))

        for app in apps {
            guard let baseScore = bestTokenScore(query: query, compactQuery: compactQuery, app: app) else {
                continue
            }
            let usageBonus = usage[app.id]?.frecencyScore(now: now) ?? 0
            // Keep exact/prefix matches ahead of weaker matches; frecency breaks close ties cleanly.
            let finalScore = baseScore + min(usageBonus, 450) + app.priorityTier
            results.append(AppMatch(item: app, score: finalScore))
        }

        results.sort(by: compareMatches)
        return results
    }

    private static func compareMatches(_ lhs: AppMatch, _ rhs: AppMatch) -> Bool {
        if lhs.score != rhs.score {
            return lhs.score > rhs.score
        }
        if lhs.item.displayName.count != rhs.item.displayName.count {
            return lhs.item.displayName.count < rhs.item.displayName.count
        }
        let cmp = lhs.item.displayName.localizedCaseInsensitiveCompare(rhs.item.displayName)
        if cmp != .orderedSame {
            return cmp == .orderedAscending
        }
        return lhs.item.id < rhs.item.id
    }

    private static func bestTokenScore(query: String, compactQuery: String, app: AppItem) -> Int? {
        var best: Int?

        for token in app.searchTokens {
            guard let rawScore = score(query: query, compactQuery: compactQuery, token: token) else {
                continue
            }
            let weighted = rawScore + token.weight
            if let current = best {
                if weighted > current {
                    best = weighted
                }
            } else {
                best = weighted
            }
        }

        return best
    }

    private static func score(query: String, compactQuery: String, token: AppItem.SearchToken) -> Int? {
        let target = token.normalized
        let compactTarget = token.compact
        let lengthPenalty = min(target.count, 60)

        // 1. Exact match
        if target == query || (!compactQuery.isEmpty && compactTarget == compactQuery) {
            return 10_000 - lengthPenalty
        }

        // 2. Exact acronym / Pinyin initials match (e.g. "vsc", "wx", "db")
        if !compactQuery.isEmpty && !token.acronym.isEmpty && token.acronym == compactQuery {
            return 8_800 - lengthPenalty
        }

        // 3. Prefix match on normalized or compact target
        if target.hasPrefix(query) {
            return 8_200 - lengthPenalty
        }
        if !compactQuery.isEmpty && compactTarget.hasPrefix(compactQuery) {
            return 7_900 - lengthPenalty
        }

        // 4. Acronym / Pinyin initials prefix (e.g. "db" -> "dbgzllq")
        if !compactQuery.isEmpty && compactQuery.count >= 2 && token.acronym.hasPrefix(compactQuery) {
            return 7_200 - lengthPenalty
        }

        // 5. Word boundary prefix match (e.g. "code" -> "visual studio code")
        if let boundaryRange = wordBoundaryPrefixRange(query: query, in: target) {
            let offset = target.distance(from: target.startIndex, to: boundaryRange.lowerBound)
            return 6_800 - min(offset * 4, 200) - lengthPenalty
        }

        // 6. Contiguous substring match
        if let range = target.range(of: query) {
            let offset = target.distance(from: target.startIndex, to: range.lowerBound)
            return 5_400 - min(offset * 5, 250) - lengthPenalty
        }
        if !compactQuery.isEmpty && compactQuery.count >= 2, let range = compactTarget.range(of: compactQuery) {
            let offset = compactTarget.distance(from: compactTarget.startIndex, to: range.lowerBound)
            return 5_100 - min(offset * 5, 250) - lengthPenalty
        }

        // 7. Ordered fuzzy subsequence match on characters (skip single-char fuzzy noise)
        guard compactQuery.count >= 2 else { return nil }
        if let fuzzyScore = subsequenceScore(query: compactQuery, in: token.raw) {
            return 3_000 + fuzzyScore - lengthPenalty
        }

        return nil
    }

    private static func wordBoundaryPrefixRange(query: String, in target: String) -> Range<String.Index>? {
        var searchStart = target.startIndex
        while searchStart < target.endIndex,
              let range = target.range(of: query, range: searchStart..<target.endIndex) {
            if range.lowerBound == target.startIndex {
                return range
            }
            let prevIndex = target.index(before: range.lowerBound)
            let prev = target[prevIndex]
            if !prev.isLetter && !prev.isNumber {
                return range
            }
            searchStart = target.index(after: range.lowerBound)
        }
        return nil
    }

    private static func subsequenceScore(query: String, in rawTarget: String) -> Int? {
        let queryChars = Array(query)
        let rawChars = Array(rawTarget)
        let foldedChars = Array(TextNormalizer.normalize(rawTarget))
        let targetChars = foldedChars.count == rawChars.count ? foldedChars : Array(rawTarget.lowercased())

        var qIndex = 0
        var lastMatchIndex: Int?
        var bonus = 0
        var consecutive = 0

        for tIndex in targetChars.indices {
            guard qIndex < queryChars.count else { break }
            if targetChars[tIndex] == queryChars[qIndex] {
                if let last = lastMatchIndex, last + 1 == tIndex {
                    consecutive += 1
                    bonus += 120 + consecutive * 25
                } else {
                    consecutive = 0
                    if let last = lastMatchIndex {
                        let gap = tIndex - last - 1
                        bonus -= min(gap * 12, 160)
                    } else {
                        bonus -= min(tIndex * 8, 120)
                    }
                }

                if tIndex == 0 {
                    bonus += 90
                } else {
                    let prevRaw = tIndex < rawChars.count ? rawChars[tIndex - 1] : targetChars[tIndex - 1]
                    let currRaw = tIndex < rawChars.count ? rawChars[tIndex] : targetChars[tIndex]
                    if !prevRaw.isLetter && !prevRaw.isNumber {
                        bonus += 100
                    } else if prevRaw.isLowercase && currRaw.isUppercase {
                        bonus += 85
                    }
                }

                lastMatchIndex = tIndex
                qIndex += 1
            }
        }

        guard qIndex == queryChars.count else { return nil }
        return bonus
    }
}
