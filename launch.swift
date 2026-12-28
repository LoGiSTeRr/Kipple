// launch <app path>...: opens each app and prints the milliseconds until its first real window is on the screen, then quits it.
import AppKit
func windows(_ pid: pid_t) -> Bool {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    return list.contains { w in
        guard (w[kCGWindowOwnerPID as String] as? Int32) == pid, (w[kCGWindowLayer as String] as? Int) == 0, let b = w[kCGWindowBounds as String] as? [String: CGFloat] else { return false }
        return (b["Width"] ?? 0) > 200 && (b["Height"] ?? 0) > 120
    }
}
func spin(_ s: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: s)) }
final class Box: @unchecked Sendable { var app: NSRunningApplication?; var failed = false }
for path in CommandLine.arguments.dropFirst() {
    let config = NSWorkspace.OpenConfiguration(); config.activates = true; config.addsToRecentItems = false
    let box = Box()
    let start = DispatchTime.now().uptimeNanoseconds
    NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: config) { a, e in DispatchQueue.main.async { box.app = a; box.failed = e != nil } }
    var ms = -1.0
    while DispatchTime.now().uptimeNanoseconds - start < 30_000_000_000 && !box.failed {
        spin(0.01)
        if let a = box.app, windows(a.processIdentifier) { ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6; break }
    }
    print("\((path as NSString).lastPathComponent.replacingOccurrences(of: ".app", with: ""))\t\(Int(ms))"); fflush(stdout)
    spin(1.5); box.app?.terminate(); let t = Date(); while let a = box.app, !a.isTerminated, Date().timeIntervalSince(t) < 6 { spin(0.1) }
    if let a = box.app, !a.isTerminated { a.forceTerminate(); spin(1) }
    spin(0.7)
}
