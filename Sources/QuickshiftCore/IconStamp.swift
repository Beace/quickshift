import Darwin
import Foundation

public struct FileStatStamp: Hashable, Sendable {
    public let inode: UInt64
    public let size: Int64
    public let mtimeSeconds: Int
    public let mtimeNanoseconds: Int
    public let ctimeSeconds: Int
    public let ctimeNanoseconds: Int

    public init(
        inode: UInt64,
        size: Int64,
        mtimeSeconds: Int,
        mtimeNanoseconds: Int,
        ctimeSeconds: Int,
        ctimeNanoseconds: Int
    ) {
        self.inode = inode
        self.size = size
        self.mtimeSeconds = mtimeSeconds
        self.mtimeNanoseconds = mtimeNanoseconds
        self.ctimeSeconds = ctimeSeconds
        self.ctimeNanoseconds = ctimeNanoseconds
    }

    public static func capture(path: String) -> FileStatStamp? {
        var st = stat()
        guard stat(path, &st) == 0 else { return nil }
        return FileStatStamp(
            inode: UInt64(st.st_ino),
            size: Int64(st.st_size),
            mtimeSeconds: st.st_mtimespec.tv_sec,
            mtimeNanoseconds: st.st_mtimespec.tv_nsec,
            ctimeSeconds: st.st_ctimespec.tv_sec,
            ctimeNanoseconds: st.st_ctimespec.tv_nsec
        )
    }
}

/// Lightweight POSIX stat fingerprint used to detect replaced bundles, custom Finder icons,
/// or updated icon resources without decoding .icns files.
public struct IconStamp: Hashable, Sendable {
    public let bundle: FileStatStamp?
    public let customIcon: FileStatStamp?
    public let infoPlist: FileStatStamp?
    public let resourcesDir: FileStatStamp?
    public let assetsCatalog: FileStatStamp?
    public let iconFile: FileStatStamp?

    public init(
        bundle: FileStatStamp?,
        customIcon: FileStatStamp?,
        infoPlist: FileStatStamp?,
        resourcesDir: FileStatStamp?,
        assetsCatalog: FileStatStamp?,
        iconFile: FileStatStamp?
    ) {
        self.bundle = bundle
        self.customIcon = customIcon
        self.infoPlist = infoPlist
        self.resourcesDir = resourcesDir
        self.assetsCatalog = assetsCatalog
        self.iconFile = iconFile
    }

    public static func capture(at bundlePath: String, iconFileName: String? = nil) -> IconStamp {
        var base = bundlePath
        while base.count > 1 && base.hasSuffix("/") {
            base.removeLast()
        }

        let resourcesPath = "\(base)/Contents/Resources"
        let infoPlist = FileStatStamp.capture(path: "\(base)/Contents/Info.plist")
            ?? FileStatStamp.capture(path: "\(base)/WrappedBundle/Info.plist")
            ?? FileStatStamp.capture(path: "\(base)/Info.plist")

        let iconFile: FileStatStamp? = if let iconFileName, !iconFileName.isEmpty {
            captureIconFile(in: resourcesPath, named: iconFileName)
        } else {
            nil
        }

        return IconStamp(
            bundle: FileStatStamp.capture(path: base),
            customIcon: FileStatStamp.capture(path: "\(base)/Icon\r"),
            infoPlist: infoPlist,
            resourcesDir: FileStatStamp.capture(path: resourcesPath),
            assetsCatalog: FileStatStamp.capture(path: "\(resourcesPath)/Assets.car"),
            iconFile: iconFile
        )
    }

    private static func captureIconFile(in resourcesPath: String, named iconFileName: String) -> FileStatStamp? {
        let directPath = "\(resourcesPath)/\(iconFileName)"
        if let direct = FileStatStamp.capture(path: directPath) {
            return direct
        }
        if !iconFileName.lowercased().hasSuffix(".icns") {
            return FileStatStamp.capture(path: "\(directPath).icns")
        }
        return nil
    }
}
