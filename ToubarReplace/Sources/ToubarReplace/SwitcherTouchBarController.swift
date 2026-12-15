import AppKit
import TouchBarPrivateAPI

struct ControlStripRecovery {
    enum Action { case none, refreshMode, remount }

    private(set) var blank = false
    private var attempts = 0

    mutating func observe(blank: Bool) {
        self.blank = blank
        if !blank { attempts = 0 }
    }

    mutating func next(mode: String?, miniCustomized: [Any]?) -> Action {
        guard blank, mode == nil || mode == "appWithControlStrip",
              miniCustomized?.isEmpty != true, attempts < 2 else { return .none }
        attempts += 1
        return attempts == 1 && mode != nil ? .refreshMode : .remount
    }
}

@MainActor
final class SwitcherTouchBarController: NSObject, NSTouchBarDelegate {
    private enum ItemIdentifier {
        static let switcher = NSTouchBarItem.Identifier(
            "com.toubarreplace.switcher"
        )
    }

    private static let placement: Int64 = 0

    let touchBar = NSTouchBar()
    private let hostView = SwitcherTouchBarHostView()
    private var strip = ControlStripRecovery()
    private lazy var recovery = TouchBarPresentationRecovery { [weak self] in
        guard let self, self.isPresented else { return true }
        if self.hostView.window != nil {
            self.suppressCloseBox()
            guard self.strip.blank else { return true }
            let mode = TouchBarPresentationPreferences.currentMode
            let mini = UserDefaults(suiteName: "com.apple.controlstrip")?.array(forKey: "MiniCustomized")
            switch self.strip.next(mode: mode, miniCustomized: mini) {
            case .none: return true
            case .refreshMode:
                if let mode, TBRSetPresentationMode(mode) { return false }
            case .remount: break
            }
        }
        TBRDismissSystemModalTouchBar(self.touchBar)
        TBRPresentSystemModalTouchBar(self.touchBar, Self.placement)
        self.suppressCloseBox()
        return self.hostView.window != nil && !self.strip.blank
    }
    private(set) var isPresented = false
    var onToggleWorkspace: (() -> Void)?
    var onCollapse: (() -> Void)?

    override init() {
        super.init()
        touchBar.delegate = self
        touchBar.defaultItemIdentifiers = [ItemIdentifier.switcher]
        touchBar.customizationAllowedItemIdentifiers = []
        hostView.onToggle = { [weak self] in
            self?.onToggleWorkspace?()
        }
        hostView.onCollapse = { [weak self] in self?.onCollapse?() }
        hostView.onWindowAttachmentChanged = { [weak self] attached in
            self?.handleWindowAttachmentChanged(attached)
        }
    }

    func rightEdgeChanged(blank: Bool) {
        strip.observe(blank: blank)
        if blank { reconcilePresentation() }
    }

    func present() {
        guard !isPresented else {
            suppressCloseBox()
            return
        }
        guard TBRCanPresentSystemModalTouchBar() else { return }

        isPresented = true
        TBRSetSystemModalShowsCloseBoxWhenFrontMost(false)
        TBRPresentSystemModalTouchBar(touchBar, Self.placement)
        suppressCloseBox()
        recovery.schedule()
    }

    func dismiss() {
        guard isPresented else { return }
        isPresented = false
        strip = ControlStripRecovery()
        recovery.cancel()
        TBRDismissSystemModalTouchBar(touchBar)
        TBRSetSystemModalShowsCloseBoxWhenFrontMost(true)
    }

    func suppressCloseBox() {
        guard isPresented else { return }
        TBRSetSystemModalShowsCloseBoxWhenFrontMost(false)
        TBRHideSystemModalCloseButton()
    }

    func touchBar(
        _ touchBar: NSTouchBar,
        makeItemForIdentifier identifier: NSTouchBarItem.Identifier
    ) -> NSTouchBarItem? {
        guard identifier == ItemIdentifier.switcher else { return nil }

        let item = NSCustomTouchBarItem(identifier: identifier)
        item.customizationLabel = "Workspace"
        item.view = hostView
        return item
    }

    func reconcilePresentation() {
        guard isPresented else { return }
        recovery.schedule()
    }

    private func handleWindowAttachmentChanged(_ attached: Bool) {
        guard isPresented else { return }
        if attached { suppressCloseBox() }
        reconcilePresentation()
    }

}

@MainActor
final class SwitcherTouchBarHostView: NSView {
    var onWindowAttachmentChanged: ((Bool) -> Void)?
    var onToggle: (() -> Void)?
    var onCollapse: (() -> Void)?

    private let button = NSButton(image: TouchBarGlyph.workspace, target: nil, action: nil)
    private let collapseButton = NSButton(image: TouchBarGlyph.collapse, target: nil, action: nil)

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        for key in [button, collapseButton] {
            key.translatesAutoresizingMaskIntoConstraints = false
            key.bezelStyle = .rounded
            key.setAccessibilityLabel(key.image?.accessibilityDescription)
        }
        button.setAccessibilityIdentifier("ToubarReplace.TouchBar.Switcher")
        collapseButton.setAccessibilityIdentifier("ToubarReplace.TouchBar.Collapse")
        button.target = self
        button.action = #selector(toggle)
        collapseButton.target = self
        collapseButton.action = #selector(collapse)
        addSubview(button)
        addSubview(collapseButton)
        NSLayoutConstraint.activate([
            button.leadingAnchor.constraint(equalTo: leadingAnchor),
            collapseButton.leadingAnchor.constraint(equalTo: button.trailingAnchor, constant: 2),
            collapseButton.trailingAnchor.constraint(equalTo: trailingAnchor),
            collapseButton.topAnchor.constraint(equalTo: topAnchor),
            collapseButton.bottomAnchor.constraint(equalTo: bottomAnchor),
            collapseButton.widthAnchor.constraint(equalTo: button.widthAnchor),
            button.topAnchor.constraint(equalTo: topAnchor),
            button.bottomAnchor.constraint(equalTo: bottomAnchor),
            button.widthAnchor.constraint(equalToConstant: 42),
            button.heightAnchor.constraint(equalToConstant: 30),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        onWindowAttachmentChanged?(window != nil)
    }

    @objc
    private func toggle() {
        onToggle?()
    }

    @objc private func collapse() { onCollapse?() }
}

@MainActor
enum TouchBarGlyph {
    static let workspace = template("打开 Workspace") {
        let outline = NSBezierPath(roundedRect: NSRect(x: 1, y: 2, width: 18, height: 12), xRadius: 2.5, yRadius: 2.5)
        outline.lineWidth = 1.75
        outline.move(to: NSPoint(x: 12, y: 2))
        outline.line(to: NSPoint(x: 12, y: 14))
        outline.move(to: NSPoint(x: 12, y: 8))
        outline.line(to: NSPoint(x: 19, y: 8))
        outline.stroke()
    }

    static let collapse = template("隐藏 ToubarReplace") {
        let path = NSBezierPath()
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.lineWidth = 2
        path.move(to: NSPoint(x: 4, y: 12))
        path.line(to: NSPoint(x: 10, y: 6))
        path.line(to: NSPoint(x: 16, y: 12))
        path.move(to: NSPoint(x: 3, y: 2))
        path.line(to: NSPoint(x: 17, y: 2))
        path.stroke()
    }

    private static func template(_ label: String, draw: @escaping () -> Void) -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 16), flipped: false) { _ in
            NSColor.black.setStroke()
            draw()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = label
        return image
    }
}
