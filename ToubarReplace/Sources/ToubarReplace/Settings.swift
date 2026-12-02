import AppKit

enum TouchBarDisplayPosition: String, CaseIterable {
    case bottom
    case top
    case center

    case lastSaved

    case custom

    var title: String {
        switch self {
        case .bottom:
            return "底部（默认）"
        case .top:
            return "顶部"
        case .center:
            return "屏幕中央"
        case .lastSaved:
            return "上次关闭时的位置"
        case .custom:
            return "自定义坐标"
        }
    }

    var usesCustomTopLeft: Bool {
        self == .custom
    }

    var restoresAutosavedFrame: Bool {
        self == .lastSaved
    }
}

enum TouchBarPreferences {
    static let glassThemeKey = "ToubarReplace.glassThemeEnabled"

    static var glassThemeEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: glassThemeKey) }
        set { UserDefaults.standard.set(newValue, forKey: glassThemeKey) }
    }

    static let desktopThemeKey = "ToubarReplace.desktopTheme"

    static var desktopTheme: DesktopTheme {
        get {
            if let raw = UserDefaults.standard.string(forKey: desktopThemeKey),
               let theme = DesktopTheme(rawValue: raw) {
                return theme
            }
            return glassThemeEnabled ? .glass : .black
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: desktopThemeKey)
            glassThemeEnabled = newValue == .glass
        }
    }

    private static let positionKey = "ToubarReplace.displayPosition"
    private static let widthPixelsKey = "ToubarReplace.widthPixels"
    private static let heightPixelsKey = "ToubarReplace.heightPixels"
    private static let customTopLeftXKey = "ToubarReplace.customTopLeftX"
    private static let customTopLeftYKey = "ToubarReplace.customTopLeftY"

    static let mirrorWindowAutosaveName = "ToubarReplaceMirrorWindow"
    static let settingsWindowAutosaveName = "ToubarReplaceSettingsWindow"

    private static let legacyDefaultMirrorPixelSize = CGSize(
        width: 2_008,
        height: 60
    )
    static let defaultMirrorPixelSize = CGSize(width: 2_300, height: 70)

    static var displayPosition: TouchBarDisplayPosition {
        get {
            guard
                let rawValue = UserDefaults.standard.string(forKey: positionKey),
                let position = TouchBarDisplayPosition(rawValue: rawValue)
            else {
                return .bottom
            }
            return position
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: positionKey)
        }
    }


    static var hasCustomTopLeft: Bool {
        UserDefaults.standard.object(forKey: customTopLeftXKey) != nil
            && UserDefaults.standard.object(forKey: customTopLeftYKey) != nil
    }



    static var customTopLeft: CGPoint {
        get {
            CGPoint(
                x: UserDefaults.standard.double(forKey: customTopLeftXKey),
                y: UserDefaults.standard.double(forKey: customTopLeftYKey)
            )
        }
        set {
            UserDefaults.standard.set(newValue.x, forKey: customTopLeftXKey)
            UserDefaults.standard.set(newValue.y, forKey: customTopLeftYKey)
        }
    }

    static var mirrorPixelSize: CGSize {
        get {
            let width = UserDefaults.standard.double(forKey: widthPixelsKey)
            let height = UserDefaults.standard.double(forKey: heightPixelsKey)
            guard width > 0, height > 0 else {
                return defaultMirrorPixelSize
            }
            if width == legacyDefaultMirrorPixelSize.width,
                height == legacyDefaultMirrorPixelSize.height
            {
                return defaultMirrorPixelSize
            }
            return CGSize(width: width, height: height)
        }
        set {
            UserDefaults.standard.set(
                max(newValue.width.rounded(), 1),
                forKey: widthPixelsKey
            )
            UserDefaults.standard.set(
                max(newValue.height.rounded(), 1),
                forKey: heightPixelsKey
            )
        }
    }
}

private final class SettingsDocumentView: NSView {
    override var isFlipped: Bool { true }
}

private final class SettingsGroupView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        let outline = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 12, yRadius: 12)
        NSColor.controlBackgroundColor.setFill()
        outline.fill()
        NSColor.separatorColor.setStroke()
        outline.lineWidth = 0.5
        outline.stroke()
    }
}

@MainActor
private final class SettingsPageController: NSViewController {
    private let makeSections: () -> [NSView]
    private let refresh: () -> Void

    init(makeSections: @escaping () -> [NSView], refresh: @escaping () -> Void) {
        self.makeSections = makeSections
        self.refresh = refresh
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func loadView() {
        let document = SettingsDocumentView()
        document.translatesAutoresizingMaskIntoConstraints = false
        let stack = SettingsForm.fullWidthStack(makeSections(), spacing: 24)
        stack.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(stack)

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.documentView = document
        NSLayoutConstraint.activate([
            document.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            document.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
            stack.topAnchor.constraint(equalTo: document.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: document.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -24),
        ])
        view = scroll
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        refresh()
    }
}

@MainActor
private enum SettingsForm {
    static func fullWidthStack(_ views: [NSView], spacing: CGFloat) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = spacing
        for view in views {
            view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        return stack
    }

    static func row(_ title: String, control: NSView) -> NSStackView {
        let label = NSTextField(labelWithString: title)
        let row = NSStackView()
        row.orientation = .horizontal
        row.alignment = .centerY
        row.distribution = .gravityAreas
        row.spacing = 12
        row.addView(label, in: .leading)
        row.addView(control, in: .trailing)
        if let control = control as? NSControl { control.setAccessibilityLabel(title) }
        return row
    }

    static func controls(_ views: [NSView]) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 6
        stack.setHuggingPriority(.required, for: .horizontal)
        return stack
    }

    static func section(_ title: String, symbol: String, rows: [NSView]) -> NSStackView {
        let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
        icon.symbolConfiguration = .init(pointSize: 15, weight: .medium)
        icon.contentTintColor = .controlAccentColor
        icon.setAccessibilityElement(false)
        let heading = NSTextField(labelWithString: title)
        heading.font = .systemFont(ofSize: 16, weight: .semibold)
        let header = controls([icon, heading])
        header.spacing = 8

        var items = [NSView]()
        for row in rows {
            if !items.isEmpty {
                let separator = NSBox()
                separator.boxType = .separator
                items.append(separator)
            }
            items.append(row)
        }
        let fields = fullWidthStack(items, spacing: 10)
        let box = SettingsGroupView()
        fields.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(fields)
        NSLayoutConstraint.activate([
            fields.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
            fields.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -14),
            fields.topAnchor.constraint(equalTo: box.topAnchor, constant: 12),
            fields.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -12),
        ])
        let section = NSStackView(views: [header, box])
        section.orientation = .vertical
        section.alignment = .leading
        section.spacing = 9
        box.widthAnchor.constraint(equalTo: section.widthAnchor).isActive = true
        return section
    }
}

@MainActor
final class TouchBarSettingsWindowController: NSWindowController,
    NSWindowDelegate
{
    private let positionPopup: NSPopUpButton
    private let originXField: NSTextField
    private let originYField: NSTextField
    private let switcherDisplayModePopup: NSPopUpButton
    private let startupScenePopup: NSPopUpButton
    private let themePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let onDesktopThemeChanged: () -> Void
    private let quotaShareSlider = NSSlider(value: WorkspacePreferences.quotaShare * 100, minValue: 30, maxValue: 75, target: nil, action: nil)
    private let quotaShareLabel = NSTextField(labelWithString: "")
    private let quotaDisplayStylePopup: NSPopUpButton
    private let widthField: NSTextField
    private let heightField: NSTextField
    private let customAppsStack: NSStackView
    private let quotaProvidersStack: NSStackView
    private var quotaProviderChoices: [QuotaProviderChoice] = []
    private var renderedProviders: [QuotaProviderChoice]?
    private var renderedApps: [CustomWorkspaceApp]?
    private var providerButtons: [NSButton] = []
    private let onPositionChanged: (TouchBarDisplayPosition) -> Void
    private let onCustomTopLeftChanged: (CGPoint) -> Void
    private let onWorkspaceFloatingSwitcherChanged: (Bool) -> Void
    private let onWorkspaceStartupSceneChanged: (WorkspaceStartupScene) -> Void
    private let onPixelSizeChanged: (CGSize) -> Void
    private let onPickApplication: (@escaping (URL?) -> Void) -> Void
    private let onCustomAppsChanged: () -> Void
    private let onQuotaVisibilityChanged: () -> Void
    private let onQuotaLayoutChanged: () -> Void
    private let onQuotaDisplayStyleChanged: () -> Void
    private let onWindowClosed: () -> Void

    init(
        currentPosition: TouchBarDisplayPosition,
        currentCustomTopLeft: CGPoint,
        currentPixelSize: CGSize,
        currentWorkspaceSwitcherFloats: Bool,
        currentWorkspaceStartupScene: WorkspaceStartupScene,
        onPositionChanged: @escaping (TouchBarDisplayPosition) -> Void,
        onCustomTopLeftChanged: @escaping (CGPoint) -> Void,
        onWorkspaceFloatingSwitcherChanged: @escaping (Bool) -> Void,
        onWorkspaceStartupSceneChanged: @escaping (WorkspaceStartupScene) -> Void,
        onPixelSizeChanged: @escaping (CGSize) -> Void,
        onPickApplication: @escaping (@escaping (URL?) -> Void) -> Void,
        onCustomAppsChanged: @escaping () -> Void,
        onQuotaVisibilityChanged: @escaping () -> Void,
        onQuotaLayoutChanged: @escaping () -> Void,
        onQuotaDisplayStyleChanged: @escaping () -> Void,
        onWindowClosed: @escaping () -> Void,
        onDesktopThemeChanged: @escaping () -> Void = {}
    ) {
        self.positionPopup = NSPopUpButton(frame: .zero, pullsDown: false)
        self.originXField = NSTextField()
        self.originYField = NSTextField()
        self.switcherDisplayModePopup = NSPopUpButton(frame: .zero, pullsDown: false)
        self.startupScenePopup = NSPopUpButton(frame: .zero, pullsDown: false)
        self.quotaDisplayStylePopup = NSPopUpButton(frame: .zero, pullsDown: false)
        self.widthField = NSTextField()
        self.heightField = NSTextField()
        self.customAppsStack = NSStackView()
        self.quotaProvidersStack = NSStackView()
        self.onPositionChanged = onPositionChanged
        self.onCustomTopLeftChanged = onCustomTopLeftChanged
        self.onWorkspaceFloatingSwitcherChanged = onWorkspaceFloatingSwitcherChanged
        self.onWorkspaceStartupSceneChanged = onWorkspaceStartupSceneChanged
        self.onPixelSizeChanged = onPixelSizeChanged
        self.onPickApplication = onPickApplication
        self.onCustomAppsChanged = onCustomAppsChanged
        self.onQuotaVisibilityChanged = onQuotaVisibilityChanged
        self.onQuotaLayoutChanged = onQuotaLayoutChanged
        self.onQuotaDisplayStyleChanged = onQuotaDisplayStyleChanged
        self.onWindowClosed = onWindowClosed
        self.onDesktopThemeChanged = onDesktopThemeChanged

        positionPopup.addItems(withTitles: TouchBarDisplayPosition.allCases.map(\.title))
        positionPopup.selectItem(
            at: TouchBarDisplayPosition.allCases.firstIndex(of: currentPosition) ?? 0
        )

        let originFormatter = NumberFormatter()
        originFormatter.allowsFloats = true
        originFormatter.minimumFractionDigits = 0
        originFormatter.maximumFractionDigits = 1
        originFormatter.minimum = -20_000
        originFormatter.maximum = 20_000
        originXField.formatter = originFormatter
        originYField.formatter = originFormatter
        originXField.alignment = .right
        originYField.alignment = .right
        originXField.doubleValue = currentCustomTopLeft.x
        originYField.doubleValue = currentCustomTopLeft.y

        switcherDisplayModePopup.addItems(
            withTitles: WorkspaceSwitcherDisplayMode.allCases.map(\.title)
        )
        let currentMode: WorkspaceSwitcherDisplayMode =
            TouchBarHardwareCapability.usesSoftwareWorkspace
            ? .floating
            : .touchBar
        switcherDisplayModePopup.selectItem(
            at: WorkspaceSwitcherDisplayMode.allCases.firstIndex(of: currentMode) ?? 0
        )
        switcherDisplayModePopup.isEnabled = false
        switcherDisplayModePopup.toolTip = "根据此 Mac 的 Touch Bar 硬件自动选择操作入口"

        if currentMode == .floating,
            let touchBarItem = switcherDisplayModePopup.item(
                at: WorkspaceSwitcherDisplayMode.allCases.firstIndex(of: .touchBar) ?? -1
            )
        {
            touchBarItem.isEnabled = false
        }

        startupScenePopup.addItems(
            withTitles: WorkspaceStartupScene.allCases.map(\.title)
        )
        startupScenePopup.selectItem(
            at: WorkspaceStartupScene.allCases.firstIndex(
                of: currentWorkspaceStartupScene
            ) ?? 0
        )

        let formatter = NumberFormatter()
        formatter.allowsFloats = false
        formatter.minimum = 1
        formatter.maximum = 20_000
        widthField.formatter = formatter
        heightField.formatter = formatter
        widthField.alignment = .right
        heightField.alignment = .right
        widthField.integerValue = Int(currentPixelSize.width.rounded())
        heightField.integerValue = Int(currentPixelSize.height.rounded())
        widthField.toolTip = "Touch Bar 界面的宽度（像素）"
        heightField.toolTip = "Touch Bar 界面的高度（像素）"

        themePopup.autoenablesItems = false
        for theme in DesktopTheme.allCases {
            themePopup.addItem(withTitle: theme.title)
            themePopup.lastItem?.representedObject = theme.rawValue
            themePopup.lastItem?.isEnabled = theme != .glass || DesktopThemePolicy.supportsGlass
        }
        themePopup.selectItem(at: DesktopTheme.allCases.firstIndex(of: TouchBarPreferences.desktopTheme) ?? 0)
        themePopup.toolTip = "烟晶使用静态半透明底色和单遍亮度抠像，不做实时模糊，资源占用接近经典黑"
        themePopup.identifier = NSUserInterfaceItemIdentifier("ToubarReplace.Settings.Theme")
        themePopup.setAccessibilityIdentifier("ToubarReplace.Settings.Theme")
        quotaDisplayStylePopup.addItems(
            withTitles: QuotaMetricDisplayStyle.allCases.map(\.title)
        )
        let currentQuotaStyle = WorkspacePreferences.quotaMetricDisplayStyle
        quotaDisplayStylePopup.selectItem(
            at: QuotaMetricDisplayStyle.allCases.firstIndex(
                of: currentQuotaStyle
            ) ?? 0
        )
        for stack in [customAppsStack, quotaProvidersStack] {
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = 10
        }
        for field in [widthField, heightField, originXField, originYField] {
            field.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
            field.widthAnchor.constraint(equalToConstant: 64).isActive = true
        }
        widthField.setAccessibilityLabel("窗口宽度（像素）")
        heightField.setAccessibilityLabel("窗口高度（像素）")
        originXField.setAccessibilityLabel("起始横坐标")
        originYField.setAccessibilityLabel("起始纵坐标")
        quotaShareSlider.action = #selector(quotaShareChanged(_:))
        quotaShareSlider.isContinuous = true
        quotaShareSlider.setAccessibilityLabel("额度区域占比")
        quotaShareSlider.widthAnchor.constraint(equalToConstant: 128).isActive = true
        quotaShareLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        quotaShareLabel.textColor = .secondaryLabelColor

        let initialContentRect = NSRect(x: 0, y: 0, width: 560, height: 510)
        let window = NSWindow(
            contentRect: initialContentRect,
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "ToubarReplace 设置"
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 480, height: 480)
        window.toolbarStyle = .preference

        super.init(window: window)
        window.delegate = self
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar
        tabs.transitionOptions = []
        tabs.canPropagateSelectedChildViewControllerTitle = false
        func addPage(_ id: String, _ title: String, symbol: String,
                     sections: @escaping () -> [NSView], refresh: @escaping () -> Void = {}) {
            let page = SettingsPageController(makeSections: sections, refresh: refresh)
            let item = NSTabViewItem(viewController: page)
            item.identifier = "ToubarReplace.Settings." + id
            item.label = title
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
            tabs.addTabViewItem(item)
        }
        addPage("Display", "显示", symbol: "display") { [weak self] in self?.displaySections() ?? [] }
        addPage("Quota", "用量", symbol: "chart.bar.xaxis", sections: { [weak self] in self?.quotaSections() ?? [] },
                refresh: { [weak self] in self?.refreshQuotaProviderRows() })
        addPage("Apps", "应用", symbol: "square.grid.2x2", sections: { [weak self] in
            guard let self else { return [] }
            return [SettingsForm.section("固定应用", symbol: "pin", rows: [customAppsStack])]
        }, refresh: { [weak self] in self?.rebuildCustomAppsRows() })
        tabs.selectedTabViewItemIndex = 0
        window.contentViewController = tabs
        window.setContentSize(initialContentRect.size)
        let restoredFrame = window.setFrameUsingName(TouchBarPreferences.settingsWindowAutosaveName)
        window.setFrameAutosaveName(TouchBarPreferences.settingsWindowAutosaveName)
        if !restoredFrame { window.center() }

        themePopup.target = self
        themePopup.action = #selector(themeChanged(_:))
        positionPopup.target = self
        quotaShareSlider.target = self
        updateQuotaShareLabel()
        positionPopup.action = #selector(positionChanged(_:))
        originXField.target = self
        originXField.action = #selector(customTopLeftChanged(_:))
        originYField.target = self
        originYField.action = #selector(customTopLeftChanged(_:))
        switcherDisplayModePopup.target = self
        switcherDisplayModePopup.action = #selector(switcherDisplayModeChanged(_:))
        startupScenePopup.target = self
        startupScenePopup.action = #selector(startupSceneChanged(_:))
        quotaDisplayStylePopup.target = self
        quotaDisplayStylePopup.action = #selector(quotaDisplayStyleChanged(_:))
        widthField.target = self
        widthField.action = #selector(pixelSizeChanged(_:))
        heightField.target = self
        heightField.action = #selector(pixelSizeChanged(_:))
        updateCustomOriginFieldsEnabled(for: currentPosition)
        quotaProviderChoices = WorkspacePreferences.seenQuotaProviders
    }

    private func displaySections() -> [NSView] {
        let units = NSTextField(labelWithString: "pt（窗口左上角）")
        units.textColor = .secondaryLabelColor
        let origin = SettingsForm.controls([
            NSTextField(labelWithString: "X"), originXField,
            NSTextField(labelWithString: "Y"), originYField, units,
        ])
        let size = SettingsForm.controls([
            widthField, NSTextField(labelWithString: "×"), heightField, NSTextField(labelWithString: "px"),
        ])
        var rows: [NSView] = [
            SettingsForm.row("外观", control: themePopup),
            SettingsForm.row("展示位置", control: positionPopup),
            SettingsForm.row("起始坐标", control: origin),
            SettingsForm.row("窗口像素", control: size),
        ]
        if !DesktopThemePolicy.supportsGlass {
            let hint = NSTextField(wrappingLabelWithString: "液态玻璃需要 macOS 26 或更高版本")
            hint.font = .systemFont(ofSize: 11)
            hint.textColor = .secondaryLabelColor
            rows.append(hint)
        }
        return [
            SettingsForm.section("镜像窗口", symbol: "macwindow", rows: rows),
            SettingsForm.section("启动与入口", symbol: "power", rows: [
                SettingsForm.row("启动后进入", control: startupScenePopup),
                SettingsForm.row("Workspace 入口", control: switcherDisplayModePopup),
            ]),
        ]
    }

    private func quotaSections() -> [NSView] {
        let share = SettingsForm.controls([quotaShareSlider, quotaShareLabel])
        return [
            SettingsForm.section("工作区布局", symbol: "rectangle.split.2x1", rows: [
                SettingsForm.row("额度样式", control: quotaDisplayStylePopup),
                SettingsForm.row("区域比例", control: share),
            ]),
            SettingsForm.section("用量订阅", symbol: "chart.bar", rows: [quotaProvidersStack]),
        ]
    }

    @objc private func themeChanged(_ sender: NSPopUpButton) {
        guard let raw = sender.selectedItem?.representedObject as? String,
              let theme = DesktopTheme(rawValue: raw),
              theme != .glass || DesktopThemePolicy.supportsGlass else { return }
        TouchBarPreferences.desktopTheme = theme
        onDesktopThemeChanged()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func windowWillClose(_ notification: Notification) {
        onWindowClosed()
    }

    func reloadCustomAppsRows() {
        if customAppsStack.window != nil { rebuildCustomAppsRows() }
    }

    func reloadQuotaProviderRows(_ choices: [QuotaProviderChoice]) {
        quotaProviderChoices = choices
        if quotaProvidersStack.window != nil { refreshQuotaProviderRows() }
    }

    private func refreshQuotaProviderRows() {
        let hidden = WorkspacePreferences.hiddenQuotaProviderIDs
        guard renderedProviders != quotaProviderChoices else {
            for button in providerButtons {
                guard let id = button.identifier?.rawValue else { continue }
                let state: NSControl.StateValue = hidden.contains(id) ? .off : .on
                if button.state != state { button.state = state }
            }
            return
        }
        renderedProviders = quotaProviderChoices
        providerButtons.removeAll(keepingCapacity: true)
        for view in quotaProvidersStack.arrangedSubviews {
            quotaProvidersStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        let hint = NSTextField(
            labelWithString: "勾选的订阅会出现在用量区，可左右滑动查看。"
        )
        hint.textColor = .secondaryLabelColor
        hint.font = .systemFont(ofSize: 11)
        hint.lineBreakMode = .byWordWrapping
        hint.maximumNumberOfLines = 2
        quotaProvidersStack.addArrangedSubview(hint)

        if quotaProviderChoices.isEmpty {
            let empty = NSTextField(
                labelWithString: "还没有读到订阅。请确认本机已安装 OpenUsage。"
            )
            empty.textColor = .secondaryLabelColor
            empty.font = .systemFont(ofSize: 12)
            quotaProvidersStack.addArrangedSubview(empty)
            return
        }

        let showAll = NSButton(
            title: "全部显示",
            target: self,
            action: #selector(showAllQuotaProviders)
        )
        showAll.bezelStyle = .rounded
        let hideAll = NSButton(
            title: "全部隐藏",
            target: self,
            action: #selector(hideAllQuotaProviders)
        )
        hideAll.bezelStyle = .rounded
        let bulkRow = NSStackView(views: [showAll, hideAll])
        bulkRow.orientation = .horizontal
        bulkRow.spacing = 8
        bulkRow.alignment = .centerY
        quotaProvidersStack.addArrangedSubview(bulkRow)

        for choice in quotaProviderChoices {
            quotaProvidersStack.addArrangedSubview(
                makeQuotaProviderRow(choice: choice, visible: !hidden.contains(choice.id.rawValue))
            )
        }
    }

    private func makeQuotaProviderRow(choice: QuotaProviderChoice, visible: Bool) -> NSView {
        let iconView = NSImageView()
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.image = WorkspaceTouchBarStyle.providerIcon(for: choice.id)
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let check = NSButton(
            checkboxWithTitle: choice.title,
            target: self,
            action: #selector(toggleQuotaProvider(_:))
        )
        check.identifier = NSUserInterfaceItemIdentifier(choice.id.rawValue)
        check.state = visible ? .on : .off
        providerButtons.append(check)
        check.setContentCompressionResistancePriority(
            .defaultLow,
            for: .horizontal
        )

        let row = NSStackView(views: [iconView, check])
        row.orientation = .horizontal
        row.spacing = 8
        row.alignment = .centerY
        row.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 20),
            iconView.heightAnchor.constraint(equalToConstant: 20),
        ])
        return row
    }

    @objc
    private func toggleQuotaProvider(_ sender: NSButton) {
        guard let rawValue = sender.identifier?.rawValue else { return }
        WorkspacePreferences.setQuotaProvider(
            QuotaProviderID(rawValue),
            visible: sender.state == .on
        )
        onQuotaVisibilityChanged()
    }

    @objc
    private func showAllQuotaProviders() {
        WorkspacePreferences.hiddenQuotaProviderIDs = []
        refreshQuotaProviderRows()
        onQuotaVisibilityChanged()
    }

    @objc
    private func hideAllQuotaProviders() {
        WorkspacePreferences.hiddenQuotaProviderIDs = Set(
            quotaProviderChoices.map(\.id.rawValue)
        )
        refreshQuotaProviderRows()
        onQuotaVisibilityChanged()
    }

    func updateCustomTopLeft(_ topLeft: CGPoint) {
        originXField.doubleValue = topLeft.x
        originYField.doubleValue = topLeft.y
    }

    @objc
    private func positionChanged(_ sender: NSPopUpButton) {
        let itemIndex = sender.indexOfSelectedItem
        guard TouchBarDisplayPosition.allCases.indices.contains(itemIndex) else {
            return
        }
        let position = TouchBarDisplayPosition.allCases[itemIndex]
        updateCustomOriginFieldsEnabled(for: position)
        onPositionChanged(position)
    }

    @objc
    private func customTopLeftChanged(_ sender: NSTextField) {
        let topLeft = CGPoint(
            x: originXField.doubleValue,
            y: originYField.doubleValue
        )
        updateCustomTopLeft(topLeft)
        onCustomTopLeftChanged(topLeft)
    }

    @objc
    private func startupSceneChanged(_ sender: NSPopUpButton) {
        let itemIndex = sender.indexOfSelectedItem
        guard WorkspaceStartupScene.allCases.indices.contains(itemIndex) else {
            return
        }
        onWorkspaceStartupSceneChanged(WorkspaceStartupScene.allCases[itemIndex])
    }

    private func updateQuotaShareLabel() {
        let percent = Int((WorkspacePreferences.quotaShare * 100).rounded())
        quotaShareLabel.stringValue = "额度 \(percent)% · App \(100 - percent)%"
    }

    @objc private func quotaShareChanged(_ sender: NSSlider) {
        let share = sender.doubleValue.rounded() / 100
        guard share != WorkspacePreferences.quotaShare else { return }
        WorkspacePreferences.quotaShare = share
        updateQuotaShareLabel()
        onQuotaLayoutChanged()
    }

    @objc
    private func quotaDisplayStyleChanged(_ sender: NSPopUpButton) {
        let styles = QuotaMetricDisplayStyle.allCases
        guard styles.indices.contains(sender.indexOfSelectedItem) else { return }
        WorkspacePreferences.quotaMetricDisplayStyle =
            styles[sender.indexOfSelectedItem]
        onQuotaDisplayStyleChanged()
    }

    @objc
    private func switcherDisplayModeChanged(_ sender: NSPopUpButton) {
        let itemIndex = sender.indexOfSelectedItem
        guard WorkspaceSwitcherDisplayMode.allCases.indices.contains(itemIndex) else {
            return
        }
        let mode = WorkspaceSwitcherDisplayMode.allCases[itemIndex]
        onWorkspaceFloatingSwitcherChanged(mode == .floating)
    }

    @objc
    private func pixelSizeChanged(_ sender: NSTextField) {
        let pixelSize = CGSize(
            width: max(widthField.doubleValue.rounded(), 1),
            height: max(heightField.doubleValue.rounded(), 1)
        )
        updatePixelSize(pixelSize)
        onPixelSizeChanged(pixelSize)
    }

    func updatePixelSize(_ pixelSize: CGSize) {
        widthField.integerValue = Int(pixelSize.width.rounded())
        heightField.integerValue = Int(pixelSize.height.rounded())
    }

    private func updateCustomOriginFieldsEnabled(for position: TouchBarDisplayPosition) {
        let enabled = position.usesCustomTopLeft
        originXField.isEnabled = enabled
        originYField.isEnabled = enabled
    }

    private func rebuildCustomAppsRows() {
        let apps = WorkspacePreferences.customApps
        guard renderedApps != apps else { return }
        renderedApps = apps
        for view in customAppsStack.arrangedSubviews {
            customAppsStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        for (index, app) in apps.enumerated() {
            let row = makeCustomAppRow(app: app, index: index)
            customAppsStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: customAppsStack.widthAnchor).isActive = true
        }

        if apps.count < CustomWorkspaceAppList.maxCount {
            let addButton = NSButton(
                title: "添加应用…",
                target: self,
                action: #selector(addCustomApp)
            )
            addButton.bezelStyle = .rounded
            customAppsStack.addArrangedSubview(addButton)
        } else {
            let fullHint = NSTextField(
                labelWithString:
                    "已满 \(CustomWorkspaceAppList.maxCount) 个，可替换或移除后再添加。"
            )
            fullHint.textColor = .secondaryLabelColor
            fullHint.font = .systemFont(ofSize: 11)
            customAppsStack.addArrangedSubview(fullHint)
        }

        if apps.isEmpty {
            let emptyHint = NSTextField(labelWithString: "尚未固定应用")
            emptyHint.textColor = .secondaryLabelColor
            emptyHint.font = .systemFont(ofSize: 12)
            customAppsStack.insertArrangedSubview(emptyHint, at: 0)
        }
    }

    private func makeCustomAppRow(app: CustomWorkspaceApp, index: Int) -> NSView {
        let iconView = NSImageView()
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.image = WorkspaceTouchBarStyle.customAppIcon(for: app)
            ?? NSImage(
                systemSymbolName: "app.fill",
                accessibilityDescription: nil
            )
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let nameLabel = NSTextField(labelWithString: app.displayName)
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        nameLabel.setContentCompressionResistancePriority(
            .defaultLow,
            for: .horizontal
        )

        let replaceButton = NSButton(
            title: "替换…",
            target: self,
            action: #selector(replaceCustomApp(_:))
        )
        replaceButton.bezelStyle = .rounded
        replaceButton.tag = index

        let removeButton = NSButton(
            title: "移除",
            target: self,
            action: #selector(removeCustomApp(_:))
        )
        removeButton.bezelStyle = .rounded
        removeButton.tag = index

        let row = NSStackView(views: [
            iconView,
            nameLabel,
            replaceButton,
            removeButton,
        ])
        row.orientation = .horizontal
        row.spacing = 8
        row.alignment = .centerY
        row.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 20),
            iconView.heightAnchor.constraint(equalToConstant: 20),
            nameLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 120),
        ])
        return row
    }

    @objc
    private func addCustomApp() {
        onPickApplication { [weak self] url in
            guard let self else { return }
            guard
                let url,
                let app = CustomWorkspaceApp.make(fromApplicationURL: url)
            else {
                return
            }
            guard
                let updated = CustomWorkspaceAppList.adding(
                    app,
                    to: WorkspacePreferences.customApps
                )
            else {
                self.presentCustomAppsFullAlert()
                return
            }
            WorkspacePreferences.customApps = updated
            self.rebuildCustomAppsRows()
            self.onCustomAppsChanged()
        }
    }

    @objc
    private func replaceCustomApp(_ sender: NSButton) {
        let index = sender.tag
        onPickApplication { [weak self] url in
            guard let self else { return }
            guard
                let url,
                let app = CustomWorkspaceApp.make(fromApplicationURL: url)
            else {
                return
            }
            guard
                let updated = CustomWorkspaceAppList.replacing(
                    at: index,
                    with: app,
                    in: WorkspacePreferences.customApps
                )
            else {
                return
            }
            WorkspacePreferences.customApps = updated
            self.rebuildCustomAppsRows()
            self.onCustomAppsChanged()
        }
    }

    @objc
    private func removeCustomApp(_ sender: NSButton) {
        let index = sender.tag
        guard
            let updated = CustomWorkspaceAppList.removing(
                at: index,
                from: WorkspacePreferences.customApps
            )
        else {
            return
        }
        WorkspacePreferences.customApps = updated
        rebuildCustomAppsRows()
        onCustomAppsChanged()
    }

    private func presentCustomAppsFullAlert() {
        guard let window else { return }
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "自定义 App 已满"
        alert.informativeText =
            "最多固定 \(CustomWorkspaceAppList.maxCount) 个。请先移除或替换其中一个。"
        alert.addButton(withTitle: "好")
        alert.beginSheetModal(for: window, completionHandler: nil)
    }
}
