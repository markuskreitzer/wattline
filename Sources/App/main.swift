import AppKit
import SwiftUI
import IOKit.ps

final class Popup: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { orderOut(nil) }
}

func flag(_ key: String) -> String? {
    guard let i = CommandLine.arguments.firstIndex(of: key), i + 1 < CommandLine.arguments.count else { return nil }
    return CommandLine.arguments[i + 1]
}

func saveView(_ view: NSView, to url: URL) {
    view.layoutSubtreeIfNeeded()
    let rect = view.bounds
    guard let bitmap = view.bitmapImageRepForCachingDisplay(in: rect) else { return }
    view.cacheDisplay(in: rect, to: bitmap)
    if let png = bitmap.representation(using: .png, properties: [:]) {
        do { try png.write(to: url) } catch { print(error) }
    }
}
func loadHistory(_ file: String) -> [Point] {
    let text = (try? String(contentsOfFile: file, encoding: .utf8)) ?? ""
    let decoder = JSONDecoder()
    return text.split(separator: "\n").compactMap { row -> Point? in
        guard var p = try? decoder.decode(Point.self, from: Data(row.utf8)) else { return nil }
        if let watts = p.watts, let net = p.net, watts >= net { p.load = watts - net }
        return p
    }
}

final class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let model = Model()
    var status: NSStatusItem!
    var panel: Popup!
    var hosting: NSHostingView<Panel>!
    var timer: Timer?
    var lastHealth = Date.distantPast
    var clickMonitor: Any?
    var keyMonitor: Any?
    var infoSource: CFRunLoopSource?
    var showing = false
    var sleeping = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let file = flag("--samples") { model.history = loadHistory(file) }
        model.update()
        if let folder = flag("--render") {
            model.health = Health.get()
            for tab in Tab.allCases {
                model.tab = tab
                let host = NSHostingView(rootView: Panel(model: model))
                host.frame.size = host.fittingSize
                let window = NSWindow(
                    contentRect: host.bounds, styleMask: .borderless, backing: .buffered, defer: false)
                window.backgroundColor = .clear
                window.isOpaque = false
                window.contentView = host
                window.display()
                saveView(host, to: URL(fileURLWithPath: folder).appendingPathComponent(tab.rawValue + ".png"))
                print(tab.rawValue, host.bounds.size)
            }
            print(model.barText, model.reading?.etaText ?? "—", model.history.count)
            NSApp.terminate(nil)
            return
        }
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status.button?.target = self
        status.button?.action = #selector(toggle)
        status.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        status.button?.imagePosition = .imageLeading
        status.button?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        model.updateBar = { [weak self] in self?.refreshBar() }
        model.closePanel = { [weak self] in self?.hide() }
        refreshBar()
        setupWindow()
        schedule()
        refreshHealth()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(sleep), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
        center.addObserver(
            self, selector: #selector(hide), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        if let ref = IOPSNotificationCreateRunLoopSource(
            { ptr in
                guard let ptr else { return }
                let target = Unmanaged<Delegate>.fromOpaque(ptr).takeUnretainedValue()
                if !target.sleeping { target.model.update() }
            }, Unmanaged.passUnretained(self).toOpaque())
        {
            infoSource = ref.takeRetainedValue()
            CFRunLoopAddSource(CFRunLoopGetMain(), infoSource, .commonModes)
        }
        if CommandLine.arguments.contains("--show") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.show() }
        }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if panel != nil { show() }
        return true
    }
    func setupWindow() {
        hosting = NSHostingView(rootView: Panel(model: model))
        hosting.frame.size = hosting.fittingSize
        panel = Popup(
            contentRect: hosting.bounds, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        panel.contentView = hosting
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient]
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.delegate = self
        panel.appearance = NSAppearance(named: .darkAqua)
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.showing else { return event }
            if event.keyCode == 53 { self.hide(); return nil }
            if event.modifierFlags.contains(.command) && event.charactersIgnoringModifiers == "q" {
                NSApp.terminate(nil); return nil
            }
            return event
        }
    }
    func schedule() {
        timer?.invalidate()
        if sleeping { return }
        let t = Timer(timeInterval: showing ? 2 : 12, repeats: true) { [weak self] _ in
            self?.model.update()
            self?.refreshHealth()
        }
        t.tolerance = showing ? 0.15 : 2
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }
    func refreshHealth() {
        guard Date().timeIntervalSince(lastHealth) > 3600 else { return }
        lastHealth = Date()
        DispatchQueue.global(qos: .utility).async {
            let h = Health.get()
            DispatchQueue.main.async { if h.capacity != nil || h.condition != nil { self.model.health = h } }
        }
    }
    func refreshBar() {
        guard let b = status.button else { return }
        let s = model.reading
        let ac = s?.ac == true, active = s?.filling == true
        let frac = CGFloat(s?.level ?? 0) / 100
        let img = NSImage(size: NSSize(width: ac ? 35 : 24, height: 17), flipped: false) { _ in
            NSColor.black.setStroke()
            NSColor.black.setFill()
            let body = NSBezierPath(roundedRect: NSRect(x: 1, y: 3, width: 19, height: 11), xRadius: 2.4, yRadius: 2.4)
            body.lineWidth = 1.35
            body.stroke()
            NSBezierPath(roundedRect: NSRect(x: 21.5, y: 6.3, width: 1.8, height: 4.4), xRadius: 0.8, yRadius: 0.8)
                .fill()
            if frac > 0 {
                NSBezierPath(
                    roundedRect: NSRect(x: 3, y: 5, width: max(1, 15 * frac), height: 7), xRadius: 0.8, yRadius: 0.8
                ).fill()
            }
            if ac {
                if active {
                    let bolt = NSBezierPath()
                    bolt.move(to: NSPoint(x: 31.5, y: 16))
                    for (x, y) in [(25.0, 7.5), (29.0, 7.5), (27.5, 1.0), (34.0, 9.5), (30.0, 9.5)] {
                        bolt.line(to: NSPoint(x: x, y: y))
                    }
                    bolt.close()
                    bolt.fill()
                } else {
                    for x in [26, 31] { NSRect(x: x, y: 4, width: 2, height: 9).fill() }
                }
            }
            return true
        }
        img.isTemplate = true
        b.image = img
        b.title = model.barText.isEmpty ? "" : " " + model.barText
        if let s {
            b.toolTip =
                "Wattline · \(s.level)% · \(s.state)\n\(s.etaText)\nBattery \(fmt(model.average(\.net),signed:true))   Mac \(fmt(model.average(\.load)))   Input \(fmt(model.average(\.watts)))\n\(count(s.cycles)) cycles · \(fmt(s.temperature," °C"))"
        } else {
            b.toolTip = "Wattline · Waiting for battery data"
        }
        b.setAccessibilityLabel(b.toolTip)
    }
    @objc func toggle() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            model.style = model.style == .watts ? .level : .watts
            return
        }
        if showing { hide() } else { show() }
    }
    func show() {
        guard !showing, let button = status.button else { return }
        showing = true
        model.update()
        refreshHealth()
        let frame = button.window?.convertToScreen(button.convert(button.bounds, to: nil)) ?? .zero
        let screen = button.window?.screen ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1000, height: 800)
        let w = panel.frame.width
        let x = min(max(frame.midX - w / 2, visible.minX + 6), visible.maxX - w - 6)
        let y = min(visible.maxY, frame.minY > visible.minY ? frame.minY : visible.maxY)
        panel.setFrameTopLeftPoint(NSPoint(x: frame.isEmpty ? visible.maxX - w - 8 : x, y: y - 6))
        panel.makeKeyAndOrderFront(nil)
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) {
            [weak self] _ in self?.hide()
        }
        schedule()
    }
    @objc func hide() {
        guard showing else { return }
        showing = false
        if let monitor = clickMonitor { NSEvent.removeMonitor(monitor); clickMonitor = nil }
        panel.orderOut(nil)
        schedule()
    }
    func windowDidResignKey(_ notification: Notification) {
        DispatchQueue.main.async { if !self.panel.isKeyWindow { self.hide() } }
    }
    @objc func sleep() { sleeping = true; hide(); timer?.invalidate() }
    @objc func wake() { sleeping = false; model.update(); schedule() }
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = Delegate()
app.delegate = delegate
app.run()
