import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let sync = BrightnessSync()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let status = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let modeInfo = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let toggle = NSMenuItem(title: "Follow built-in display", action: #selector(toggleEnabled), keyEquivalent: "")
    private let login = NSMenuItem(title: "Launch at login", action: #selector(toggleLogin), keyEquivalent: "")
    private let label = NSTextField(labelWithString: "")
    private let slider = NSSlider(value: 1, minValue: 0, maxValue: 1, target: nil, action: nil)
    private var dragging = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem.button?.image = NSImage(systemSymbolName: "sun.max", accessibilityDescription: "LumaFollow")

        let view = NSView(frame: NSRect(x: 0, y: 0, width: 280, height: 66))
        label.frame = NSRect(x: 14, y: 46, width: 252, height: 17)
        slider.frame = NSRect(x: 14, y: 20, width: 252, height: 24)
        slider.target = self
        slider.action = #selector(sliderMoved)
        slider.setAccessibilityLabel("External display brightness")
        let hint = NSTextField(labelWithString: "Remembered for the current light level")
        hint.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 14, y: 2, width: 252, height: 15)
        [label, slider, hint].forEach(view.addSubview)
        let sliderItem = NSMenuItem()
        sliderItem.view = view

        let menu = NSMenu()
        menu.delegate = self
        menu.items = [
            status, modeInfo, .separator(), toggle, sliderItem,
            NSMenuItem(title: "Reset learned levels", action: #selector(reset), keyEquivalent: ""),
            .separator(), login,
            NSMenuItem(title: "Quit LumaFollow", action: #selector(quit), keyEquivalent: "q"),
        ]
        menu.items.forEach { if $0.action != nil { $0.target = self } }
        statusItem.menu = menu

        sync.onChange = { [weak self] in self?.update() }
        sync.start()
    }

    private func update() {
        let percent = { (v: Double) in "\(Int((v * 100).rounded()))%" }
        let connected = sync.mode == .ddc || sync.mode == .software
        status.title = connected
            ? "Built-in \(sync.source.map(percent) ?? "unavailable")  →  \(sync.externalName) \(percent(sync.level))"
            : sync.mode == .checking ? "Checking display…" : "No external display"
        modeInfo.title = sync.mode == .ddc ? "Method: hardware brightness (DDC/CI)" : "Method: software dimming"
        modeInfo.isHidden = !connected
        toggle.state = sync.enabled ? .on : .off
        label.stringValue = sync.externalName
        slider.isEnabled = sync.enabled && connected && sync.source != nil
        slider.minValue = sync.minimum
        if !dragging { slider.doubleValue = sync.level }
        statusItem.button?.appearsDisabled = !(sync.enabled && connected)
    }

    @objc private func sliderMoved() {
        let type = NSApp.currentEvent?.type
        dragging = type == .leftMouseDown || type == .leftMouseDragged
        sync.previewLevel(slider.doubleValue)
        if !dragging { sync.commitPreview() }
    }

    func menuWillOpen(_ menu: NSMenu) {
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    func menuDidClose(_ menu: NSMenu) {
        dragging = false
        sync.commitPreview()
    }

    @objc private func toggleEnabled() { sync.enabled.toggle() }
    @objc private func reset() { sync.resetLearning() }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
        if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }
}

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
