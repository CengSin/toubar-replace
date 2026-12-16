import AppKit

enum WindowServerLoad {
    static func percentage(_ output: String) -> Double? {
        for row in output.split(separator: "\n") {
            let fields = row.split(whereSeparator: { $0.isWhitespace })
            if fields.count == 2, fields[1] == "WindowServer",
               let value = Double(fields[0]), value.isFinite, value >= 0 {
                return value
            }
        }
        return nil
    }

    @concurrent static func sample() async -> Double? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/ps")
        process.arguments = ["-A", "-o", "pcpu=,ucomm="]
        process.environment = ["LC_ALL": "C"]
        let pipe = Pipe()
        process.standardOutput = pipe
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            return percentage(String(decoding: data, as: UTF8.self))
        } catch {
            return nil
        }
    }
}

@MainActor
final class WorkspaceMetricsView: NSView {
    static let loadWidth: CGFloat = 68
    private let divider = NSView()
    private let plate = QuotaPlateView()
    private let title = NSTextField(labelWithString: "WindowServer")
    private let value = NSTextField(labelWithString: "—")

    override init(frame: NSRect) {
        super.init(frame: frame)
        addSubview(plate)
        divider.wantsLayer = true
        divider.layer?.backgroundColor = WorkspaceTouchBarStyle.dividerColor.cgColor
        addSubview(divider)
        title.font = .systemFont(ofSize: 8.5, weight: .medium)
        title.textColor = .lightGray
        value.font = .monospacedDigitSystemFont(ofSize: 10, weight: .semibold)
        value.textColor = .systemTeal
        value.setAccessibilityLabel("WindowServer CPU 占用率")
        for label in [title, value] {
            label.alignment = .center
            addSubview(label)
        }
        title.toolTip = "WindowServer CPU 占用率，100% 对应一个逻辑核心"
        value.toolTip = title.toolTip
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func display(_ state: QuotaBoardState) {
        plate.display(state)
    }

    func showLoad(_ percent: Double?) {
        let detail = percent.map { String(format: "WindowServer CPU %.1f%% · 更新 ", $0) + Date().formatted(date: .omitted, time: .standard) }
        title.toolTip = (detail ?? "WindowServer CPU 暂无数据") + "，100% 对应一个逻辑核心"
        value.toolTip = title.toolTip
        value.stringValue = percent.map { String(format: "%.1f%%", $0) } ?? "—"
    }

    override func layout() {
        super.layout()
        let narrow = bounds.width < 230
        let (load, rest) = bounds.divided(atDistance: narrow ? 52 : Self.loadWidth, from: .maxXEdge)
        plate.frame = NSRect(x: rest.minX, y: rest.minY, width: max(0, rest.width - 4), height: rest.height)
        divider.frame = NSRect(x: load.minX - 2, y: floor(load.midY - 9), width: 1, height: 18)
        title.stringValue = narrow ? "WS CPU" : "WindowServer"
        title.frame = NSRect(x: load.minX, y: load.midY, width: load.width, height: 11)
        value.frame = NSRect(x: load.minX, y: load.midY - 12, width: load.width, height: 13)
    }
}
