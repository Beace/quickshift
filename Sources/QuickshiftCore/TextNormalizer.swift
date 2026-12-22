import Foundation

public enum TextNormalizer {
    public static func normalize(_ text: String) -> String {
        text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }

    public static func compact(_ text: String) -> String {
        let folded = normalize(text)
        return String(folded.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) })
    }

    public static func containsHan(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF:
                true
            default:
                false
            }
        }
    }

    /// Converts Chinese text into lowercased space-separated Pinyin syllables and initials.
    /// Returns nil when the input has no Han characters or conversion fails.
    public static func pinyin(for text: String) -> (full: String, initials: String)? {
        guard containsHan(text) else { return nil }
        let mutable = NSMutableString(string: text) as CFMutableString
        guard CFStringTransform(mutable, nil, kCFStringTransformToLatin, false) else {
            return nil
        }
        CFStringTransform(mutable, nil, kCFStringTransformStripDiacritics, false)
        let latin = (mutable as String)
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))

        let words = latin
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
            .filter { !$0.isEmpty }
        guard !words.isEmpty else { return nil }

        let full = words.joined()
        let initials = words.compactMap { $0.first.map(String.init) }.joined()
        return (full: full, initials: initials)
    }

    /// Extracts an acronym from word boundaries and camelCase/PascalCase transitions.
    /// Example: "Visual Studio Code" -> "vsc", "QuickTime Player" -> "qtp".
    public static func acronym(for text: String) -> String {
        let chars = Array(text)
        var result: [Character] = []
        var previous: Character?

        for char in chars {
            guard char.isLetter || char.isNumber else {
                previous = char
                continue
            }
            if let prev = previous {
                let startsWord = !prev.isLetter && !prev.isNumber
                let camelBoundary = prev.isLowercase && char.isUppercase
                let digitToLetter = prev.isNumber && char.isLetter
                let letterToDigit = prev.isLetter && char.isNumber
                if startsWord || camelBoundary || digitToLetter || letterToDigit {
                    result.append(char)
                }
            } else {
                result.append(char)
            }
            previous = char
        }

        return String(result).lowercased()
    }

    /// Builds normalized search tokens including aliases, English/localized forms,
    /// acronyms, full Pinyin, and Pinyin initials.
    public static func buildSearchTokens(
        displayName: String,
        fileName: String,
        aliases: [String]
    ) -> [AppItem.SearchToken] {
        var tokens: [AppItem.SearchToken] = []
        var seen = Set<String>()

        func append(raw: String, weight: Int) {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            let normalized = normalize(trimmed)
            guard !normalized.isEmpty else { return }
            let compactValue = compact(normalized)
            let key = "\(normalized)|\(compactValue)"
            guard !seen.contains(key) else { return }
            seen.insert(key)

            let acr = acronym(for: trimmed)
            tokens.append(
                AppItem.SearchToken(
                    raw: trimmed,
                    normalized: normalized,
                    compact: compactValue,
                    acronym: acr,
                    weight: weight
                )
            )

            if let py = pinyin(for: trimmed) {
                let fullKey = "py|\(py.full)"
                if !seen.contains(fullKey) {
                    seen.insert(fullKey)
                    tokens.append(
                        AppItem.SearchToken(
                            raw: trimmed,
                            normalized: py.full,
                            compact: py.full,
                            acronym: py.initials,
                            weight: max(0, weight - 10)
                        )
                    )
                }
                if !py.initials.isEmpty {
                    let initKey = "pyi|\(py.initials)"
                    if !seen.contains(initKey) {
                        seen.insert(initKey)
                        tokens.append(
                            AppItem.SearchToken(
                                raw: trimmed,
                                normalized: py.initials,
                                compact: py.initials,
                                acronym: py.initials,
                                weight: max(0, weight - 15)
                            )
                        )
                    }
                }
            }
        }

        append(raw: displayName, weight: 100)
        append(raw: fileName, weight: 95)
        for alias in aliases {
            append(raw: alias, weight: 85)
        }
        return tokens
    }
}
