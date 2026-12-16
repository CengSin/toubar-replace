import AppKit

enum BarScene {
    case mirror
    case workspace
}

@MainActor
final class WorkspaceBarView: NSView {
    private let switcherButton = WorkspaceChromeButton()
    private let collapseButton = DesktopCapsuleButton(frame: .zero)
    private let trayView = NSView()
    private let quotaPlate = WorkspaceMetricsView(frame: .zero)
    private let customAppsView = WorkspaceCustomAppsView()
    private let zoneDivider = NSView()
    var onToggleWorkspace: (() -> Void)?
    var onCollapse: (() -> Void)?
    var onOpenSettings: (() -> Void)? {
        didSet { customAppsView.onOpenSettings = onOpenSettings }
    }
    var onOpenCustomApp: ((CustomWorkspaceApp) -> Void)? {
        didSet { customAppsView.onOpenCustomApp = onOpenCustomApp }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        switcherButton.image = NSImage(
            systemSymbolName: "chevron.backward",
            accessibilityDescription: "返回 Touch Bar 镜像"
        )
        switcherButton.contentTintColor = .white
        switcherButton.imageScaling = .scaleProportionallyDown
        switcherButton.imagePosition = .imageOnly
        switcherButton.target = self
        switcherButton.action = #selector(toggleWorkspace)
        switcherButton.toolTip = "点击返回 Touch Bar 镜像"
        switcherButton.setAccessibilityLabel("返回 Touch Bar 镜像")
        addSubview(switcherButton)
        collapseButton.setImage(TouchBarGlyph.collapse, label: "隐藏 ToubarReplace")
        collapseButton.onPress = { [weak self] in self?.onCollapse?() }
        addSubview(collapseButton)

        trayView.wantsLayer = true
        trayView.layer?.backgroundColor =
            WorkspaceTouchBarStyle.trayBackground.cgColor
        trayView.layer?.cornerCurve = .continuous
        trayView.layer?.cornerRadius = WorkspaceTouchBarStyle.trayCornerRadius
        addSubview(trayView)

        addSubview(quotaPlate)

        customAppsView.onOpenSettings = { [weak self] in
            self?.onOpenSettings?()
        }
        customAppsView.onOpenCustomApp = { [weak self] app in
            self?.onOpenCustomApp?(app)
        }
        addSubview(customAppsView)

        zoneDivider.wantsLayer = true
        zoneDivider.layer?.backgroundColor = WorkspaceTouchBarStyle
            .dividerColor.cgColor
        addSubview(zoneDivider)
        reloadCustomAppsFromPreferences()
        showQuota(.empty)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    func reloadCustomAppsFromPreferences() {
        customAppsView.display(apps: WorkspacePreferences.customApps)
        needsLayout = true
    }

    func showWindowServerLoad(_ percent: Double?) {
        quotaPlate.showLoad(percent)
    }

    func showQuota(_ state: QuotaBoardState) {
        quotaPlate.display(state)
        needsLayout = true
    }

    override func layout() {
        super.layout()
        guard bounds.width > 1, bounds.height > 1 else { return }

        let scale = window?.backingScaleFactor
            ?? NSScreen.main?.backingScaleFactor
            ?? 2
        trayView.layer?.contentsScale = scale

        let strip = WorkspaceTouchBarLayout.stripFrames(in: bounds)
        switcherButton.frame = strip.switcher
        collapseButton.frame = strip.collapse
        trayView.frame = strip.tray
        let quotaInner = WorkspaceTouchBarLayout.zoneContentRect(strip.quota)
        let plateHeight = max(
            strip.tray.height - WorkspaceTouchBarLayout.slotVerticalInset * 2,
            22
        )
        quotaPlate.frame = NSRect(
            x: quotaInner.minX,
            y: strip.tray.midY - plateHeight / 2,
            width: quotaInner.width,
            height: plateHeight
        )

        let appsInner = WorkspaceTouchBarLayout.zoneContentRect(strip.apps)
        customAppsView.frame = NSRect(
            x: appsInner.minX,
            y: strip.tray.minY,
            width: appsInner.width,
            height: strip.tray.height
        )

        let dividerHeight: CGFloat = 18
        zoneDivider.frame = NSRect(
            x: floor(
                strip.apps.minX
                    - WorkspaceTouchBarLayout.zoneDividerWidth / 2
            ),
            y: floor(strip.tray.midY - dividerHeight / 2),
            width: WorkspaceTouchBarLayout.zoneDividerWidth,
            height: dividerHeight
        )
    }

    @objc private func toggleWorkspace() {
        onToggleWorkspace?()
    }
}

@MainActor
final class TouchBarRootView: NSView {
    let surfaceView: TouchBarSurfaceView
    private(set) var loadedWorkspaceView: WorkspaceBarView?
    var configureWorkspaceView: ((WorkspaceBarView) -> Void)?
    var workspaceView: WorkspaceBarView {
        if let loadedWorkspaceView { return loadedWorkspaceView }
        let view = WorkspaceBarView(frame: bounds)
        view.autoresizingMask = [.width, .height]
        view.isHidden = true
        loadedWorkspaceView = view
        addSubview(view, positioned: .below, relativeTo: transitionCoverView)
        configureWorkspaceView?(view)
        return view
    }

    private let transitionCoverView = TouchBarSurfaceView(frame: .zero)
    private var transitionCoverTask: Task<Void, Never>?
    private(set) var scene: BarScene = .mirror
    private(set) var showsWorkspaceFallback = false
    var onCaptureSizeChanged: ((CGSize) -> Void)?
    private var captureSize: CGSize = .zero
    var suppressesCapture = false

    func displayCapture(image: CGImage) {
        guard !suppressesCapture else { return }
        let size = CGSize(width: image.width, height: image.height)
        if captureSize != size {
            captureSize = size
            onCaptureSizeChanged?(size)
        }
        surfaceView.display(image: image)
    }

    func displayCapture(notice: TouchBarCaptureNotice) {
        guard !suppressesCapture else { return }
        surfaceView.display(notice: notice)
    }

    func displayCapture(error: TouchBarCaptureError) {
        guard !suppressesCapture else { return }
        surfaceView.display(error: error)
    }

    override init(frame frameRect: NSRect) {
        surfaceView = TouchBarSurfaceView(frame: .zero)
        super.init(frame: frameRect)
        autoresizingMask = [.width, .height]
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        surfaceView.autoresizingMask = [.width, .height]
        addSubview(surfaceView)

        transitionCoverView.wantsLayer = true
        transitionCoverView.layer?.contentsGravity = .resizeAspect
        transitionCoverView.layer?.backgroundColor = NSColor.black.cgColor
        transitionCoverView.autoresizingMask = [.width, .height]
        transitionCoverView.isHidden = true
        addSubview(transitionCoverView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func layout() {
        super.layout()
        let contentFrame = bounds
        surfaceView.frame = contentFrame
        loadedWorkspaceView?.frame = contentFrame
        transitionCoverView.frame = contentFrame
    }

    func beginSceneTransitionCover() {
        transitionCoverTask?.cancel()
        transitionCoverTask = nil
        transitionCoverView.layer?.removeAllAnimations()
        if let image = surfaceView.currentFrameContents { transitionCoverView.display(image: image) }
        else { transitionCoverView.clearFrame() }
        transitionCoverView.alphaValue = 1
        transitionCoverView.isHidden = false
        addSubview(transitionCoverView, positioned: .above, relativeTo: nil)
    }

    private func clearSceneTransitionCover() {
        transitionCoverTask?.cancel()
        transitionCoverTask = nil
        transitionCoverView.layer?.removeAllAnimations()
        transitionCoverView.isHidden = true
        transitionCoverView.clearFrame()
        transitionCoverView.alphaValue = 1
    }

    func scheduleSceneTransitionCoverFade(
        settle: Duration = MirrorSceneTransition.settleDuration,
        fadeDuration: TimeInterval = MirrorSceneTransition.fadeDuration
    ) {
        transitionCoverTask?.cancel()
        transitionCoverTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: settle)
            guard !Task.isCancelled, let self else { return }
            guard !self.transitionCoverView.isHidden else { return }
            guard fadeDuration > 0, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
                self.clearSceneTransitionCover()
                return
            }
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                NSAnimationContext.runAnimationGroup({ context in
                    context.duration = fadeDuration
                    context.allowsImplicitAnimation = true
                    self.transitionCoverView.animator().alphaValue = 0
                }, completionHandler: { continuation.resume() })
            }
            guard !Task.isCancelled else { return }
            self.clearSceneTransitionCover()
        }
    }

    func setScene(_ scene: BarScene) {
        guard self.scene != scene else { return }
        self.scene = scene
        updateContentVisibility()
    }

    func setWorkspaceFallbackVisible(_ visible: Bool) {
        guard showsWorkspaceFallback != visible else { return }
        showsWorkspaceFallback = visible
        updateContentVisibility()
    }

    private func updateContentVisibility() {
        let useWorkspace = scene == .workspace && showsWorkspaceFallback
        if useWorkspace { workspaceView.isHidden = false }
        else { loadedWorkspaceView?.isHidden = true }
        surfaceView.isHidden = useWorkspace
    }
}
