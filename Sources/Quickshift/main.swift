import AppKit
import QuickshiftCore
import Foundation

// CLI helper flag for clean uninstall scripts without needing external plist hacking.
if CommandLine.arguments.contains("--restore-spotlight") {
    let manager = SpotlightOverrideManager()
    let ok = manager.restoreNativeSpotlight()
    exit(ok ? 0 : 1)
}

if CommandLine.arguments.contains("--disable-spotlight") {
    let manager = SpotlightOverrideManager()
    let ok = manager.disableNativeSpotlight()
    exit(ok ? 0 : 1)
}

if CommandLine.arguments.contains("--dump-apps") {
    let apps = AppScanner.scan(excludedBundleIDs: ["com.local.quickshift"])
    for app in apps {
        let aliasText = app.aliases.isEmpty ? "" : " [\(app.aliases.joined(separator: ", "))]"
        print("\(app.displayName)\(aliasText) -> \(app.url.path)")
    }
    print("Total: \(apps.count)")
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
