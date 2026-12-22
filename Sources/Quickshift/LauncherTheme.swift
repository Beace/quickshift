import AppKit
import SwiftUI

enum LauncherTheme: String, CaseIterable, Identifiable, Sendable {
    case z2x3 = "z2x3"
    case z1 = "z1"
    case z2 = "z2"
    case z3 = "z3"
    case z4 = "z4"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .z2x3: "WSBK 厂队融合 (Z2×Z3)"
        case .z1: "Z1 · 雪刃蓝 TFT 仪表"
        case .z2: "Z2 · 820RR-RS 熔岩红厂队"
        case .z3: "Z3 · WSBK 官方计时塔"
        case .z4: "Z4 · 500RR 极简双刃"
        }
    }

    var shortCode: String {
        switch self {
        case .z2x3: "Z2×Z3"
        case .z1: "Z1"
        case .z2: "Z2"
        case .z3: "Z3"
        case .z4: "Z4"
        }
    }

    var next: LauncherTheme {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .z2x3 }
        return all[(idx + 1) % all.count]
    }

    // MARK: - Geometry Metrics

    static let maxTopAreaHeight: CGFloat = 28
    static let maxDividerHeight: CGFloat = 1.5

    var topAreaHeight: CGFloat {
        switch self {
        case .z2x3, .z2: 3.5
        case .z1: 14
        case .z3: 28
        case .z4: 0
        }
    }

    var dividerHeight: CGFloat {
        switch self {
        case .z3: 1.5
        case .z1, .z2, .z2x3: 1.0
        case .z4: 0.5
        }
    }

    var cornerRadius: CGFloat {
        switch self {
        case .z2x3, .z2: 15
        case .z1: 18
        case .z3: 12
        case .z4: 22
        }
    }

    var rowCornerRadius: CGFloat {
        switch self {
        case .z3: 6
        case .z1, .z2, .z2x3, .z4: 10
        }
    }

    var usesPositionBadges: Bool {
        self == .z2x3 || self == .z3
    }

    var usesTrackNumberColumn: Bool {
        self == .z2
    }

    var showsFairingStripes: Bool {
        self == .z2x3 || self == .z2
    }

    var showsSectorBars: Bool {
        self == .z3
    }

    // MARK: - Colors & Material

    static let lavaRed = Color(red: 0.902, green: 0.118, blue: 0.165)      // #E61E2A
    static let lavaRedNS = NSColor(srgbRed: 0.902, green: 0.118, blue: 0.165, alpha: 1.0)
    static let bladeBlue = Color(red: 0.169, green: 0.565, blue: 1.0)      // #2B90FF
    static let bladeBlueNS = NSColor(srgbRed: 0.169, green: 0.565, blue: 1.0, alpha: 1.0)
    static let raceWhite = Color(red: 0.961, green: 0.965, blue: 0.973)    // #F5F6F8
    static let carbonInk = Color(red: 0.067, green: 0.075, blue: 0.094)    // #111318
    static let sectorPurple = Color(red: 0.659, green: 0.333, blue: 0.969) // #A855F7
    static let sectorGreen = Color(red: 0.133, green: 0.773, blue: 0.369)  // #22C55E
    static let shiftAmber = Color(red: 0.961, green: 0.620, blue: 0.043)   // #F59E0B
    static let bladeLightBlue = Color(red: 0.455, green: 0.725, blue: 1.0) // #74B9FF
    static let shearSlope: CGFloat = -0.26

    var accentColor: Color {
        switch self {
        case .z1, .z4: Self.bladeBlue
        case .z2x3, .z2, .z3: Self.lavaRed
        }
    }

    var cursorNSColor: NSColor {
        switch self {
        case .z1, .z4: Self.bladeBlueNS
        case .z2x3, .z2, .z3: Self.lavaRedNS
        }
    }

    var solidBaseDark: Color {
        switch self {
        case .z1: Color(red: 0.153, green: 0.184, blue: 0.231)       // #272F3B
        case .z2x3, .z2: Color(red: 0.155, green: 0.148, blue: 0.168) // #27262B
        case .z3: Color(red: 0.169, green: 0.184, blue: 0.220)       // #2B2F38
        case .z4: Color(red: 0.212, green: 0.235, blue: 0.275)       // #363C46
        }
    }

    /// Tuned tint color for NSGlassEffectView so every theme stands out clearly over dark apps.
    func glassTintColor(isDark: Bool) -> NSColor {
        if !isDark {
            return switch self {
            case .z1: NSColor(srgbRed: 0.92, green: 0.96, blue: 1.0, alpha: 0.20)
            case .z2x3, .z2: NSColor(srgbRed: 0.97, green: 0.95, blue: 0.96, alpha: 0.18)
            case .z3: NSColor(srgbRed: 0.94, green: 0.95, blue: 0.98, alpha: 0.20)
            case .z4: NSColor(srgbRed: 0.96, green: 0.97, blue: 0.99, alpha: 0.22)
            }
        }
        return switch self {
        case .z1: NSColor(srgbRed: 0.36, green: 0.52, blue: 0.72, alpha: 0.24)
        case .z2x3, .z2: NSColor(srgbRed: 0.42, green: 0.40, blue: 0.45, alpha: 0.22)
        case .z3: NSColor(srgbRed: 0.45, green: 0.48, blue: 0.56, alpha: 0.24)
        case .z4: NSColor(srgbRed: 0.64, green: 0.68, blue: 0.76, alpha: 0.26)
        }
    }

    func shadowOpacity(isDark: Bool) -> Float {
        isDark ? (self == .z4 ? 0.52 : 0.58) : 0.18
    }

    func borderGradientStops(isDark: Bool, increasedContrast: Bool) -> [Gradient.Stop] {
        if !isDark {
            return [
                .init(color: Color.white.opacity(0.86), location: 0.0),
                .init(color: Color.black.opacity(0.14), location: 0.5),
                .init(color: Color.black.opacity(0.18), location: 1.0),
            ]
        }
        let topAlpha: Double = increasedContrast ? 0.70 : 0.40
        return switch self {
        case .z1:
            [
                .init(color: Color(red: 0.43, green: 0.73, blue: 1.0).opacity(increasedContrast ? 0.75 : 0.44), location: 0.0),
                .init(color: Color.white.opacity(0.22), location: 0.45),
                .init(color: Color(red: 0.43, green: 0.73, blue: 1.0).opacity(0.18), location: 1.0),
            ]
        case .z2x3, .z2:
            [
                .init(color: Color.white.opacity(topAlpha), location: 0.0),
                .init(color: Color.white.opacity(0.20), location: 0.38),
                .init(color: Color.white.opacity(0.14), location: 1.0),
            ]
        case .z3:
            [
                .init(color: Color.white.opacity(topAlpha), location: 0.0),
                .init(color: Color.white.opacity(0.22), location: 0.5),
                .init(color: Color.white.opacity(0.16), location: 1.0),
            ]
        case .z4:
            [
                .init(color: Color.white.opacity(increasedContrast ? 0.75 : 0.46), location: 0.0),
                .init(color: Color.white.opacity(0.26), location: 0.42),
                .init(color: Color.white.opacity(0.18), location: 1.0),
            ]
        }
    }

    // MARK: - Cached Repeating Textures (Zero Redraw Overhead)

    /// 16x16 carbon fiber micro-weave texture for Z2 / Z2xZ3.
    static let carbonTileImage: NSImage = {
        let size = NSSize(width: 16, height: 16)
        return NSImage(size: size, flipped: false) { _ in
            NSColor.clear.setFill()
            NSRect(origin: .zero, size: size).fill()

            NSColor(white: 1.0, alpha: 0.032).setFill()
            NSRect(x: 0, y: 0, width: 8, height: 8).fill()
            NSRect(x: 8, y: 8, width: 8, height: 8).fill()

            NSColor(white: 0.0, alpha: 0.16).setFill()
            NSRect(x: 8, y: 0, width: 8, height: 8).fill()
            NSRect(x: 0, y: 8, width: 8, height: 8).fill()

            NSColor(white: 1.0, alpha: 0.025).setFill()
            NSRect(x: 0, y: 3, width: 8, height: 2).fill()
            NSRect(x: 8, y: 11, width: 8, height: 2).fill()
            return true
        }
    }()

    /// 8x4 fine horizontal brushed titanium grain for Z4 (and subtle TFT scanline for Z3).
    static let brushedTileImage: NSImage = {
        let size = NSSize(width: 8, height: 4)
        return NSImage(size: size, flipped: false) { _ in
            NSColor.clear.setFill()
            NSRect(origin: .zero, size: size).fill()

            NSColor(white: 1.0, alpha: 0.026).setFill()
            NSRect(x: 0, y: 0, width: 8, height: 1).fill()

            NSColor(white: 0.0, alpha: 0.035).setFill()
            NSRect(x: 0, y: 2, width: 8, height: 1).fill()
            return true
        }
    }()
}
