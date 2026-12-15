import AppKit
import ImageIO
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
        var widths = flags.map { quotaGroupMinimumWidth(showsFiveHour: $0) }
        let spacing = CGFloat(flags.count - 1) * quotaGroupSpacing
        let contentMin = widths.reduce(0, +) + spacing
        if contentMin > width + 0.5 {
            return (widths, contentMin, true)
        }

        let columns = flags.map { $0 ? CGFloat(3) : CGFloat(2) }
        let extra = min(max(width - contentMin, 0) / columns.reduce(0, +), 28)
        for index in widths.indices {
            widths[index] += extra * columns[index]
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

    static let itemHighlightedBackground = NSColor.white.withAlphaComponent(0.22)
    static let itemHighlightBorderColor = NSColor.white.withAlphaComponent(0.32)
    static let dividerColor = NSColor(srgbRed: 41/255, green: 41/255, blue: 41/255, alpha: 1)
    static let primaryTextColor = NSColor(srgbRed: 245/255, green: 245/255, blue: 247/255, alpha: 1)
    static let secondaryTextColor = NSColor(srgbRed: 152/255, green: 152/255, blue: 157/255, alpha: 1)
    static let amberAccent = NSColor(srgbRed: 1, green: 179/255, blue: 64/255, alpha: 1)
    static let countdownColor = NSColor(srgbRed: 100/255, green: 210/255, blue: 1, alpha: 1)
    static let controlHeight: CGFloat = 30
    static let cornerRadius: CGFloat = 8
    static let trayCornerRadius: CGFloat = 8

    static let itemSpacing: CGFloat = 6
    static let horizontalPadding: CGFloat = 12
    static let imageTitleSpacing: CGFloat = 7
    static let iconWidth: CGFloat = 16
    static let appIconSize: CGFloat = 26
    static let agentIconSize: CGFloat = 22
    @MainActor
    static var titleFont: NSFont {
        NSFont.systemFont(ofSize: 12, weight: .semibold)
    }

    @MainActor
    static var secondaryFont: NSFont {
        NSFont.systemFont(ofSize: 10, weight: .regular)
    }

    @MainActor
    static let quotaValueFont: NSFont = {
        let base = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        return base.fontDescriptor.withDesign(.rounded)
            .flatMap { NSFont(descriptor: $0, size: 11) } ?? base
    }()

    @MainActor
    static var microFont: NSFont {
        NSFont.systemFont(ofSize: 8.5, weight: .medium)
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
    static func providerIcon(for id: QuotaProviderID, foregroundColor: NSColor = primaryTextColor) -> NSImage? {
        if let resourceName = id.iconResourceName,
            let bundled = bundledIcon(named: resourceName)
        {
            return bundled
        }
        return NSImage(
            systemSymbolName: id.placeholderSymbolName,
            accessibilityDescription: id.displayName
        )?.withSymbolConfiguration(
            NSImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
                .applying(.init(paletteColors: [foregroundColor]))
        )
    }

    @MainActor
    private static var bundledIcons: [String: NSImage] = [:]

    @MainActor
    static func bundledIcon(named resourceName: String) -> NSImage? {
        if let cached = bundledIcons[resourceName] { return cached }
        var candidates: [URL?] = [
            Bundle.main.url(
                forResource: resourceName,
                withExtension: "png",
                subdirectory: "AgentIcons"
            ),
            Bundle.main.resourceURL?
                .appendingPathComponent("AgentIcons", isDirectory: true)
                .appendingPathComponent("\(resourceName).png"),
        ]

        if let exeDir = Bundle.main.executableURL?.deletingLastPathComponent() {
            let spmBundle = exeDir.appendingPathComponent(
                "ToubarReplace_ToubarReplace.bundle",
                isDirectory: true
            )
            candidates.append(
                spmBundle.appendingPathComponent("\(resourceName).png")
            )
            candidates.append(
                spmBundle
                    .appendingPathComponent("AgentIcons", isDirectory: true)
                    .appendingPathComponent("\(resourceName).png")
            )
        }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(agentIconSize * 2),
        ] as CFDictionary
        for candidate in candidates {
            guard let url = candidate,
                  FileManager.default.fileExists(atPath: url.path),
                  let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options)
            else { continue }
            let image = NSImage(cgImage: thumbnail, size: NSSize(width: agentIconSize, height: agentIconSize))
            image.isTemplate = false
            bundledIcons[resourceName] = image
            return image
        }
        return nil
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
                layer?.backgroundColor = NSColor.clear.cgColor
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
        collapseButton.bezelStyle = .rounded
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
    private let valueLabel = NSTextField(labelWithString: "")
    private let caption = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        valueLabel.alignment = .center
        valueLabel.lineBreakMode = .byClipping
        addSubview(valueLabel)
        caption.font = WorkspaceTouchBarStyle.microFont
        caption.textColor = WorkspaceTouchBarStyle.secondaryTextColor
        caption.alignment = .center
        caption.lineBreakMode = .byClipping
        addSubview(caption)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func display(_ metric: QuotaMetric, color: NSColor? = nil) {
        let secondary = WorkspaceTouchBarStyle.secondaryTextColor
        let primary = color ?? (WorkspaceTouchBarStyle.primaryTextColor)
        caption.stringValue = metric.caption
        caption.textColor = metric.isHighlighted ? WorkspaceTouchBarStyle.amberAccent : secondary
        let foreground = metric.isHighlighted ? WorkspaceTouchBarStyle.amberAccent : (metric.isAvailable ? primary : secondary)
        valueLabel.attributedStringValue = formattedValue(metric.valueText, color: foreground)
    }

    private func formattedValue(_ value: String, color: NSColor) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let text = NSMutableAttributedString(string: value, attributes: [
            .paragraphStyle: paragraph,
            .font: WorkspaceTouchBarStyle.quotaValueFont,
            .foregroundColor: color,
        ])
        for (index, character) in value.utf16.enumerated() {
            if character == 37 || character == 100 || character == 104 || character == 109 {
                text.addAttributes([
                    .font: NSFont.systemFont(ofSize: 9, weight: .regular),
                    .foregroundColor: color.withAlphaComponent(0.7),
                ], range: NSRange(location: index, length: 1))
            }
        }
        return text
    }

    private static let captionHeight: CGFloat = 10

    override func layout() {
        super.layout()
        let captionHeight = Self.captionHeight
        caption.frame = NSRect(x: 0, y: 0, width: bounds.width, height: captionHeight)
        valueLabel.frame = NSRect(
            x: 0,
            y: captionHeight,
            width: bounds.width,
            height: max(bounds.height - captionHeight, 12)
        )
    }

}

@MainActor
final class QuotaProviderGroupView: NSView {
    private let iconView = NSImageView()
    private let separator = CALayer()
    var followsOrdinaryGroup = false {
        didSet { updateSeparator() }
    }

    private func updateSeparator() {
        separator.isHidden = !followsOrdinaryGroup || state?.isRecommended == true
    }

    private let fiveHourView = QuotaMetricView()
    private let weeklyView = QuotaMetricView()
    private let resetView = QuotaMetricView()
    private(set) var state: QuotaProviderGroupState?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.cornerCurve = .continuous
        layer?.cornerRadius = WorkspaceTouchBarStyle.cornerRadius
        layer?.backgroundColor = NSColor.clear.cgColor
        iconView.imageScaling = .scaleProportionallyDown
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
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func display(_ state: QuotaProviderGroupState) {
        self.state = state
        iconView.image = WorkspaceTouchBarStyle.providerIcon(
            for: state.provider,
            foregroundColor: WorkspaceTouchBarStyle.primaryTextColor
        )
        iconView.contentTintColor = WorkspaceTouchBarStyle.primaryTextColor
        resetView.isHidden = state.balance != nil
        if let balance = state.balance {
            fiveHourView.isHidden = true
            weeklyView.display(QuotaMetric(caption: balance.caption,
                                           value: balance.valueText, isHighlighted: false),
                              color: WorkspaceTouchBarStyle.balanceColor)
            toolTip = state.tooltip
            setAccessibilityLabel("\(state.title) 额度，\(balance.caption) \(balance.valueText)")
            refreshChrome()
            needsLayout = true
            return
        }

        fiveHourView.isHidden = !state.fiveHour.isAvailable
        if state.fiveHour.isAvailable {
            fiveHourView.display(state.fiveHour)
        }
        weeklyView.display(state.weekly)
        resetView.display(state.reset, color: WorkspaceTouchBarStyle.countdownColor)
        toolTip = state.tooltip
        setAccessibilityLabel("\(state.title) 额度")
        refreshChrome()
        needsLayout = true
    }

    override func layout() {
        super.layout()
        let scale = window?.backingScaleFactor
            ?? NSScreen.main?.backingScaleFactor
            ?? 2
        layer?.contentsScale = scale
        guard bounds.width > 1, bounds.height > 1 else { return }

        separator.frame = CGRect(x: 0, y: floor((bounds.height - 16) / 2), width: 1, height: 16)
        let pad: CGFloat = 6
        let iconSize = min(WorkspaceTouchBarStyle.agentIconSize - 2, bounds.height - 6)
        iconView.frame = NSRect(
            x: pad,
            y: floor((bounds.height - iconSize) / 2),
            width: iconSize,
            height: iconSize
        )
        let start = iconView.frame.maxX + 2
        let width = max(bounds.width - start - 4, 24)
        let height = min(bounds.height, 24)
        let visible = [fiveHourView, weeklyView, resetView].filter { !$0.isHidden }
        let column = floor(width / CGFloat(visible.count))
        for (index, view) in visible.enumerated() {
            let offset = CGFloat(index) * column
            view.frame = NSRect(x: start + offset, y: floor((bounds.height - height) / 2),
                                width: index == visible.count - 1 ? width - offset : column, height: height)
        }
    }

    private func refreshChrome() {
        updateSeparator()
        layer?.borderWidth = state?.isRecommended == true ? 1 : 0
        layer?.borderColor = WorkspaceTouchBarStyle.amberAccent.withAlphaComponent(0.7).cgColor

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
            view.followsOrdinaryGroup = groupViews.last?.state?.isRecommended == false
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
    private let quotaPlate = QuotaPlateView()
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
