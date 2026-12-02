import AppKit
import Darwin

@MainActor
private final class DesktopIdleProbe: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        Task { await measure() }
    }

    private func usage() -> rusage_info_v2 {
        var info = rusage_info_v2()
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(getpid(), RUSAGE_INFO_V2, $0)
            }
        }
        precondition(result == 0)
        return info
    }

    private func measure() async {
        let controller = TouchBarWindowController()
        let panel = controller.window!
        let host = panel.contentView as! DesktopGlassHostView
        let capsule = host.hostedContent as! DesktopCapsuleView
        let animation = DesktopCapsuleController(window: panel, view: capsule)
        animation.configure(pixelSize: CGSize(width: 1_800, height: 70), backingScaleFactor: 2)
        animation.start()
        var reads = 0
        var flags: CGEventFlags = []
        let monitor = TouchBarFunctionKeyMonitor(readFlags: {
            reads += 1
            return flags
        }, onChange: { _ in })
        monitor.start()
        try? await Task.sleep(for: .seconds(1))
        let initial = usage()
        let initialReads = reads
        let start = CACurrentMediaTime()
        try? await Task.sleep(for: .seconds(10))
        let end = usage()
        let seconds = CACurrentMediaTime() - start
        let idleReads = reads - initialReads
        flags = .maskSecondaryFn
        monitor.refresh()
        let detectedPress = monitor.isPressed
        flags = []
        try? await Task.sleep(for: .milliseconds(150))
        let detectedRelease = !monitor.isPressed
        monitor.stop()

        animation.setExpanded(false)
        animation.show()
        try? await Task.sleep(for: .milliseconds(100))
        let intermediateWidth = panel.frame.width
        try? await Task.sleep(for: .seconds(1))
        let settled = !animation.isAnimating && panel.frame.width == 900
        animation.stop()
        panel.orderOut(nil)
        controller.stop()
        let report: [String: Any] = [
            "passed": settled && idleReads == 0 && detectedPress && detectedRelease,
            "idle_seconds": seconds, "idle_flag_reads": idleReads,
            "detected_press": detectedPress, "detected_release_without_frame": detectedRelease,
            "footprint_MiB": Double(end.ri_phys_footprint) / 1_048_576,
            "idle_cpu_percent": Double(end.ri_user_time - initial.ri_user_time + end.ri_system_time - initial.ri_system_time) / (seconds * 10_000_000),
            "interrupt_wakeups": end.ri_interrupt_wkups - initial.ri_interrupt_wkups,
            "reveal_width_at_100ms": intermediateWidth, "reveal_settled": settled
        ]
        let data = try! JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
        try! data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
        NSApp.terminate(nil)
    }
}

@main
private enum DesktopIdleMain {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = DesktopIdleProbe()
        app.delegate = delegate
        app.run()
    }
}
