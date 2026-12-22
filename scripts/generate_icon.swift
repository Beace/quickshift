import AppKit
import Foundation

guard CommandLine.arguments.count == 2 else {
    fputs("Usage: swift generate_icon.swift <output.icns>\n", stderr)
    exit(1)
}

let outputICNS = URL(fileURLWithPath: CommandLine.arguments[1])
let tempIconset = FileManager.default.temporaryDirectory
    .appendingPathComponent("Quickshift-\(UUID().uuidString).iconset", isDirectory: true)
try FileManager.default.createDirectory(at: tempIconset, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: tempIconset) }

func renderIcon(size: Int) -> Data {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!

    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    cg.clear(CGRect(x: 0, y: 0, width: s, height: s))

    let inset = s * 0.1
    let bodyRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = bodyRect.width * 0.225
    let bodyPath = CGPath(roundedRect: bodyRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Soft drop shadow
    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -s * 0.02),
        blur: s * 0.05,
        color: NSColor(white: 0, alpha: 0.28).cgColor
    )
    cg.addPath(bodyPath)
    cg.setFillColor(NSColor(srgbRed: 0.09, green: 0.10, blue: 0.13, alpha: 1).cgColor)
    cg.fillPath()
    cg.restoreGState()

    // Gradient body
    cg.saveGState()
    cg.addPath(bodyPath)
    cg.clip()
    let bgGradient = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [
            NSColor(srgbRed: 0.20, green: 0.24, blue: 0.34, alpha: 1).cgColor,
            NSColor(srgbRed: 0.08, green: 0.09, blue: 0.13, alpha: 1).cgColor,
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    cg.drawLinearGradient(
        bgGradient,
        start: CGPoint(x: s * 0.5, y: bodyRect.maxY),
        end: CGPoint(x: s * 0.5, y: bodyRect.minY),
        options: []
    )

    // Subtle cool glow
    let glow = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [
            NSColor(srgbRed: 0.30, green: 0.58, blue: 1.0, alpha: 0.32).cgColor,
            NSColor(srgbRed: 0.30, green: 0.58, blue: 1.0, alpha: 0.0).cgColor,
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    cg.drawRadialGradient(
        glow,
        startCenter: CGPoint(x: s * 0.5, y: s * 0.72),
        startRadius: 0,
        endCenter: CGPoint(x: s * 0.5, y: s * 0.72),
        endRadius: s * 0.52,
        options: []
    )
    cg.restoreGState()

    // Subtle top specular rim
    cg.addPath(bodyPath)
    cg.setStrokeColor(NSColor(white: 1.0, alpha: 0.20).cgColor)
    cg.setLineWidth(max(1.0, s * 0.008))
    cg.strokePath()

    // Minimalist 2x2 rounded app tiles inside the icon
    let tileSize = s * 0.19
    let gap = s * 0.06
    let gridWidth = tileSize * 2 + gap
    let startX = (s - gridWidth) / 2
    let startY = (s - gridWidth) / 2
    let tileRadius = tileSize * 0.28

    let colors: [NSColor] = [
        NSColor(srgbRed: 0.33, green: 0.65, blue: 1.0, alpha: 0.96),
        NSColor(srgbRed: 0.95, green: 0.97, blue: 1.0, alpha: 0.94),
        NSColor(srgbRed: 0.95, green: 0.97, blue: 1.0, alpha: 0.72),
        NSColor(srgbRed: 0.55, green: 0.79, blue: 1.0, alpha: 0.84),
    ]

    for row in 0..<2 {
        for col in 0..<2 {
            let idx = row * 2 + col
            let x = startX + CGFloat(col) * (tileSize + gap)
            let y = startY + CGFloat(1 - row) * (tileSize + gap)
            let rect = CGRect(x: x, y: y, width: tileSize, height: tileSize)
            let tilePath = CGPath(roundedRect: rect, cornerWidth: tileRadius, cornerHeight: tileRadius, transform: nil)
            cg.addPath(tilePath)
            cg.setFillColor(colors[idx].cgColor)
            cg.fillPath()
        }
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

for (name, px) in specs {
    try renderIcon(size: px).write(to: tempIconset.appendingPathComponent(name))
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", tempIconset.path, "-o", outputICNS.path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else {
    exit(iconutil.terminationStatus)
}
