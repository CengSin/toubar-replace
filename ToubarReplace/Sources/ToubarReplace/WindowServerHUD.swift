import AppKit

struct WindowServerLoad: Sendable {
    let pid: Int32
    let percent: Double

    static func parse(_ output: String) -> Self? {
        for row in output.split(separator: "\n") where row.contains("WindowServer") {
            let fields = row.split(whereSeparator: { $0.isWhitespace })
            if fields.count == 3, fields[2] == "WindowServer",
               let pid = Int32(fields[0]), pid > 0,
               let value = Double(fields[1]), value.isFinite, value >= 0 {
                return Self(pid: pid, percent: value)
            }
        }
        return nil
    }

    static func arguments(pid: Int32?) -> [String] {
        (pid.map { ["-p", String($0)] } ?? ["-A"]) + ["-o", "pid=,pcpu=,ucomm="]
    }

    @concurrent static func sample(pid: Int32?) async -> Self? {
        guard !Task.isCancelled else { return nil }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/ps")
        process.arguments = arguments(pid: pid)
        process.environment = ["LC_ALL": "C"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return parse(String(decoding: data, as: UTF8.self))
        } catch {
            return nil
        }
    }
}

@MainActor
final class WindowServerDial: NSView {
    static let size = NSSize(width: 36, height: 36)
    enum Pressure: Int32 {
        case unknown = 0, normal = 1, warning = 2, critical = 4

        static var current: Self {
            var value: Int32 = 0
            var size = MemoryLayout.size(ofValue: value)
            guard sysctlbyname("kern.memorystatus_vm_pressure_level", &value, &size, nil, 0) == 0
            else { return .unknown }
            return Self(rawValue: value) ?? .unknown
        }

        var background: NSColor {
            switch self {
            case .normal: NSColor(srgbRed: 0.04, green: 0.36, blue: 0.19, alpha: 0.96)
            case .warning: NSColor(srgbRed: 0.49, green: 0.37, blue: 0.01, alpha: 0.96)
            case .critical: NSColor(srgbRed: 0.61, green: 0.09, blue: 0.11, alpha: 0.96)
            case .unknown: NSColor(white: 0.065, alpha: 0.96)
            }
        }
    }

    private var pressure = Pressure.unknown
    private var reading = "—"
    private let ring = CAShapeLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = pressure.background.cgColor
        layer?.cornerRadius = bounds.midX
        let circle = NSBezierPath()
        circle.appendArc(withCenter: NSPoint(x: bounds.midX, y: bounds.midY),
                         radius: bounds.midX - 2, startAngle: 90, endAngle: -270, clockwise: true)
        for arc in [CAShapeLayer(), ring] {
            arc.frame = bounds
            arc.path = circle.cgPath
            arc.fillColor = nil
            arc.lineWidth = 1.5
            arc.lineCap = .round
            arc.strokeColor = NSColor(white: 0.22, alpha: 1).cgColor
            layer?.addSublayer(arc)
        }
        ring.strokeEnd = 0
        ring.actions = ["strokeEnd": NSNull(), "strokeColor": NSNull()]
        toolTip = "WindowServer CPU 占用率 · 100% 对应一个逻辑核心 · 内存压力：绿正常、黄警告、红危急 · 拖动移位"
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        setAccessibilityLabel("WindowServer CPU 占用率")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }

    func display(_ percent: Double?, pressure: Pressure = .current) {
        if self.pressure != pressure {
            self.pressure = pressure
            layer?.backgroundColor = pressure.background.cgColor
        }
        let next = percent.map { String(format: "%.0f%%", $0) } ?? "—"
        guard next != reading else { return }
        reading = next
        ring.strokeEnd = min(1, (percent ?? 0) / 100)
        ring.strokeColor = (percent ?? 0) >= 100 ? NSColor.systemOrange.cgColor : NSColor.systemTeal.cgColor
        setAccessibilityValue(next)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let size: CGFloat = reading.count <= 3 ? 10 : (reading.count == 4 ? 8.5 : 7)
        let text = NSAttributedString(string: reading, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: .semibold),
            .foregroundColor: NSColor.white,
        ])
        let extent = text.size()
        text.draw(at: NSPoint(x: bounds.midX - extent.width / 2, y: bounds.midY - extent.height / 2))
    }
}

@MainActor
final class WindowServerHUD: NSObject, NSWindowDelegate {
    private let key = "ToubarReplace.showWindowServer"
    private let dial = WindowServerDial(frame: NSRect(origin: .zero, size: WindowServerDial.size))
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: true)
    private var sampling: Task<Void, Never>?
    private var pid: Int32?
    private var suspended = Set<Notification.Name>()
    let menuItem = NSMenuItem(title: "WindowServer 负载浮窗", action: #selector(toggle), keyEquivalent: "")

    func start() {
        menuItem.target = self
        menuItem.state = UserDefaults.standard.object(forKey: key) as? Bool == false ? .off : .on
        panel.setContentSize(WindowServerDial.size)
        panel.contentView = dial
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        if let screen = NSScreen.main?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: screen.maxX - panel.frame.width - 20, y: screen.maxY - panel.frame.height - 20))
        }
        panel.setFrameAutosaveName("ToubarReplace.WindowServerHUD")
        panel.setContentSize(WindowServerDial.size)
        panel.delegate = self
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification,
                     NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(self, selector: #selector(activityChanged), name: name, object: nil)
        }
        if menuItem.state == .on { panel.orderFrontRegardless() }
        updateSampling()
    }

    func stop() {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        panel.delegate = nil
        panel.orderOut(nil)
        sampling?.cancel()
        sampling = nil
    }

    @objc private func toggle() {
        let show = menuItem.state == .off
        menuItem.state = show ? .on : .off
        UserDefaults.standard.set(show, forKey: key)
        if show { panel.orderFrontRegardless() } else { panel.orderOut(nil) }
        updateSampling()
    }

    @objc private func activityChanged(_ note: Notification) {
        switch note.name {
        case NSWorkspace.didWakeNotification: suspended.remove(NSWorkspace.willSleepNotification)
        case NSWorkspace.screensDidWakeNotification: suspended.remove(NSWorkspace.screensDidSleepNotification)
        case NSWorkspace.sessionDidBecomeActiveNotification: suspended.remove(NSWorkspace.sessionDidResignActiveNotification)
        default: suspended.insert(note.name)
        }
        updateSampling()
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        updateSampling()
    }

    private func updateSampling() {
        guard menuItem.state == .on, suspended.isEmpty, panel.occlusionState.contains(.visible) else {
            sampling?.cancel()
            sampling = nil
            return
        }
        guard sampling == nil else { return }
        sampling = Task(priority: .utility) { [weak self] in
            while !Task.isCancelled {
                let sample = await WindowServerLoad.sample(pid: self?.pid)
                guard !Task.isCancelled, let self else { return }
                let lostPID = self.pid != nil && sample == nil
                self.pid = sample?.pid
                self.dial.display(sample?.percent)
                let interval = sample != nil ? 2 : (lostPID ? 1 : 15)
                try? await Task.sleep(for: .seconds(interval), tolerance: .milliseconds(250))
            }
        }
    }
}
