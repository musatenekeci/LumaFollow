import AppKit
import BrightnessCore
import CDisplay

/// Follows the built-in display's brightness and applies it to the external display. Main thread only.
final class BrightnessSync {
    enum Mode: String { case none, checking, ddc, software }

    private(set) var mode = Mode.none
    private(set) var externalName = "External display"
    private(set) var source: Double?
    private(set) var level = 1.0
    var onChange: (() -> Void)?

    var enabled: Bool = UserDefaults.standard.object(forKey: "enabled") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(enabled, forKey: "enabled")
            preview = nil
            if enabled { tick() } else if mode == .software { move(to: 1) } else { fade?.invalidate(); fade = nil }
            onChange?()
        }
    }

    /// Low enough for a dark room, high enough that the screen can always be read.
    var minimum: Double { mode == .software ? 0.2 : 0 }

    private var builtIn: CGDirectDisplayID?
    private var curve = BrightnessCurve()
    private var curveKey = ""
    private var preview: Double?
    private var target = 1.0
    private var dimmer: SoftwareDimmer?
    private var poll: Timer?
    private var fade: Timer?
    private var pendingRefresh: DispatchWorkItem?
    private var generation = 0

    private let ddcQueue = DispatchQueue(label: "ddc")
    private var ddcMax = 100
    private var ddcSent: Int?
    private var ddcBusy = false
    private var ddcFailures = 0

    func start() {
        let refresh: (Notification) -> Void = { [weak self] _ in self?.scheduleRefresh() }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main, using: refresh)
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main, using: refresh)
        poll = makeTimer(0.5) { [weak self] in self?.tick() }
        self.refresh()
    }

    // MARK: Learning

    func previewLevel(_ value: Double) {
        guard enabled else { return }
        preview = value.clamped(minimum, 1)
        move(to: preview!)
    }

    func commitPreview() {
        guard let value = preview else { return }
        preview = nil
        guard let source else { return }
        curve.learn(source: source, target: value)
        UserDefaults.standard.set(try? JSONEncoder().encode(curve), forKey: curveKey)
        tick()
    }

    func resetLearning() {
        curve = BrightnessCurve()
        UserDefaults.standard.removeObject(forKey: curveKey)
        tick()
    }

    // MARK: Displays

    private func scheduleRefresh() {
        // Displays report several changes in a row while they settle.
        pendingRefresh?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.refresh() }
        pendingRefresh = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
    }

    private func refresh() {
        generation += 1
        let current = generation
        preview = nil
        fade?.invalidate(); fade = nil

        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &count)
        let online = ids.prefix(Int(count))
        builtIn = online.first { CGDisplayIsBuiltin($0) != 0 }
        guard let external = online.first(where: { CGDisplayIsBuiltin($0) == 0 }) else {
            dimmer = nil
            mode = .none
            onChange?()
            return
        }
        externalName = NSScreen.screens.first {
            $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID == external
        }?.localizedName ?? "External display"
        mode = .checking
        onChange?()

        ddcQueue.async { [weak self] in
            var now: Int32 = 0, max: Int32 = 0
            let works = ab_ddc_open() && ab_ddc_read_luminance(&now, &max)
            DispatchQueue.main.async {
                guard let self, self.generation == current else { return }
                self.use(external, ddc: works ? (Int(now), Int(max)) : nil)
            }
        }
    }

    private func use(_ display: CGDirectDisplayID, ddc: (now: Int, max: Int)?) {
        if let ddc {
            dimmer?.set(1)
            dimmer = nil
            mode = .ddc
            ddcMax = ddc.max
            ddcSent = ddc.now
            ddcFailures = 0
            level = Double(ddc.now) / Double(ddc.max)
        } else {
            let previous = dimmer == nil ? 1 : level
            dimmer = SoftwareDimmer(display: display)
            mode = dimmer == nil ? .none : .software
            level = enabled ? previous : 1
            dimmer?.set(level)
        }
        target = level
        // The two modes need different curves, so each keeps its own.
        curveKey = "curve-\(CGDisplayVendorNumber(display))-\(CGDisplayModelNumber(display))-\(mode.rawValue)"
        curve = UserDefaults.standard.data(forKey: curveKey)
            .flatMap { try? JSONDecoder().decode(BrightnessCurve.self, from: $0) } ?? BrightnessCurve()
        tick()
        onChange?()
    }

    // MARK: Following

    private func tick() {
        var value: Float = 0
        source = builtIn.flatMap { ab_apple_brightness($0, &value) ? Double(value) : nil }
        if mode == .ddc || mode == .software {
            if fade == nil { dimmer?.reapplyIfReset() }
            if enabled, preview == nil, let source { move(to: curve.target(for: source).clamped(minimum, 1)) }
        }
        onChange?()
    }

    private func move(to value: Double) {
        target = value
        guard fade == nil, abs(target - level) > 0.002 else { return }
        // Monitors answer DDC slowly and may store every value they get, so send fewer steps.
        fade = makeTimer(mode == .ddc ? 0.25 : 1.0 / 30) { [weak self] in self?.step() }
    }

    private func step() {
        let gap = target - level
        let done = abs(gap) < 0.003
        level = done ? target : level + gap * (mode == .ddc ? 0.5 : 0.15)
        if mode == .ddc { sendDDC() } else { dimmer?.set(level) }
        if done, !ddcBusy { fade?.invalidate(); fade = nil }
    }

    private func sendDDC() {
        let value = Int((level * Double(ddcMax)).rounded())
        guard !ddcBusy, value != ddcSent else { return }
        ddcBusy = true
        let current = generation
        ddcQueue.async { [weak self] in
            let ok = ab_ddc_write_luminance(Int32(value))
            DispatchQueue.main.async {
                guard let self else { return }
                self.ddcBusy = false
                guard self.generation == current else { return }
                if ok {
                    self.ddcSent = value
                    self.ddcFailures = 0
                } else {
                    self.ddcFailures += 1
                    if self.ddcFailures >= 5 { self.refresh() }
                }
            }
        }
    }

    private func makeTimer(_ interval: TimeInterval, _ body: @escaping () -> Void) -> Timer {
        let timer = Timer(timeInterval: interval, repeats: true) { _ in body() }
        timer.tolerance = interval / 5
        RunLoop.main.add(timer, forMode: .common) // .common: keeps running while the menu is open
        return timer
    }
}
