import AppKit
import QuickshiftCore
import Foundation
import Observation

@Observable
final class IconCache {
    static let shared = IconCache()

    /// Incremented whenever cached icons are invalidated so SwiftUI rows re-query their image.
    private(set) var revision: Int = 0

    @ObservationIgnored private let cache = NSCache<NSString, NSImage>()
    @ObservationIgnored private var stamps: [String: IconStamp] = [:]
    @ObservationIgnored private var prewarmTask: Task<Void, Never>?

    private init() {
        cache.countLimit = 800
    }

    func icon(for path: String, iconFileName: String? = nil) -> NSImage {
        let key = path as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        // Capture stamp before rasterizing so concurrent updates aren't masked as fresh.
        let stamp = IconStamp.capture(at: path, iconFileName: iconFileName)
        let image = Self.rasterizeIcon(at: path, pixelSize: 64)
        cache.setObject(image, forKey: key)
        stamps[path] = stamp
        return image
    }

    /// Removes deleted entries and invalidates any cached icon whose filesystem stamp changed.
    /// Returns the paths whose cached icon was invalidated.
    @discardableResult
    func reconcile(
        latestStamps: [String: IconStamp],
        pruneMissing: Bool,
        warmImmediatelyLimit: Int = 0
    ) -> [String] {
        if pruneMissing {
            let validPaths = Set(latestStamps.keys)
            for path in Array(stamps.keys) where !validPaths.contains(path) {
                stamps.removeValue(forKey: path)
                cache.removeObject(forKey: path as NSString)
            }
        }

        var changedPaths: [String] = []
        for (path, latestStamp) in latestStamps {
            guard let knownStamp = stamps[path] else { continue }
            if knownStamp != latestStamp {
                changedPaths.append(path)
            }
        }

        guard !changedPaths.isEmpty else { return [] }

        let shouldWarmImmediately = changedPaths.count <= warmImmediatelyLimit
        for path in changedPaths {
            let key = path as NSString
            if shouldWarmImmediately, let latestStamp = latestStamps[path] {
                let image = Self.rasterizeIcon(at: path, pixelSize: 64)
                cache.setObject(image, forKey: key)
                stamps[path] = latestStamp
            } else {
                cache.removeObject(forKey: key)
                stamps.removeValue(forKey: path)
            }
        }

        revision &+= 1
        return changedPaths
    }

    func prewarm(apps: [AppItem], stamps precomputedStamps: [String: IconStamp] = [:]) {
        prewarmTask?.cancel()
        let entries = apps.map { (path: $0.url.path, iconFileName: $0.iconFileName) }
        prewarmTask = Task {
            // Decode in small main-actor batches between frames so startup stays responsive
            // and every icon is already a flat 64x64 bitmap before the user types.
            for (index, entry) in entries.enumerated() {
                if Task.isCancelled { return }
                let key = entry.path as NSString
                if cache.object(forKey: key) == nil {
                    let stamp = precomputedStamps[entry.path]
                        ?? IconStamp.capture(at: entry.path, iconFileName: entry.iconFileName)
                    cache.setObject(Self.rasterizeIcon(at: entry.path, pixelSize: 64), forKey: key)
                    stamps[entry.path] = stamp
                }
                if index.isMultiple(of: 12) {
                    await Task.yield()
                }
            }
        }
    }

    func invalidateAll() {
        prewarmTask?.cancel()
        cache.removeAllObjects()
        stamps.removeAll()
        revision &+= 1
    }

    /// Eagerly rasterizes the multi-resolution .icns image into a single 64x64 RGBA bitmap
    /// so SwiftUI never stalls or flashes while downscaling 1024px icons during fast typing.
    private static func rasterizeIcon(at path: String, pixelSize: Int) -> NSImage {
        let raw = NSWorkspace.shared.icon(forFile: path)
        let pointSize = NSSize(width: 32, height: 32)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelSize,
            pixelsHigh: pixelSize,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            raw.size = pointSize
            return raw
        }
        rep.size = pointSize

        NSGraphicsContext.saveGraphicsState()
        if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            ctx.imageInterpolation = .high
            NSGraphicsContext.current = ctx
            raw.draw(
                in: NSRect(origin: .zero, size: pointSize),
                from: .zero,
                operation: .copy,
                fraction: 1.0
            )
        }
        NSGraphicsContext.restoreGraphicsState()

        let result = NSImage(size: pointSize)
        result.addRepresentation(rep)
        return result
    }
}
