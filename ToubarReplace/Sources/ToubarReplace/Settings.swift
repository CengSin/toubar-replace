import AppKit

enum TouchBarPreferences {
    static var automaticMirrorSize: Bool {
        get { UserDefaults.standard.object(forKey: "ToubarReplace.automaticMirrorSize") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "ToubarReplace.automaticMirrorSize") }
    }

    private static let widthPixelsKey = "ToubarReplace.widthPixels"
    private static let heightPixelsKey = "ToubarReplace.heightPixels"

    static let settingsWindowAutosaveName = "ToubarReplaceSettingsWindow"

    static let defaultMirrorPixelSize = CGSize(width: 2_300, height: 70)

    static var mirrorPixelSize: CGSize {
        get {
            let width = UserDefaults.standard.double(forKey: widthPixelsKey)
            let height = UserDefaults.standard.double(forKey: heightPixelsKey)
            guard width > 0, height > 0 else {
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
    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.cornerCurve = .continuous
        layer?.cornerRadius = 12
        layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        layer?.borderColor = NSColor.separatorColor.cgColor
        layer?.borderWidth = 0.5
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
        box.wantsLayer = true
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
    private let startupScenePopup: NSPopUpButton
    private let autoSizeButton = NSButton(checkboxWithTitle: "自动匹配 Touch Bar", target: nil, action: nil)
    private let widthField: NSTextField
    private let heightField: NSTextField
    private let customAppsStack: NSStackView
    private let quotaProvidersStack: NSStackView
    private var quotaProviderChoices: [QuotaProviderChoice] = []
    private var renderedProviders: [QuotaProviderChoice]?
    private var renderedApps: [CustomWorkspaceApp]?
    private var providerButtons: [NSButton] = []
    private let onWorkspaceStartupSceneChanged: (WorkspaceStartupScene) -> Void
    private let onAutomaticSizeChanged: () -> Void
    private let onPixelSizeChanged: (CGSize) -> Void
    private let onPickApplication: (@escaping (URL?) -> Void) -> Void
    private let onCustomAppsChanged: () -> Void
    private let previewState: () -> QuotaBoardState
    private let preview = QuotaPlateView(frame: .zero)
    private let previewNote = NSTextField(wrappingLabelWithString: "")
    private let onQuotaVisibilityChanged: () -> Void
    private let onWindowClosed: () -> Void

    init(
        currentPixelSize: CGSize,
        currentWorkspaceStartupScene: WorkspaceStartupScene,
        onWorkspaceStartupSceneChanged: @escaping (WorkspaceStartupScene) -> Void,
        onAutomaticSizeChanged: @escaping () -> Void,
        onPixelSizeChanged: @escaping (CGSize) -> Void,
        onPickApplication: @escaping (@escaping (URL?) -> Void) -> Void,
        onCustomAppsChanged: @escaping () -> Void,
        previewState: @escaping () -> QuotaBoardState,
        onQuotaVisibilityChanged: @escaping () -> Void,
        onWindowClosed: @escaping () -> Void
    ) {
        self.startupScenePopup = NSPopUpButton(frame: .zero, pullsDown: false)
        self.widthField = NSTextField()
        self.heightField = NSTextField()
        self.customAppsStack = NSStackView()
        self.quotaProvidersStack = NSStackView()
        self.onWorkspaceStartupSceneChanged = onWorkspaceStartupSceneChanged
        self.onAutomaticSizeChanged = onAutomaticSizeChanged
        self.onPixelSizeChanged = onPixelSizeChanged
        self.onPickApplication = onPickApplication
        self.onCustomAppsChanged = onCustomAppsChanged
        self.previewState = previewState
        self.onQuotaVisibilityChanged = onQuotaVisibilityChanged
        self.onWindowClosed = onWindowClosed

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
        autoSizeButton.isEnabled = !TouchBarHardwareCapability.usesSoftwareWorkspace
        autoSizeButton.state = autoSizeButton.isEnabled && TouchBarPreferences.automaticMirrorSize ? .on : .off
        autoSizeButton.action = #selector(automaticSizeChanged)
        autoSizeButton.toolTip = autoSizeButton.isEnabled
            ? "根据 Touch Bar 画面和屏幕缩放自动调整，关闭后恢复手动尺寸"
            : "自动匹配需要可用的物理 Touch Bar"
        widthField.isEnabled = autoSizeButton.state == .off
        heightField.isEnabled = widthField.isEnabled
        widthField.toolTip = "Touch Bar 界面的宽度（像素）"
        heightField.toolTip = "Touch Bar 界面的高度（像素）"

        for stack in [customAppsStack, quotaProvidersStack] {
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = 10
        }
        for field in [widthField, heightField] {
            field.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
            field.widthAnchor.constraint(equalToConstant: 64).isActive = true
        }
        widthField.setAccessibilityLabel("窗口宽度（像素）")
        heightField.setAccessibilityLabel("窗口高度（像素）")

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
        addPage("Quota", "用量", symbol: "percent", sections: { [weak self] in self?.quotaSections() ?? [] },
                refresh: { [weak self] in self?.refreshQuotaProviderRows() })
        addPage("Apps", "应用", symbol: "square.grid.2x2", sections: { [weak self] in
            guard let self else { return [] }
            return [SettingsForm.section("固定应用 · 最多 \(CustomWorkspaceAppList.maxCount) 个", symbol: "pin", rows: [customAppsStack])]
        }, refresh: { [weak self] in self?.rebuildCustomAppsRows() })
        tabs.selectedTabViewItemIndex = 0
        window.contentViewController = tabs
        window.setContentSize(initialContentRect.size)
        let restoredFrame = window.setFrameUsingName(TouchBarPreferences.settingsWindowAutosaveName)
        window.setFrameAutosaveName(TouchBarPreferences.settingsWindowAutosaveName)
        if !restoredFrame { window.center() }

        startupScenePopup.target = self
        startupScenePopup.action = #selector(startupSceneChanged(_:))
        autoSizeButton.target = self
        widthField.target = self
        widthField.action = #selector(pixelSizeChanged(_:))
        heightField.target = self
        heightField.action = #selector(pixelSizeChanged(_:))
        quotaProviderChoices = WorkspacePreferences.seenQuotaProviders
    }

    private func displaySections() -> [NSView] {
        let size = SettingsForm.controls([
            widthField, NSTextField(labelWithString: "×"), heightField, NSTextField(labelWithString: "px"),
        ])
        let rows: [NSView] = [
            SettingsForm.row("窗口尺寸", control: autoSizeButton),
            SettingsForm.row("窗口像素", control: size),
        ]
        return [
            SettingsForm.section("镜像窗口", symbol: "macwindow", rows: rows),
            SettingsForm.section("启动与入口", symbol: "power", rows: [
                SettingsForm.row("启动后进入", control: startupScenePopup),
                SettingsForm.row("Workspace 入口", control: NSTextField(labelWithString:
                    TouchBarHardwareCapability.usesSoftwareWorkspace ? "状态栏菜单" : "物理 Touch Bar")),
            ]),
        ]
    }

    private func quotaSections() -> [NSView] {
        preview.layer?.backgroundColor = NSColor.black.cgColor
        preview.layer?.cornerRadius = 6
        preview.heightAnchor.constraint(equalToConstant: 26).isActive = true
        previewNote.font = .systemFont(ofSize: 12)
        previewNote.textColor = .secondaryLabelColor
        refreshPreview()
        return [
            SettingsForm.section("剩余额度", symbol: "textformat.size", rows: [
                preview, previewNote,
            ]),
            SettingsForm.section("用量订阅", symbol: "list.bullet", rows: [quotaProvidersStack]),
        ]
    }

    private func refreshPreview() {
        var state = previewState()
        let example = state.isEmpty && (quotaProviderChoices.isEmpty || quotaProviderChoices.contains {
            !WorkspacePreferences.hiddenQuotaProviderIDs.contains($0.id.rawValue)
        })
        if example {
            let group = QuotaProviderGroupState(provider: .codex, title: "Codex",
                fiveHour: QuotaMetric(caption: "5h", value: "82%"),
                weekly: QuotaMetric(caption: "周", value: "64%"),
                reset: QuotaMetric(caption: "重置", value: "2h15m"),
                tooltip: "示例数据")
            state = QuotaBoardState(groups: [group])
        }
        preview.display(state)
        previewNote.stringValue = (example ? "示例数据 · " : "") + "百分比为剩余额度，倒计时为周或长周期重置时间。"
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
        refreshPreview()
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
            labelWithString: "勾选要在工作台显示的订阅。"
        )
        hint.textColor = .secondaryLabelColor
        hint.font = .systemFont(ofSize: 11)
        hint.lineBreakMode = .byWordWrapping
        hint.maximumNumberOfLines = 2
        quotaProvidersStack.addArrangedSubview(hint)

        if quotaProviderChoices.isEmpty {
            let empty = NSTextField(
                labelWithString: "未读取到订阅。请检查 OpenUsage 中是否有用量数据。"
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
            iconView.widthAnchor.constraint(equalToConstant: 26),
            iconView.heightAnchor.constraint(equalToConstant: 26),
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
        refreshPreview()
    }

    @objc
    private func showAllQuotaProviders() {
        WorkspacePreferences.hiddenQuotaProviderIDs = []
        refreshQuotaProviderRows()
        onQuotaVisibilityChanged()
        refreshPreview()
    }

    @objc
    private func hideAllQuotaProviders() {
        WorkspacePreferences.hiddenQuotaProviderIDs = Set(
            quotaProviderChoices.map(\.id.rawValue)
        )
        refreshQuotaProviderRows()
        onQuotaVisibilityChanged()
        refreshPreview()
    }

    @objc
    private func startupSceneChanged(_ sender: NSPopUpButton) {
        let itemIndex = sender.indexOfSelectedItem
        guard WorkspaceStartupScene.allCases.indices.contains(itemIndex) else {
            return
        }
        onWorkspaceStartupSceneChanged(WorkspaceStartupScene.allCases[itemIndex])
    }

    @objc
    private func automaticSizeChanged() {
        TouchBarPreferences.automaticMirrorSize = autoSizeButton.state == .on
        widthField.isEnabled = autoSizeButton.state == .off
        heightField.isEnabled = widthField.isEnabled
        onAutomaticSizeChanged()
    }

    @objc
    private func pixelSizeChanged(_ sender: NSTextField) {
        guard sender.isEnabled else { return }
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

        let footer = Self.appFooter(count: apps.count)
        footer.button.target = self
        footer.button.action = #selector(addCustomApp)
        customAppsStack.addArrangedSubview(SettingsForm.controls([footer.button, footer.status]))
    }

    static func appFooter(count: Int) -> (button: NSButton, status: NSTextField) {
        let limit = CustomWorkspaceAppList.maxCount
        let button = NSButton(title: "添加应用…", target: nil, action: nil)
        button.bezelStyle = .rounded
        button.isEnabled = count < limit
        let status = NSTextField(labelWithString: button.isEnabled
            ? "已固定 \(count) / \(limit) 个"
            : "已满 \(limit) 个，可替换或移除已有应用")
        status.font = .systemFont(ofSize: 12)
        status.textColor = button.isEnabled ? .secondaryLabelColor : .systemOrange
        return (button, status)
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
            iconView.widthAnchor.constraint(equalToConstant: 26),
            iconView.heightAnchor.constraint(equalToConstant: 26),
            replaceButton.widthAnchor.constraint(equalToConstant: 78),
            removeButton.widthAnchor.constraint(equalToConstant: 66),
            nameLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 100),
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
        alert.messageText = "固定应用已满"
        alert.informativeText =
            "最多固定 \(CustomWorkspaceAppList.maxCount) 个应用。请替换已有应用，或先移除再添加。"
        alert.addButton(withTitle: "好")
        alert.beginSheetModal(for: window, completionHandler: nil)
    }
}
