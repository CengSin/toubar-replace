import AppKit

enum DesktopTheme: String, CaseIterable, Equatable, Sendable {
    case black
    case smoke
    case glass

    var title: String {
        switch self {
        case .black: return "经典黑"
        case .smoke: return "烟晶（低功耗半透明）"
        case .glass: return "液态玻璃"
        }
    }

    var usesClearBackground: Bool { self != .black }
}

enum DesktopThemePolicy {
    static var supportsGlass: Bool {
        if #available(macOS 26, *) { return true }
        return false
    }

    static func effectiveTheme(enabled: Bool, supportsGlass: Bool) -> DesktopTheme {
        enabled && supportsGlass ? .glass : .black
    }

    static func effectiveTheme(preferred: DesktopTheme, supportsGlass: Bool) -> DesktopTheme {
        preferred == .glass && !supportsGlass ? .black : preferred
    }

    static var current: DesktopTheme {
        effectiveTheme(preferred: TouchBarPreferences.desktopTheme, supportsGlass: supportsGlass)
    }
}

@MainActor
final class DesktopSmokeMaterialView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
    }

    override func makeBackingLayer() -> CALayer {
        let gradient = CAGradientLayer()
        gradient.colors = [
            NSColor(srgbRed: 0.30, green: 0.31, blue: 0.35, alpha: 0.79).cgColor,
            NSColor(srgbRed: 0.16, green: 0.17, blue: 0.20, alpha: 0.81).cgColor,
            NSColor(srgbRed: 0.09, green: 0.10, blue: 0.12, alpha: 0.84).cgColor,
            NSColor(srgbRed: 0.10, green: 0.11, blue: 0.13, alpha: 0.87).cgColor,
        ]
        gradient.locations = [0, 0.42, 0.78, 1]
        gradient.startPoint = CGPoint(x: 0.5, y: 1)
        gradient.endPoint = CGPoint(x: 0.5, y: 0)
        return gradient
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {}
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

@MainActor
enum DesktopThemeChrome {
    static func apply(to layer: CALayer?, theme: DesktopTheme, highlighted: Bool = false, enabled: Bool = true) {
        guard theme == .glass else {
            WorkspaceTouchBarStyle.applyItemChrome(to: layer, highlighted: highlighted, enabled: enabled)
            return
        }
        let pressed = highlighted && enabled
        layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(pressed ? 0.16 : 0.05).cgColor
        layer?.borderWidth = pressed ? 1 : 0
        layer?.borderColor = NSColor.labelColor.withAlphaComponent(0.2).cgColor
        layer?.cornerRadius = WorkspaceTouchBarStyle.cornerRadius
    }
}

@MainActor
final class DesktopGlassHostView: NSView {
    let hostedContent: NSView
    private(set) var theme: DesktopTheme = .black
    private var glassView: NSView?
    private let usesCapsuleShape: Bool

    init(content: NSView, usesCapsuleShape: Bool = false) {
        hostedContent = content
        self.usesCapsuleShape = usesCapsuleShape
        super.init(frame: content.frame)
        autoresizingMask = [.width, .height]
        content.autoresizingMask = [.width, .height]
        addSubview(content)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func apply(theme: DesktopTheme) {
        self.theme = theme
        if theme == .glass, #available(macOS 26, *) {
            if glassView == nil {
                let glass = NSGlassEffectView(frame: bounds)
                glass.style = .clear
                glass.autoresizingMask = [.width, .height]
                hostedContent.removeFromSuperview()
                glass.contentView = hostedContent
                addSubview(glass)
                glassView = glass
            }
        } else {
            if #available(macOS 26, *), let glass = glassView as? NSGlassEffectView {
                glass.contentView = nil
            }
            glassView?.removeFromSuperview()
            glassView = nil
            if hostedContent.superview !== self { addSubview(hostedContent) }
        }
        needsLayout = true
        layoutSubtreeIfNeeded()
    }

    override func layout() {
        super.layout()
        glassView?.frame = bounds
        hostedContent.frame = bounds
        if #available(macOS 26, *), let glass = glassView as? NSGlassEffectView {
            glass.cornerRadius = usesCapsuleShape ? min(bounds.width, bounds.height) / 2 : min(bounds.height / 2, 18)
        }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
