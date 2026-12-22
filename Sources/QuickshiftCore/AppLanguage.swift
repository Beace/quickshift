import Foundation

public enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case en = "en"
    case zhHans = "zh-Hans"
    case ja = "ja"

    public var id: String { rawValue }

    /// The concrete languages supported by the UI.
    public static let concreteCases: [AppLanguage] = [.en, .zhHans, .ja]

    public var nativeDisplayName: String? {
        switch self {
        case .system: nil
        case .en: "English"
        case .zhHans: "简体中文"
        case .ja: "日本語"
        }
    }

    public var localeIdentifier: String? {
        switch self {
        case .system: nil
        case .en: "en"
        case .zhHans: "zh-Hans"
        case .ja: "ja"
        }
    }

    /// Resolves `.system` against ordered BCP-47 preferred language tags.
    public static func resolve(
        preference: AppLanguage,
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> AppLanguage {
        if preference != .system {
            return preference
        }
        for rawTag in preferredLanguages {
            let tag = rawTag.lowercased()
            if tag == "ja" || tag.hasPrefix("ja-") || tag.hasPrefix("ja_") {
                return .ja
            }
            if tag == "zh" || tag.hasPrefix("zh-") || tag.hasPrefix("zh_") {
                if tag.contains("hant") || tag.contains("tw") || tag.contains("hk") || tag.contains("mo") {
                    continue
                }
                return .zhHans
            }
            if tag == "en" || tag.hasPrefix("en-") || tag.hasPrefix("en_") {
                return .en
            }
        }
        return .en
    }
}
