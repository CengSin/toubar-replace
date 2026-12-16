import AppKit
import TouchBarPrivateAPI

enum WorkspaceTouchBarLayout {
    static let presentationMode = "app"
    static let placement: Int64 = 1

    static let minimumContentWidth: CGFloat = 400

    static let designReferenceBarWidth: CGFloat = 1_010

    static let maximumContentWidth: CGFloat = 1_010

    static func preferredContentSize(
        mirrorPixelSize: CGSize = TouchBarPreferences.mirrorPixelSize,
        backingScaleFactor: CGFloat = NSScreen.main?.backingScaleFactor ?? 2
    ) -> CGSize {
        let points = TouchBarWindowMetrics.pointSize(
            forPixelSize: mirrorPixelSize,
            backingScaleFactor: backingScaleFactor
        )
        let width = min(
            max(points.width, minimumContentWidth),
            maximumContentWidth
        )
        return CGSize(
            width: width,
            height: max(points.height, 1)
        )
    }

    static func preferredContentWidth(
        mirrorPixelSize: CGSize = TouchBarPreferences.mirrorPixelSize,
        backingScaleFactor: CGFloat = NSScreen.main?.backingScaleFactor ?? 2
    ) -> CGFloat {
        preferredContentSize(
            mirrorPixelSize: mirrorPixelSize,
            backingScaleFactor: backingScaleFactor
        ).width
    }

    static let switcherWidth: CGFloat = 44
    static let switcherContentGap: CGFloat = 10
    static let collapseButtonWidth: CGFloat = 36
    static let collapseContentGap: CGFloat = 6

    static func preferredTrayWidth(
        mirrorPixelSize: CGSize = TouchBarPreferences.mirrorPixelSize,
        backingScaleFactor: CGFloat = NSScreen.main?.backingScaleFactor ?? 2
    ) -> CGFloat {
        let full = preferredContentWidth(
            mirrorPixelSize: mirrorPixelSize,
            backingScaleFactor: backingScaleFactor
        )
        return max(
            full - switcherWidth - switcherContentGap,
            minimumContentWidth - switcherWidth - switcherContentGap
        )
    }

    static let totalUnits = quotaUnits + appsUnits
    static let quotaUnits = 6
    static let appsUnits = 4

    static let zoneDividerWidth: CGFloat = 1

    static let zoneContentInset: CGFloat = 6

    static let slotVerticalInset: CGFloat = 2

    static let trayTrailingSafeInset: CGFloat = 12

    static let quotaGroupMinimumWidth: CGFloat = 144

    static let quotaGroupTwoMetricMinimumWidth: CGFloat = 104
    static let quotaGroupSpacing: CGFloat = 4

    static func quotaGroupMinimumWidth(showsFiveHour: Bool) -> CGFloat {
        showsFiveHour ? quotaGroupMinimumWidth : quotaGroupTwoMetricMinimumWidth
    }

    static func trayZoneFrames(
        tray: NSRect
    ) -> (quota: NSRect, apps: NSRect) {
        let usableWidth = max(tray.width - trayTrailingSafeInset, 0)
        let quotaWidth = floor(
            usableWidth * CGFloat(quotaUnits) / CGFloat(totalUnits)
        )
        let appsWidth = max(usableWidth - quotaWidth, 0)
        let quota = NSRect(
            x: tray.minX,
            y: tray.minY,
            width: quotaWidth,
            height: tray.height
        )
        let apps = NSRect(
            x: quota.maxX,
            y: tray.minY,
            width: appsWidth,
            height: tray.height
        )
        return (quota, apps)
    }

    static func stripFrames(
        in bounds: NSRect
    ) -> (
        switcher: NSRect,
        collapse: NSRect,
        tray: NSRect,
        quota: NSRect,
        apps: NSRect
    ) {
        let height = min(
            WorkspaceTouchBarStyle.controlHeight,
            max(bounds.height, 1)
        )
        let y = bounds.midY - height / 2
        let inset = WorkspaceTouchBarStyle.canvasInset
        let switcher = NSRect(
            x: bounds.minX + inset,
            y: y,
            width: switcherWidth,
            height: height
        )
        let collapse = NSRect(x: switcher.maxX + switcherContentGap, y: y,
                              width: collapseButtonWidth, height: height)
        let trayX = collapse.maxX + collapseContentGap
        let trayWidth = max(
            bounds.maxX - inset - trayX,
            0
        )
        let tray = NSRect(
            x: trayX,
            y: y,
            width: trayWidth,
            height: height
        )
        let zones = trayZoneFrames(tray: tray)
        return (switcher, collapse, tray, zones.quota, zones.apps)
    }

    static func collapseFrame(in bounds: NSRect) -> NSRect {
        let height = min(WorkspaceTouchBarStyle.controlHeight, max(bounds.height, 1))
        return NSRect(x: bounds.minX + WorkspaceTouchBarStyle.canvasInset, y: bounds.midY - height / 2,
                      width: collapseButtonWidth, height: height)
    }

    static func trayFrame(in bounds: NSRect) -> NSRect {
        let height = min(
            WorkspaceTouchBarStyle.controlHeight,
            max(bounds.height, 1)
        )
        let inset = WorkspaceTouchBarStyle.canvasInset
        return NSRect(
            x: bounds.minX + inset + collapseButtonWidth + collapseContentGap,
            y: bounds.midY - height / 2,
            width: max(bounds.width - inset * 2 - collapseButtonWidth - collapseContentGap, 0),
            height: height
        )
    }

    static func customSlotCount(appCount: Int) -> Int {
        let count = max(0, min(appCount, CustomWorkspaceAppList.maxCount))
        return count == 0 ? 1 : count + 1
    }

    static func equalSlotWidth(
        regionWidth: CGFloat,
        slotCount: Int,
        spacing: CGFloat = WorkspaceTouchBarStyle.itemSpacing
    ) -> CGFloat {
        let count = max(slotCount, 1)
        let gaps = spacing * CGFloat(count - 1)
        return max(floor((regionWidth - gaps) / CGFloat(count)), 1)
    }

    static func slotFrames(
        in region: NSRect,
        slotCount: Int,
        spacing: CGFloat = WorkspaceTouchBarStyle.itemSpacing
    ) -> [NSRect] {
        let count = max(slotCount, 1)
        let slotHeight = max(region.height - 2, 1)
        let usable = NSRect(
            x: region.minX,
            y: region.midY - slotHeight / 2,
            width: region.width,
            height: slotHeight
        )
        let slotWidth = equalSlotWidth(
            regionWidth: usable.width,
            slotCount: count,
            spacing: spacing
        )
        return (0..<count).map { index in
            let x = usable.minX + CGFloat(index) * (slotWidth + spacing)
            return NSRect(
                x: x,
                y: usable.minY,
                width: slotWidth,
                height: usable.height
            )
        }
    }

    static func zoneContentRect(_ region: NSRect) -> NSRect {
        region.insetBy(dx: zoneContentInset, dy: 0)
    }

    static func quotaScrollArrangement(
        plateWidth: CGFloat,
        showsFiveHourPerGroup: [Bool]
    ) -> (groupWidths: [CGFloat], contentWidth: CGFloat, needsScroll: Bool) {
        let width = max(plateWidth, 0)
        let flags = showsFiveHourPerGroup
        if flags.isEmpty {
            return ([], width, false)
        }
        var widths = flags.map { hasShort in
            quotaGroupMinimumWidth(showsFiveHour: hasShort)
        }
        let spacing = CGFloat(flags.count - 1) * quotaGroupSpacing
        let contentMin = widths.reduce(0, +) + spacing
        if contentMin > width + 0.5 {
            return (widths, contentMin, true)
        }

        let extra = min(max(width - contentMin, 0) / CGFloat(flags.count), 12)
        for index in widths.indices {
            widths[index] += extra
        }
        return (widths, widths.reduce(0, +) + spacing, false)
    }

    static func quotaScrollArrangement(
        plateWidth: CGFloat,
        groupCount: Int
    ) -> (groupWidths: [CGFloat], contentWidth: CGFloat, needsScroll: Bool) {
        quotaScrollArrangement(
            plateWidth: plateWidth,
            showsFiveHourPerGroup: Array(repeating: true, count: max(groupCount, 0))
        )
    }

    static func regionFrames(
        in bounds: NSRect
    ) -> (
        quota: NSRect,
        apps: NSRect
    ) {
        trayZoneFrames(tray: bounds)
    }
}

enum WorkspaceTouchBarStyle {

    static let canvasInset: CGFloat = 4

    static let trayBackground = NSColor.black
    static let itemBackground = NSColor(
        red: 32 / 255,
        green: 39 / 255,
        blue: 49 / 255,
        alpha: 1
    )

    static let launcherBackground = NSColor(white: 0.105, alpha: 1)
    static let itemHighlightedBackground = NSColor.white.withAlphaComponent(0.22)
    static let itemHighlightBorderColor = NSColor.white.withAlphaComponent(0.32)
    static let dividerColor = NSColor(srgbRed: 41/255, green: 41/255, blue: 41/255, alpha: 1)
    static let primaryTextColor = NSColor(srgbRed: 245/255, green: 245/255, blue: 247/255, alpha: 1)
    static let secondaryTextColor = NSColor(srgbRed: 152/255, green: 152/255, blue: 157/255, alpha: 1)
    static let countdownColor = NSColor(srgbRed: 100/255, green: 210/255, blue: 1, alpha: 1)
    static let controlHeight: CGFloat = 30
    static let cornerRadius: CGFloat = 8
    static let trayCornerRadius: CGFloat = 8

    static let itemSpacing: CGFloat = 6
    static let horizontalPadding: CGFloat = 12
    static let imageTitleSpacing: CGFloat = 7
    static let iconWidth: CGFloat = 16
    static let appIconSize: CGFloat = 26
    static let agentIconSize: CGFloat = 16
    @MainActor
    static var titleFont: NSFont {
        NSFont.systemFont(ofSize: 12, weight: .semibold)
    }

    @MainActor
    static var secondaryFont: NSFont {
        NSFont.systemFont(ofSize: 10, weight: .regular)
    }

    @MainActor
    static let quotaValueFont = NSFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .semibold)

    @MainActor
    static var microFont: NSFont {
        NSFont.systemFont(ofSize: 9, weight: .medium)
    }

    static let balanceColor = NSColor(
        red: 120 / 255,
        green: 196 / 255,
        blue: 188 / 255,
        alpha: 1
    )

    static let failureSymbolName: String? = nil

    @MainActor
    static func symbol(
        named name: String?,
        accessibilityDescription: String
    ) -> NSImage? {
        guard let name else { return nil }
        return NSImage(
            systemSymbolName: name,
            accessibilityDescription: accessibilityDescription
        )?.withSymbolConfiguration(
            NSImage.SymbolConfiguration(pointSize: 11, weight: .medium)
        )
    }

    @MainActor
    static func providerIcon(for id: QuotaProviderID) -> NSImage? {
        bundledIcon(named: id.iconResourceName) ?? bundledIcon(named: "openusage")
    }

    @MainActor
    private static var bundledIcons: [String: NSImage] = [:]

    @MainActor
    static func bundledIcon(named name: String) -> NSImage? {
        if let cached = bundledIcons[name] { return cached }
        let packaged = Bundle.main.bundleURL.pathExtension == "app"
        let bundle = packaged ? Bundle.main : Bundle.module
        guard let url = bundle.url(forResource: name, withExtension: "svg", subdirectory: packaged ? "ProviderIcons" : nil),
              let image = NSImage(contentsOf: url) else { return nil }
        image.isTemplate = name != "antigravity"
        bundledIcons[name] = image
        return image
    }

    @MainActor
    private static let appIcons: NSCache<NSURL, NSImage> = {
        let cache = NSCache<NSURL, NSImage>()
        cache.countLimit = CustomWorkspaceAppList.maxCount
        return cache
    }()

    @MainActor
    static func customAppIcon(for app: CustomWorkspaceApp) -> NSImage? {
        let url: URL?
        if FileManager.default.fileExists(atPath: app.applicationPath) {
            url = app.applicationURL
        } else {
            url = app.bundleIdentifier.flatMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }
        }
        guard let url else {
            return NSImage(systemSymbolName: "app.dashed", accessibilityDescription: app.displayName)?
                .withSymbolConfiguration(.init(pointSize: appIconSize, weight: .medium))
        }
        let key = (url as NSURL).fileReferenceURL() ?? url
        if let icon = appIcons.object(forKey: key as NSURL) { return icon }
        let source = NSWorkspace.shared.icon(forFile: url.path)
        let pixels = Int(appIconSize * 2)
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ), let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return source }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        source.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels),
                    from: .zero, operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        bitmap.size = NSSize(width: appIconSize, height: appIconSize)
        let icon = NSImage(size: bitmap.size)
        icon.addRepresentation(bitmap)
        appIcons.setObject(icon, forKey: key as NSURL)
        return icon
    }

    @MainActor
    static func applyItemChrome(
        to layer: CALayer?,
        highlighted: Bool,
        enabled: Bool = true
    ) {
        let showHighlight = highlighted && enabled
        layer?.backgroundColor = showHighlight
            ? itemHighlightedBackground.cgColor
            : itemBackground.cgColor
        layer?.borderWidth = showHighlight ? 1 : 0
        layer?.borderColor = itemHighlightBorderColor.cgColor
        layer?.cornerCurve = .continuous
        layer?.cornerRadius = cornerRadius
    }
}

@MainActor
final class WorkspaceChromeButton: NSButton {
    enum Role { case standard, application, settings }
    var role: Role = .standard {
        didSet { refreshChrome() }
    }
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configureDefaults()
    }

    convenience init() {
        self.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func configureDefaults() {
        isBordered = false
        bezelStyle = .rounded
        setButtonType(.momentaryChange)
        wantsLayer = true
        layer?.masksToBounds = true
        font = WorkspaceTouchBarStyle.secondaryFont
        contentTintColor = WorkspaceTouchBarStyle.primaryTextColor
        WorkspaceTouchBarStyle.applyItemChrome(
            to: layer,
            highlighted: false,
            enabled: true
        )
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func layout() {
        super.layout()
        let scale = window?.backingScaleFactor
            ?? NSScreen.main?.backingScaleFactor
            ?? 2
        layer?.contentsScale = scale
    }

    override var isEnabled: Bool {
        didSet {
            alphaValue = isEnabled ? 1 : 0.72
            refreshChrome()
        }
    }

    override var isHighlighted: Bool {
        didSet { refreshChrome() }
    }

    override func highlight(_ flag: Bool) {
        super.highlight(flag)
        refreshChrome()
    }

    override func mouseDown(with event: NSEvent) {

        refreshChrome()
        super.mouseDown(with: event)
        refreshChrome()
    }

    func refreshChrome() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            WorkspaceTouchBarStyle.applyItemChrome(to: layer,
                                    highlighted: isHighlighted, enabled: isEnabled)
            if role != .standard && !isHighlighted {
                layer?.backgroundColor = WorkspaceTouchBarStyle.launcherBackground.cgColor
            }
        }
        if image?.isTemplate != false {
            let color = NSColor.white
            contentTintColor = role == .settings && !isHighlighted ? color.withAlphaComponent(0.65) : color
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        refreshChrome()
    }

    func configureTitleChrome(title: String, toolTip: String) {
        self.title = title
        self.toolTip = toolTip
        image = nil
        imagePosition = .noImage
        setAccessibilityLabel(title.isEmpty ? "打开设置" : title)
        refreshChrome()
    }
}

@MainActor
final class WorkspaceReturnItemView: NSView {
    var onActivate: (() -> Void)?
    var onWindowAttachmentChanged: ((Bool) -> Void)?

    private let button = NSButton()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        button.image = NSImage(
            systemSymbolName: "chevron.backward",
            accessibilityDescription: "返回 Touch Bar 镜像"
        )
        button.contentTintColor = NSColor.white
        button.isBordered = false
        button.bezelStyle = .texturedRounded
        button.imageScaling = .scaleProportionallyDown
        button.imagePosition = .imageOnly
        button.toolTip = "点击返回 Touch Bar 镜像"
        button.setAccessibilityLabel("返回 Touch Bar 镜像")
        button.target = self
        button.action = #selector(activate)
        button.translatesAutoresizingMaskIntoConstraints = false
        addSubview(button)
        NSLayoutConstraint.activate([
            button.leadingAnchor.constraint(equalTo: leadingAnchor),
            button.trailingAnchor.constraint(equalTo: trailingAnchor),
            button.topAnchor.constraint(equalTo: topAnchor),
            button.bottomAnchor.constraint(equalTo: bottomAnchor),
            button.widthAnchor.constraint(
                equalToConstant: WorkspaceTouchBarLayout.switcherWidth
            ),
            button.heightAnchor.constraint(
                equalToConstant: WorkspaceTouchBarStyle.controlHeight
            ),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        onWindowAttachmentChanged?(window != nil)
    }

    @objc private func activate() {
        onActivate?()
    }
}

@MainActor
final class WorkspaceTouchBarContentView: NSView {
    let collapseButton = NSButton()
    var onCollapse: (() -> Void)?
    private let trayView = NSView()
    private let quotaView: NSView
    private let customView: NSView
    private let zoneDivider = NSView()

    var onWindowAttachmentChanged: ((Bool) -> Void)?

    init(quotaView: NSView, customView: NSView) {
        self.quotaView = quotaView
        self.customView = customView
        super.init(frame: .zero)
        collapseButton.image = TouchBarGlyph.collapse
        collapseButton.isBordered = false
        collapseButton.contentTintColor = WorkspaceTouchBarStyle.secondaryTextColor
        collapseButton.imagePosition = .imageOnly
        collapseButton.target = self
        collapseButton.action = #selector(collapse)
        collapseButton.setAccessibilityLabel("隐藏 ToubarReplace")
        collapseButton.setAccessibilityIdentifier("ToubarReplace.TouchBar.Collapse")
        addSubview(collapseButton)

        setContentHuggingPriority(.defaultLow, for: .horizontal)
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        setContentHuggingPriority(.required, for: .vertical)
        setContentCompressionResistancePriority(.required, for: .vertical)

        trayView.wantsLayer = true
        trayView.layer?.backgroundColor =
            WorkspaceTouchBarStyle.trayBackground.cgColor
        trayView.layer?.cornerCurve = .continuous
        trayView.layer?.cornerRadius = WorkspaceTouchBarStyle.trayCornerRadius
        addSubview(trayView)

        addSubview(quotaView)
        addSubview(customView)
        zoneDivider.wantsLayer = true
        zoneDivider.layer?.backgroundColor = WorkspaceTouchBarStyle
            .dividerColor.cgColor
        addSubview(zoneDivider)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {

        NSSize(
            width: WorkspaceTouchBarLayout.preferredTrayWidth(),
            height: WorkspaceTouchBarStyle.controlHeight
        )
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        onWindowAttachmentChanged?(window != nil)
    }

    func setNeedsRegionLayout() {
        needsLayout = true
    }

    override func layout() {
        super.layout()
        guard bounds.width > 1, bounds.height > 1 else { return }

        let scale = window?.backingScaleFactor
            ?? NSScreen.main?.backingScaleFactor
            ?? 2
        trayView.layer?.contentsScale = scale

        let tray = WorkspaceTouchBarLayout.trayFrame(in: bounds)
        collapseButton.frame = WorkspaceTouchBarLayout.collapseFrame(in: bounds)
        trayView.frame = tray
        let zones = WorkspaceTouchBarLayout.trayZoneFrames(tray: tray)

        let quotaInner = WorkspaceTouchBarLayout.zoneContentRect(zones.quota)
        let plateHeight = max(
            tray.height - WorkspaceTouchBarLayout.slotVerticalInset * 2,
            22
        )
        quotaView.frame = NSRect(
            x: quotaInner.minX,
            y: tray.midY - plateHeight / 2,
            width: quotaInner.width,
            height: plateHeight
        )

        let appsInner = WorkspaceTouchBarLayout.zoneContentRect(zones.apps)
        customView.frame = NSRect(
            x: appsInner.minX,
            y: tray.minY,
            width: appsInner.width,
            height: tray.height
        )

        let dividerHeight: CGFloat = 18
        zoneDivider.frame = NSRect(
            x: floor(
                zones.apps.minX
                    - WorkspaceTouchBarLayout.zoneDividerWidth / 2
            ),
            y: floor(tray.midY - dividerHeight / 2),
            width: WorkspaceTouchBarLayout.zoneDividerWidth,
            height: dividerHeight
        )
        customView.needsLayout = true
        customView.layoutSubtreeIfNeeded()
        quotaView.needsLayout = true
        quotaView.layoutSubtreeIfNeeded()
    }

    @objc private func collapse() { onCollapse?() }
}

@MainActor
final class WorkspaceCustomAppsView: NSView {
    private let emptyButton = WorkspaceChromeButton()
    private let settingsButton = WorkspaceChromeButton()
    private var iconButtons: [WorkspaceChromeButton] = []
    private var apps: [CustomWorkspaceApp] = []
    private var slotViews: [NSView] = []
    var onOpenSettings: (() -> Void)?
    var onOpenCustomApp: ((CustomWorkspaceApp) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true

        emptyButton.configureTitleChrome(
            title: "管理应用",
            toolTip: "打开设置，在「应用」页管理固定应用"
        )
        emptyButton.target = self
        emptyButton.action = #selector(openSettings)
        addSubview(emptyButton)

        settingsButton.configureTitleChrome(
            title: "",
            toolTip: "打开设置，在「应用」页管理固定应用"
        )
        settingsButton.role = .settings
        settingsButton.image = NSImage(
            systemSymbolName: "gearshape",
            accessibilityDescription: "打开设置"
        )?.withSymbolConfiguration(
            NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        )
        settingsButton.imagePosition = .imageOnly
        settingsButton.imageScaling = .scaleProportionallyDown
        settingsButton.refreshChrome()
        settingsButton.target = self
        settingsButton.action = #selector(openSettings)
        addSubview(settingsButton)

        display(apps: WorkspacePreferences.customApps)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func display(apps: [CustomWorkspaceApp]) {
        let normalized = CustomWorkspaceAppList.normalized(apps)
        guard slotViews.isEmpty || self.apps != normalized else { return }
        self.apps = normalized
        iconButtons.forEach { $0.removeFromSuperview() }
        iconButtons.removeAll()

        if self.apps.isEmpty {
            emptyButton.isHidden = false
            settingsButton.isHidden = true
            slotViews = [emptyButton]
        } else {
            emptyButton.isHidden = true
            settingsButton.isHidden = false
            var views: [NSView] = []
            for (index, app) in self.apps.enumerated() {
                let button = makeAppButton(app: app, index: index)
                addSubview(button)
                iconButtons.append(button)
                views.append(button)
            }
            views.append(settingsButton)
            slotViews = views
        }
        needsLayout = true
        superview?.needsLayout = true
    }

    var slotFramesForValidation: [NSRect] { slotViews.map(\.frame) }

    var settingsButtonFrame: NSRect {
        settingsButton.isHidden ? .zero : settingsButton.frame
    }

    func layoutEqualSlots(in region: NSRect) {
        guard region.width > 1, region.height > 1, !slotViews.isEmpty else {
            return
        }
        let slots = WorkspaceTouchBarLayout.slotFrames(
            in: region,
            slotCount: slotViews.count
        )
        for (index, view) in slotViews.enumerated() where index < slots.count {
            view.frame = slots[index]
        }
    }

    override func layout() {
        super.layout()
        layoutEqualSlots(in: bounds)
    }

    private func makeAppButton(
        app: CustomWorkspaceApp,
        index: Int
    ) -> WorkspaceChromeButton {
        let button = WorkspaceChromeButton()
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleProportionallyDown
        button.role = .application
        button.image = WorkspaceTouchBarStyle.customAppIcon(for: app)
        button.contentTintColor = nil
        button.toolTip = "打开 \(app.displayName)"
        button.setAccessibilityLabel(app.displayName)
        button.tag = index
        button.target = self
        button.action = #selector(openCustomApp(_:))
        return button
    }

    @objc private func openSettings() {
        onOpenSettings?()
    }

    @objc private func openCustomApp(_ sender: NSButton) {
        guard apps.indices.contains(sender.tag) else { return }
        onOpenCustomApp?(apps[sender.tag])
    }
}

@MainActor
final class QuotaMetricView: NSView {
    let caption = NSTextField(labelWithString: "")
    let value = NSTextField(labelWithString: "")

    override init(frame: NSRect) {
        super.init(frame: frame)
        caption.font = WorkspaceTouchBarStyle.microFont
        caption.textColor = WorkspaceTouchBarStyle.secondaryTextColor
        value.font = WorkspaceTouchBarStyle.quotaValueFont
        for field in [caption, value] {
            field.alignment = .center
            field.lineBreakMode = .byClipping
            addSubview(field)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func display(_ metric: QuotaMetric, color: NSColor = WorkspaceTouchBarStyle.primaryTextColor) {
        caption.stringValue = metric.caption
        value.stringValue = metric.valueText
        value.textColor = metric.isAvailable ? color : WorkspaceTouchBarStyle.secondaryTextColor
    }

    override func layout() {
        super.layout()
        let mid = floor(bounds.midY)
        caption.frame = NSRect(x: 0, y: mid, width: bounds.width, height: 13)
        value.frame = NSRect(x: 0, y: mid - 13, width: bounds.width, height: 13)
    }
}

@MainActor
final class QuotaProviderGroupView: NSView {
    private let iconView = NSImageView()
    private let separator = CALayer()
    private let fiveHourView = QuotaMetricView()
    private let weeklyView = QuotaMetricView()
    private let resetView = QuotaMetricView()
    private(set) var state: QuotaProviderGroupState?
    var hasPrecedingGroup = false {
        didSet { separator.isHidden = !hasPrecedingGroup }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerCurve = .continuous
        layer?.backgroundColor = NSColor.clear.cgColor
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.contentTintColor = WorkspaceTouchBarStyle.primaryTextColor
        addSubview(iconView)
        separator.backgroundColor = WorkspaceTouchBarStyle.dividerColor.cgColor
        separator.actions = ["position": NSNull(), "bounds": NSNull(), "hidden": NSNull()]
        separator.isHidden = true
        layer?.addSublayer(separator)
        addSubview(fiveHourView)
        addSubview(weeklyView)
        addSubview(resetView)
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func display(_ state: QuotaProviderGroupState) {
        self.state = state
        iconView.image = WorkspaceTouchBarStyle.providerIcon(for: state.provider)
        toolTip = state.tooltip
        setAccessibilityLabel(state.tooltip)
        fiveHourView.isHidden = state.balance != nil || !state.fiveHour.isAvailable
        resetView.isHidden = state.balance != nil
        if let balance = state.balance {
            weeklyView.display(QuotaMetric(caption: balance.caption, value: balance.valueText),
                               color: WorkspaceTouchBarStyle.balanceColor)
        } else {
            fiveHourView.display(state.fiveHour)
            weeklyView.display(state.weekly)
            resetView.display(state.reset, color: WorkspaceTouchBarStyle.countdownColor)
        }
        needsLayout = true
    }

    override func layout() {
        super.layout()
        let size = WorkspaceTouchBarStyle.agentIconSize
        let y = floor(bounds.midY - size / 2)
        separator.frame = CGRect(x: 0, y: y, width: 1, height: size)
        iconView.frame = NSRect(x: 4, y: y, width: size, height: size)
        var area = NSRect(x: iconView.frame.maxX, y: 0, width: max(0, bounds.width - iconView.frame.maxX),
                          height: bounds.height)
        if !resetView.isHidden {
            let resetWidth = max(48, floor(area.width * 0.40))
            (resetView.frame, area) = area.divided(atDistance: resetWidth, from: .maxXEdge)
        }
        if !fiveHourView.isHidden {
            (fiveHourView.frame, area) = area.divided(atDistance: floor(area.width / 2), from: .minXEdge)
        }
        if resetView.isHidden { area.size.width = min(area.width, max(58, weeklyView.value.intrinsicContentSize.width + 2)) }
        weeklyView.frame = area
    }
}

@MainActor
final class QuotaPlateView: NSView {
    private let emptyLabel = NSTextField(labelWithString: "暂无用量数据")
    private let scrollView = NSScrollView()
    private let documentView = NSView()
    private(set) var groupViews: [QuotaProviderGroupView] = []
    private var state: QuotaBoardState?
    private var leadingProvider: QuotaProviderID?
    private var pendingScrollReset = false
    private(set) var contentWidth: CGFloat = 0
    private(set) var needsHorizontalScroll = false
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = true
        emptyLabel.font = WorkspaceTouchBarStyle.secondaryFont
        emptyLabel.textColor = WorkspaceTouchBarStyle.secondaryTextColor
        emptyLabel.isBezeled = false
        emptyLabel.drawsBackground = false
        emptyLabel.isEditable = false
        emptyLabel.isSelectable = false
        emptyLabel.alignment = .center
        emptyLabel.lineBreakMode = .byClipping
        addSubview(emptyLabel)

        scrollView.drawsBackground = false
        scrollView.backgroundColor = .clear
        scrollView.borderType = .noBorder
        scrollView.hasHorizontalScroller = false
        scrollView.hasVerticalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.verticalScrollElasticity = .none
        scrollView.horizontalScrollElasticity = .allowed
        scrollView.usesPredominantAxisScrolling = true
        scrollView.automaticallyAdjustsContentInsets = false
        scrollView.contentInsets = NSEdgeInsets()
        scrollView.scrollerInsets = NSEdgeInsets()
        scrollView.allowedTouchTypes = [.direct, .indirect]
        scrollView.contentView.drawsBackground = false
        scrollView.contentView.backgroundColor = .clear
        documentView.wantsLayer = true
        scrollView.documentView = documentView
        addSubview(scrollView)

        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel("订阅额度")
        display(.empty)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func display(_ state: QuotaBoardState) {
        guard self.state != state else { return }
        self.state = state
        let newLeading = state.groups.first?.provider
        if newLeading != leadingProvider {
            pendingScrollReset = true
            leadingProvider = newLeading
        }
        var retainedViews = Dictionary(uniqueKeysWithValues: groupViews.compactMap { view in
            view.state.map { ($0.provider, view) }
        })
        groupViews.removeAll(keepingCapacity: true)
        emptyLabel.isHidden = !state.isEmpty
        scrollView.isHidden = state.isEmpty
        toolTip = state.isEmpty ? "请检查「设置 → 用量」中的订阅和 OpenUsage 数据" : nil
        for group in state.groups {
            let view = retainedViews.removeValue(forKey: group.provider) ?? QuotaProviderGroupView()
            if view.state != group { view.display(group) }
            view.hasPrecedingGroup = !groupViews.isEmpty
            if view.superview == nil { documentView.addSubview(view) }
            groupViews.append(view)
        }
        retainedViews.values.forEach { $0.removeFromSuperview() }
        needsLayout = true
    }

    override func layout() {
        super.layout()
        guard bounds.width > 1, bounds.height > 1 else { return }
        emptyLabel.frame = bounds
        scrollView.frame = bounds
        guard !groupViews.isEmpty else {
            contentWidth = bounds.width
            needsHorizontalScroll = false
            documentView.frame = NSRect(
                x: 0,
                y: 0,
                width: bounds.width,
                height: bounds.height
            )
            return
        }
        let previousOffset = pendingScrollReset
            ? 0
            : scrollView.contentView.bounds.origin.x
        pendingScrollReset = false
        let showsFiveHour = groupViews.map {
            $0.state?.fiveHour.isAvailable != false
        }
        let arrangement = WorkspaceTouchBarLayout.quotaScrollArrangement(
            plateWidth: bounds.width,
            showsFiveHourPerGroup: showsFiveHour
        )
        contentWidth = arrangement.contentWidth
        needsHorizontalScroll = arrangement.needsScroll
        scrollView.horizontalScrollElasticity = arrangement.needsScroll
            ? .allowed
            : .none
        documentView.frame = NSRect(
            x: 0,
            y: 0,
            width: contentWidth,
            height: bounds.height
        )
        var x: CGFloat = 0
        let spacing = WorkspaceTouchBarLayout.quotaGroupSpacing
        for (index, view) in groupViews.enumerated() {
            let groupWidth = index < arrangement.groupWidths.count
                ? arrangement.groupWidths[index]
                : WorkspaceTouchBarLayout.quotaGroupMinimumWidth
            view.frame = NSRect(
                x: x,
                y: 0,
                width: groupWidth,
                height: bounds.height
            )
            x += groupWidth + spacing
        }
        let offset = min(max(previousOffset, 0), max(contentWidth - bounds.width, 0))
        if scrollView.contentView.bounds.minX != offset {
            scrollView.contentView.scroll(to: NSPoint(x: offset, y: 0))
        }
    }
}

enum WorkspaceTouchBarPresentationError: LocalizedError {
    case unavailable

    var errorDescription: String? {
        switch self {
        case .unavailable:
            return "当前系统不支持替换物理 Touch Bar"
        }
    }
}

enum WorkspacePresentationModeDismissalAction: Equatable {
    case preserveCurrent
    case set(String)
    case remove
}

enum WorkspacePresentationModePolicy {
    static func dismissalAction(
        currentMode: String?,
        workspaceMode: String,
        previousMode: String?,
        hadPreviousMode: Bool
    ) -> WorkspacePresentationModeDismissalAction {
        guard currentMode == workspaceMode else {
            return .preserveCurrent
        }

        if hadPreviousMode, let previousMode {
            return .set(previousMode)
        }
        return .remove
    }
}

@MainActor
final class WorkspaceTouchBarController: NSObject, NSTouchBarDelegate {
    private enum ItemIdentifier {
        static let back = NSTouchBarItem.Identifier(
            "com.toubarreplace.workspace.back"
        )
        static let content = NSTouchBarItem.Identifier(
            "com.toubarreplace.workspace.content"
        )
    }

    private let touchBar = NSTouchBar()
    private let quotaPlate = QuotaPlateView(frame: .zero)
    private let customAppsView = WorkspaceCustomAppsView()
    private let returnView = WorkspaceReturnItemView()
    private lazy var contentView = WorkspaceTouchBarContentView(
        quotaView: quotaPlate,
        customView: customAppsView
    )
    private var contentSizeConstraints: (
        minimum: NSLayoutConstraint, preferred: NSLayoutConstraint, maximum: NSLayoutConstraint
    )?
    private var previousPresentationMode: String?
    private var hadPreviousPresentationMode = false
    private lazy var recovery = TouchBarPresentationRecovery { [weak self] in
        guard let self, self.isPresented else { return true }
        guard self.contentView.window == nil || self.returnView.window == nil else { return true }
        if TouchBarPresentationPreferences.currentMode != WorkspaceTouchBarLayout.presentationMode {
            self.dismiss()
            self.onPresentationInterrupted?()
            return true
        }
        TBRDismissSystemModalTouchBar(self.touchBar)
        TBRPresentSystemModalTouchBar(self.touchBar, WorkspaceTouchBarLayout.placement)
        return self.contentView.window != nil && self.returnView.window != nil
    }
    private(set) var isPresented = false

    var onOpenSettings: (() -> Void)?
    var onOpenCustomApp: ((CustomWorkspaceApp) -> Void)?
    var onPresentationInterrupted: (() -> Void)?
    var onToggleWorkspace: (() -> Void)?
    var onCollapse: (() -> Void)?

    override init() {
        super.init()
        touchBar.delegate = self

        touchBar.escapeKeyReplacementItemIdentifier = ItemIdentifier.back
        touchBar.defaultItemIdentifiers = [ItemIdentifier.content]
        touchBar.principalItemIdentifier = ItemIdentifier.content
        touchBar.customizationAllowedItemIdentifiers = []

        contentView.onWindowAttachmentChanged = { [weak self] attached in
            self?.handleWindowAttachmentChanged(attached)
        }
        contentView.onCollapse = { [weak self] in self?.onCollapse?() }
        returnView.onActivate = { [weak self] in
            self?.onToggleWorkspace?()
        }
        returnView.onWindowAttachmentChanged = { [weak self] attached in
            self?.handleWindowAttachmentChanged(attached)
        }

        customAppsView.onOpenSettings = { [weak self] in
            self?.onOpenSettings?()
        }
        customAppsView.onOpenCustomApp = { [weak self] app in
            self?.onOpenCustomApp?(app)
        }

    }

    func reloadCustomAppsFromPreferences() {
        customAppsView.display(apps: WorkspacePreferences.customApps)
        contentView.setNeedsRegionLayout()
    }

    func present() throws {
        guard !isPresented else { return }
        guard TBRCanPresentSystemModalTouchBar() else {
            throw WorkspaceTouchBarPresentationError.unavailable
        }

        let storedMode = TouchBarPresentationModeGuard.beginOverride(
            currentMode: TouchBarPresentationPreferences.currentMode,
            overrideMode: WorkspaceTouchBarLayout.presentationMode
        )
        hadPreviousPresentationMode = storedMode != nil
        previousPresentationMode = storedMode
        isPresented = true
        TBRSetSystemModalShowsCloseBoxWhenFrontMost(false)
        TBRPresentSystemModalTouchBar(
            touchBar,
            WorkspaceTouchBarLayout.placement
        )
        TouchBarPresentationPreferences.setCurrentMode(
            WorkspaceTouchBarLayout.presentationMode
        )
        recovery.schedule()
    }

    func dismiss() {
        guard isPresented else { return }
        isPresented = false
        recovery.cancel()
        let dismissalAction = WorkspacePresentationModePolicy.dismissalAction(
            currentMode: TouchBarPresentationPreferences.currentMode,
            workspaceMode: WorkspaceTouchBarLayout.presentationMode,
            previousMode: previousPresentationMode,
            hadPreviousMode: hadPreviousPresentationMode
        )
        switch dismissalAction {
        case .preserveCurrent:
            break
        case let .set(mode):
            TouchBarPresentationPreferences.setCurrentMode(mode)
        case .remove:
            TouchBarPresentationPreferences.setCurrentMode(nil)
        }
        TouchBarPresentationModeGuard.endOverride()
        TBRDismissSystemModalTouchBar(touchBar)
        TBRSetSystemModalShowsCloseBoxWhenFrontMost(true)
        previousPresentationMode = nil
        hadPreviousPresentationMode = false
    }

    func showQuota(_ state: QuotaBoardState) {
        quotaPlate.display(state)
    }

    func touchBar(
        _ touchBar: NSTouchBar,
        makeItemForIdentifier identifier: NSTouchBarItem.Identifier
    ) -> NSTouchBarItem? {
        switch identifier {
        case ItemIdentifier.back:
            let item = NSCustomTouchBarItem(identifier: identifier)
            item.customizationLabel = "返回镜像"
            item.view = returnView
            return item
        case ItemIdentifier.content:
            let item = NSCustomTouchBarItem(identifier: identifier)
            item.customizationLabel = "Workspace"
            updateContentSizeConstraints()
            item.view = contentView
            return item
        default:
            return nil
        }
    }

    func reconcilePresentation() {
        guard isPresented else { return }
        recovery.schedule()
    }

    private func updateContentSizeConstraints() {
        let preferredWidthValue = WorkspaceTouchBarLayout.preferredTrayWidth()
        let minimumWidthValue = min(WorkspaceTouchBarLayout.minimumContentWidth, preferredWidthValue)
        if let constraints = contentSizeConstraints {
            constraints.minimum.constant = minimumWidthValue
            constraints.preferred.constant = preferredWidthValue
            constraints.maximum.constant = preferredWidthValue
            return
        }
        contentView.heightAnchor.constraint(
            equalToConstant: WorkspaceTouchBarStyle.controlHeight
        ).isActive = true
        let minWidth = contentView.widthAnchor.constraint(greaterThanOrEqualToConstant: minimumWidthValue)
        minWidth.priority = .defaultHigh
        let preferredWidth = contentView.widthAnchor.constraint(equalToConstant: preferredWidthValue)
        preferredWidth.priority = .defaultLow
        let maxWidth = contentView.widthAnchor.constraint(lessThanOrEqualToConstant: preferredWidthValue)
        maxWidth.priority = .required
        NSLayoutConstraint.activate([minWidth, preferredWidth, maxWidth])
        contentSizeConstraints = (minWidth, preferredWidth, maxWidth)
    }

    private func handleWindowAttachmentChanged(_ attached: Bool) {
        reconcilePresentation()
    }

}
