import CoreGraphics

/// Darkens a display by scaling its colour table. The backlight is untouched, and macOS
/// puts the original table back when the app exits, even after a crash.
final class SoftwareDimmer {
    private let display: CGDirectDisplayID
    private var base: (r: [CGGammaValue], g: [CGGammaValue], b: [CGGammaValue])
    private var applied: CGGammaValue = 1

    init?(display: CGDirectDisplayID) {
        // Start from the display's own colour profile, never from a table we already darkened.
        CGDisplayRestoreColorSyncSettings()
        guard let table = Self.read(display) else { return nil }
        self.display = display
        base = table
    }

    func set(_ level: Double) {
        applied = CGGammaValue(level)
        let r = base.r.map { $0 * applied }, g = base.g.map { $0 * applied }, b = base.b.map { $0 * applied }
        CGSetDisplayTransferByTable(display, UInt32(r.count), r, g, b)
    }

    /// macOS sometimes resets the table by itself (wake, profile change): put ours back.
    func reapplyIfReset() {
        guard let now = Self.read(display)?.r.last, let top = base.r.last else { return }
        if abs(now - top * applied) > 0.01 { set(Double(applied)) }
    }

    private static func read(_ display: CGDirectDisplayID) -> (r: [CGGammaValue], g: [CGGammaValue], b: [CGGammaValue])? {
        let size = Int(CGDisplayGammaTableCapacity(display))
        guard size > 0 else { return nil }
        var r = [CGGammaValue](repeating: 0, count: size), g = r, b = r
        var count: UInt32 = 0
        guard CGGetDisplayTransferByTable(display, UInt32(size), &r, &g, &b, &count) == .success, count > 1 else { return nil }
        let n = Int(count)
        return (Array(r.prefix(n)), Array(g.prefix(n)), Array(b.prefix(n)))
    }
}
