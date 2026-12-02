import CoreGraphics
import Foundation

@MainActor
final class TouchBarFunctionKeyMonitor {
    private let readFlags: () -> CGEventFlags
    private let onChange: (Bool) -> Void
    private var releaseTimer: Timer?
    private(set) var isMonitoring = false
    private(set) var isPressed = false
    var onStateChanged: ((Bool) -> Void)?

    init(
        readFlags: @escaping () -> CGEventFlags = {
            CGEventSource.flagsState(.hidSystemState)
        },
        onChange: @escaping (Bool) -> Void
    ) {
        self.readFlags = readFlags
        self.onChange = onChange
    }

    func start() {
        guard !isMonitoring else { return }
        isMonitoring = true
        refresh()
    }

    func stop() {
        isMonitoring = false
        update(isPressed: false)
    }

    func refresh() {
        guard isMonitoring else { return }
        update(isPressed: readFlags().contains(.maskSecondaryFn))
    }

    private func update(isPressed: Bool) {
        guard self.isPressed != isPressed else { return }
        self.isPressed = isPressed
        if isPressed {
            let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
            timer.tolerance = 0.005
            RunLoop.main.add(timer, forMode: .common)
            releaseTimer = timer
        } else {
            releaseTimer?.invalidate()
            releaseTimer = nil
        }
        onChange(isPressed)
        onStateChanged?(isPressed)
    }
}
