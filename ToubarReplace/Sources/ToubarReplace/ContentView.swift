import AppKit
import CoreGraphics
import Foundation
import OSLog
import IOKit.graphics

struct TouchBarWindowMetrics {
    static let defaultSize = CGSize(width: 1_150, height: 35)
    static let minimumSize = CGSize(width: 240, height: 18)

    static func matchedPixels(capture: CGSize, pixelsPerBarPixel: CGFloat, availableWidth: CGFloat) -> CGSize {
        let factor = min(pixelsPerBarPixel, availableWidth / capture.width)
        return CGSize(width: max(1, (capture.width * factor).rounded()),
                      height: max(1, (capture.height * factor).rounded()))
    }

    @MainActor
    static func displayScale(for screen: NSScreen) -> CGFloat {
        let fallback = screen.backingScaleFactor / 2
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        guard let target = (screen.deviceDescription[key] as? NSNumber)?.uint32Value,
              let panel = NSScreen.screens.compactMap({ ($0.deviceDescription[key] as? NSNumber)?.uint32Value })
                .first(where: { CGDisplayIsBuiltin($0) != 0 }),
              let modes = CGDisplayCopyAllDisplayModes(panel, nil) as? [CGDisplayMode],
              let native = modes.first(where: { $0.ioFlags & UInt32(kDisplayModeNativeFlag) != 0 }),
              native.pixelWidth > 0 else { return fallback }
        let targetPixels = screen.frame.width * screen.backingScaleFactor
        let scale = targetPixels / CGFloat(native.pixelWidth)
        if panel == target { return scale }
        let panelWidth = CGDisplayScreenSize(panel).width
        let targetWidth = CGDisplayScreenSize(target).width
        guard panelWidth > 0, targetWidth > 0 else { return fallback }
        return scale * panelWidth / targetWidth
    }

    static func pointSize(
        forPixelSize pixelSize: CGSize,
        backingScaleFactor: CGFloat
    ) -> CGSize {
        let scale = max(backingScaleFactor, 1)
        return CGSize(
            width: pixelSize.width / scale,
            height: pixelSize.height / scale
        )
    }

    static func pixelSize(
        forPointSize pointSize: CGSize,
        backingScaleFactor: CGFloat
    ) -> CGSize {
        let scale = max(backingScaleFactor, 1)
        return CGSize(
            width: (pointSize.width * scale).rounded(),
            height: (pointSize.height * scale).rounded()
        )
    }

    static func rootSize(forMirrorSize mirrorSize: CGSize) -> CGSize {
        CGSize(
            width: max(mirrorSize.width, 1),
            height: max(mirrorSize.height, 1)
        )
    }
}

enum MirrorSceneTransition {

    static let settleDuration: Duration = .milliseconds(221)

    static let fadeDuration: TimeInterval = 0.12
}

enum WorkspaceAsyncSessionPolicy {
    static func canUpdate(
        capturedGeneration: UInt64,
        currentGeneration: UInt64,
        scene: BarScene
    ) -> Bool {
        capturedGeneration == currentGeneration && scene == .workspace
    }
}

final class TouchBarFrameDeliveryCoalescer: @unchecked Sendable {
    private let lock = NSLock()
    private let onFrame: @MainActor @Sendable (CGImage) -> Void
    private var latestImage: CGImage?
    private var isDeliveryScheduled = false

    @MainActor
    init(onFrame: @escaping @MainActor @Sendable (CGImage) -> Void) {
        self.onFrame = onFrame
    }

    func submit(_ image: CGImage) {
        lock.lock()
        latestImage = image
        guard !isDeliveryScheduled else {
            lock.unlock()
            return
        }
        isDeliveryScheduled = true
        lock.unlock()

        Task { @MainActor [weak self] in
            self?.deliverLatest()
        }
    }

    @MainActor
    private func deliverLatest() {
        lock.lock()
        let image = latestImage
        latestImage = nil
        isDeliveryScheduled = false
        lock.unlock()

        guard let image else { return }
        onFrame(image)
    }
}

@MainActor
final class TouchBarSurfaceView: NSView {
    private let statusLabel: NSTextField
    private let imageView: NSView
    private(set) var currentFrameContents: CGImage?
    override init(frame frameRect: NSRect) {
        statusLabel = NSTextField(labelWithString: "正在读取 Touch Bar…")
        imageView = NSView(frame: .zero)
        super.init(frame: frameRect)

        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        imageView.wantsLayer = true
        imageView.layer?.contentsGravity = .resizeAspect
        imageView.layer?.minificationFilter = .trilinear
        imageView.layer?.magnificationFilter = .linear
        updateContentsScale()
        addSubview(imageView)

        statusLabel.textColor = .white
        statusLabel.alignment = .center
        statusLabel.font = .systemFont(ofSize: 13, weight: .medium)
        statusLabel.maximumNumberOfLines = 0
        statusLabel.lineBreakMode = .byWordWrapping
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.wantsLayer = true
        statusLabel.layer?.zPosition = 1
        addSubview(statusLabel)

        NSLayoutConstraint.activate([
            statusLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            statusLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    override func layout() {
        super.layout()
        imageView.frame = bounds
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateContentsScale()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        updateContentsScale()
    }

    private func updateContentsScale() {
        imageView.layer?.contentsScale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
    }

    private func replaceFrameContents(_ image: CGImage?) {
        currentFrameContents = image
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        imageView.layer?.contents = image
        CATransaction.commit()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func display(image: CGImage) {
        if imageView.isHidden { imageView.isHidden = false }
        if !statusLabel.isHidden { statusLabel.isHidden = true }
        replaceFrameContents(image)
    }

    func clearFrame() {
        replaceFrameContents(nil)
        imageView.isHidden = true
        statusLabel.isHidden = true
    }

    func display(notice: TouchBarCaptureNotice) {
        statusLabel.font = .systemFont(ofSize: 10, weight: .medium)
        statusLabel.stringValue = notice.description
        statusLabel.toolTip = notice.description
        statusLabel.isHidden = false
        addSubview(statusLabel, positioned: .above, relativeTo: imageView)
    }

    func display(error: TouchBarCaptureError) {
        statusLabel.font = .systemFont(ofSize: 10, weight: .medium)
        statusLabel.stringValue = error.localizedDescription
        statusLabel.toolTip = statusLabel.stringValue
        statusLabel.isHidden = false
        addSubview(statusLabel, positioned: .above, relativeTo: imageView)
    }

    func displaySoftwareWorkspaceIdle() {
        clearFrame()
        statusLabel.font = .systemFont(ofSize: 11, weight: .medium)
        statusLabel.stringValue = "镜像不可用。请从状态栏菜单选择「切换 Touch Bar / Workspace」进入工作台。"
        statusLabel.toolTip = statusLabel.stringValue
        statusLabel.isHidden = false
        addSubview(statusLabel, positioned: .above, relativeTo: imageView)
    }
}

@MainActor
final class TouchBarWindowController: NSWindowController, NSWindowDelegate {
    private let rootView: TouchBarRootView
    private let capture: TouchBarCapture
    private let capsuleView: DesktopCapsuleView
    private let capsuleController: DesktopCapsuleController
    private var spaceVisibilityMonitor: DesktopSpaceVisibilityMonitor?
    private let functionKeyMonitor: TouchBarFunctionKeyMonitor
    private let quotaStore = QuotaSnapshotStore()
    private var workspaceTouchBarController: WorkspaceTouchBarController?
    private let switcherTouchBarController = SwitcherTouchBarController()
    private let wakeTouchBarController = DesktopWakeTouchBarController()
    private var isSynchronizingTouchBar = false

    private var capturedPixels: CGSize?
    private var screenObserver: NSObjectProtocol?
    private var updatingGeometry = false
    private var workspaceObservers: [NSObjectProtocol] = []
    private var resumeToWorkspace = false

    private var isHardwareSessionPaused = false
    private var isRunning = false
    private var workspaceGeneration: UInt64 = 0
    private var loadRefreshTask: Task<Void, Never>?
    private var quotaRefreshTask: Task<Void, Never>?
    private var hardwareResumeTask: Task<Void, Never>?
    private var unlockObserver: NSObjectProtocol?
    private static let hardwareResumeSettle: Duration = .milliseconds(800)
    private static let powerLogger = Logger(subsystem: "com.toubarreplace.app", category: "Power")
    private var launchingApps: Set<String> = []

    private var usesHardwareWorkspaceFallback = false
    var onPixelSizeChanged: ((CGSize) -> Void)?

    var onOpenSettings: (() -> Void)?
    var onApplicationLaunchFailed: ((String, String) -> Void)?

    var onQuotaProvidersChanged: (() -> Void)?

    init() {
        let scale = NSScreen.main?.backingScaleFactor ?? 2
        let initialMirrorSize = TouchBarWindowMetrics.pointSize(
            forPixelSize: TouchBarPreferences.mirrorPixelSize,
            backingScaleFactor: scale
        )

        let initialRootSize = TouchBarWindowMetrics.rootSize(
            forMirrorSize: initialMirrorSize
        )
        rootView = TouchBarRootView(
            frame: NSRect(origin: .zero, size: initialRootSize)
        )
        capsuleView = DesktopCapsuleView(content: rootView)

        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: initialMirrorSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false

        panel.isMovableByWindowBackground = false
        panel.ignoresMouseEvents = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.minSize = DesktopCapsuleLayout.minimumSize
        panel.animationBehavior = .none
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.contentView = capsuleView

        capsuleController = DesktopCapsuleController(window: panel, view: capsuleView)
        let functionKeyMonitor = TouchBarFunctionKeyMonitor()
        self.functionKeyMonitor = functionKeyMonitor
        let frameDelivery = TouchBarFrameDeliveryCoalescer {
            [weak rootView, weak functionKeyMonitor] image in
            functionKeyMonitor?.refresh()
            rootView?.displayCapture(image: image)
        }
        capture = TouchBarCapture(
            onFrame: { image in
                frameDelivery.submit(image)
            },
            onNotice: { [weak rootView] notice in
                Task { @MainActor in
                    rootView?.displayCapture(notice: notice)
                }
            },
            onError: { [weak rootView] error in
                Task { @MainActor in
                    rootView?.displayCapture(error: error)
                }
            },
            onRightEdgeChanged: { [weak switcherTouchBarController] blank in
                DispatchQueue.main.async {
                    switcherTouchBarController?.rightEdgeChanged(blank: blank)
                }
            }
        )

        super.init(window: panel)
        rootView.onCaptureSizeChanged = { [weak self] size in
            guard let self else { return }
            self.capturedPixels = size
            if TouchBarPreferences.automaticMirrorSize { self.refreshMirrorSize() }
            self.capsuleController.finishInitialSizing()
        }
        functionKeyMonitor.onChange = { [weak self] pressed in
            if !pressed { self?.reconcilePhysicalTouchBar() }
        }
        spaceVisibilityMonitor = DesktopSpaceVisibilityMonitor(window: panel) { [weak self] expanded in
            self?.capsuleController.setExpanded(expanded)
        }
        panel.delegate = self
        wakeTouchBarController.onWake = { [weak self] in
            guard let self, self.isRunning, !self.capsuleController.isExpanded else { return }
            self.capsuleController.show()
        }
        wakeTouchBarController.onTouchReleased = { [weak self] in self?.synchronizePhysicalTouchBar() }
        installWorkspaceActions()
        configureDesktopCapsule()
        installWorkspaceObservers()
        onPixelSizeChanged?(mirrorPixelSize)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        if workspaceObservers.isEmpty { installWorkspaceObservers() }

        configureDesktopCapsule(on: NSScreen.main, animated: false)
        capsuleController.start(waitForFirstFrame: !usesSoftwareWorkspace
            && TouchBarPreferences.automaticMirrorSize && capturedPixels == nil)

        capsuleController.onExpansionChanged = { [weak self] _ in
            self?.synchronizePhysicalTouchBar()
            self?.updateWorkspaceRefreshActivity()
        }
        capsuleController.onAnimationStarted = { [weak self] in self?.synchronizePhysicalTouchBar() }
        capsuleController.onAnimationCompleted = { [weak self] in self?.synchronizePhysicalTouchBar() }

        let enterWorkspace =
            SoftwareWorkspaceLaunchPolicy.shouldEnterWorkspaceAtLaunch(
                usesSoftwareWorkspace: usesSoftwareWorkspace,
                preferredScene: WorkspacePreferences.startupScene
            )
        if enterWorkspace {
            if usesSoftwareWorkspace {
                enterSoftwareWorkspace()
            } else {
                enterHardwareWorkspace(isLaunch: true)
            }
        } else {
            if usesSoftwareWorkspace {
                rootView.surfaceView.displaySoftwareWorkspaceIdle()
            }
            presentPhysicalSwitcherIfNeeded()
            updateDesktopInteraction()
        }
        configureDesktopCapsule()
        synchronizePhysicalTouchBar()
        spaceVisibilityMonitor?.start()
    }

    func stop() {
        isRunning = false
        hardwareResumeTask?.cancel()
        hardwareResumeTask = nil
        spaceVisibilityMonitor?.stop()
        cancelWorkspaceAsyncWork(invalidateSession: true)
        workspaceTouchBarController?.dismiss()
        switcherTouchBarController.dismiss()
        wakeTouchBarController.dismiss()
        capsuleController.stop()
        functionKeyMonitor.stop()
        capture.shutdown()
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
            self.screenObserver = nil
        }
        let center = NSWorkspace.shared.notificationCenter
        workspaceObservers.forEach(center.removeObserver)
        workspaceObservers.removeAll()
        if let unlockObserver {
            DistributedNotificationCenter.default().removeObserver(unlockObserver)
            self.unlockObserver = nil
        }
    }

    func suppressPhysicalSwitcherCloseBox() {
        if wakeTouchBarController.isPresented { wakeTouchBarController.present() }
        else { switcherTouchBarController.suppressCloseBox() }
    }

    func ensurePhysicalSwitcherPresented() {
        synchronizePhysicalTouchBar()
        suppressPhysicalSwitcherCloseBox()
    }

    func toggleDesktopCapsule() {
        capsuleController.toggle()
    }

    private(set) var mirrorPixelSize = TouchBarPreferences.mirrorPixelSize

    func refreshMirrorSize() {
        guard !updatingGeometry, let window, let screen = window.screen ?? NSScreen.main else { return }
        updatingGeometry = true
        defer { updatingGeometry = false }
        configureDesktopCapsule(on: screen, animated: false)
        spaceVisibilityMonitor?.refresh()
        onPixelSizeChanged?(mirrorPixelSize)
    }

    func setMirrorPixelSize(_ pixelSize: CGSize) {
        TouchBarPreferences.mirrorPixelSize = CGSize(
            width: max(pixelSize.width.rounded(), 1),
            height: max(pixelSize.height.rounded(), 1)
        )
        configureDesktopCapsule()
        onPixelSizeChanged?(mirrorPixelSize)
    }

    var workspaceStartupScene: WorkspaceStartupScene {
        WorkspacePreferences.startupScene
    }

    func setWorkspaceStartupScene(_ scene: WorkspaceStartupScene) {
        WorkspacePreferences.startupScene = scene
    }

    func windowDidChangeBackingProperties(_ notification: Notification) {
        refreshMirrorSize()
    }

    func windowDidChangeScreen(_ notification: Notification) {
        refreshMirrorSize()
    }

    private func installWorkspaceActions() {
        rootView.configureWorkspaceView = { [weak self] view in
            view.onCollapse = { [weak self] in self?.capsuleController.setExpanded(false) }
            view.onToggleWorkspace = { [weak self] in self?.toggleWorkspace() }
            view.onOpenSettings = { [weak self] in self?.onOpenSettings?() }
            view.onOpenCustomApp = { [weak self] app in self?.openCustomWorkspaceApp(app) }
            if let self {
                view.showQuota(self.quotaStore.boardState())
            }
        }
        switcherTouchBarController.onCollapse = { [weak self] in self?.capsuleController.setExpanded(false) }
        switcherTouchBarController.onToggleWorkspace = { [weak self] in
            self?.toggleWorkspace()
        }
    }

    private func physicalWorkspace() -> WorkspaceTouchBarController {
        if let workspaceTouchBarController { return workspaceTouchBarController }
        let controller = WorkspaceTouchBarController()
        controller.onCollapse = { [weak self] in self?.capsuleController.setExpanded(false) }
        controller.onToggleWorkspace = { [weak self] in self?.toggleWorkspace() }
        controller.onOpenSettings = { [weak self] in self?.onOpenSettings?() }
        controller.onOpenCustomApp = { [weak self] app in self?.openCustomWorkspaceApp(app) }
        controller.onPresentationInterrupted = { [weak self] in self?.handleWorkspacePresentationInterrupted() }
        workspaceTouchBarController = controller
        return controller
    }

    private var usesSoftwareWorkspace: Bool {
        TouchBarHardwareCapability.usesSoftwareWorkspace
    }

    private func updateDesktopInteraction() {
        let softwareControls = (usesSoftwareWorkspace || usesHardwareWorkspaceFallback)
            && (rootView.scene == .mirror || rootView.showsWorkspaceFallback)
        let ignores = DesktopTouchBarPolicy.ignoresPointer(expanded: capsuleController.isExpanded,
            animating: capsuleController.isAnimating, softwareControls: softwareControls)
        window?.ignoresMouseEvents = ignores
        capsuleView.contentAcceptsMouseEvents = !ignores
        updateFunctionKeyMonitoring()
    }

    private func updateFunctionKeyMonitoring() {
        if isRunning && !isHardwareSessionPaused && !usesSoftwareWorkspace {
            functionKeyMonitor.start()
        } else {
            functionKeyMonitor.stop()
        }
    }

    private func configureDesktopCapsule(on target: NSScreen? = nil, animated: Bool = true) {
        let screen = target ?? window?.screen ?? NSScreen.main
        let scale = screen?.backingScaleFactor ?? 2
        if TouchBarPreferences.automaticMirrorSize, let capturedPixels, let screen {
            mirrorPixelSize = TouchBarWindowMetrics.matchedPixels(
                capture: capturedPixels, pixelsPerBarPixel: TouchBarWindowMetrics.displayScale(for: screen),
                availableWidth: screen.visibleFrame.width * scale
            )
        } else {
            mirrorPixelSize = TouchBarPreferences.mirrorPixelSize
        }
        capsuleController.configure(pixelSize: mirrorPixelSize, backingScaleFactor: scale,
                                    screenFrame: screen?.frame, animated: animated)
    }

    private var desktopTouchBarPresentation: DesktopTouchBarPresentation {
        DesktopTouchBarPolicy.presentation(running: isRunning, paused: isHardwareSessionPaused,
            expanded: capsuleController.isExpanded, animating: capsuleController.isAnimating,
            trackingWakeTouch: wakeTouchBarController.isTrackingTouch)
    }

    private func synchronizePhysicalTouchBar() {
        guard !isSynchronizingTouchBar else { return }
        isSynchronizingTouchBar = true
        defer {
            isSynchronizingTouchBar = false
            updateDesktopInteraction()
        }
        guard !usesSoftwareWorkspace else { return }
        switch desktopTouchBarPresentation {
        case .inactive:
            wakeTouchBarController.dismiss()
            workspaceTouchBarController?.dismiss()
            switcherTouchBarController.dismiss()
            capture.stop()
        case .wake:
            rootView.suppressesCapture = true
            capture.pause()
            workspaceTouchBarController?.dismiss()
            switcherTouchBarController.dismiss()
            wakeTouchBarController.present()
        case .scene:
            let restoringWorkspace = wakeTouchBarController.isPresented && rootView.scene == .workspace
            if restoringWorkspace { rootView.beginSceneTransitionCover() }
            wakeTouchBarController.dismiss()
            if rootView.scene == .workspace {
                if workspaceTouchBarController?.isPresented != true {
                    completeHardwareWorkspacePresentation(isLaunch: true)
                }
            } else {
                presentPhysicalSwitcherIfNeeded()
            }
            rootView.suppressesCapture = false
            capture.start()
            if restoringWorkspace { rootView.scheduleSceneTransitionCoverFade() }
        }
    }

    private func reconcilePhysicalTouchBar() {
        guard isRunning, !isHardwareSessionPaused, !usesSoftwareWorkspace else { return }
        switcherTouchBarController.reconcilePresentation()
        workspaceTouchBarController?.reconcilePresentation()
        wakeTouchBarController.reconcilePresentation()
    }

    private func presentPhysicalSwitcherIfNeeded() {
        guard isRunning, rootView.scene == .mirror else { return }
        guard desktopTouchBarPresentation == .scene else { synchronizePhysicalTouchBar(); return }
        guard !usesSoftwareWorkspace, !usesHardwareWorkspaceFallback else {
            switcherTouchBarController.dismiss()
            return
        }
        switcherTouchBarController.present()
    }

    private func enterSoftwareWorkspace() {
        beginWorkspaceSession()
        rootView.setScene(.workspace)
        rootView.setWorkspaceFallbackVisible(true)
        updateDesktopInteraction()
        refreshQuotaDisplay()
        configureDesktopCapsule()
    }

    func toggleWorkspace() {
        switch rootView.scene {
        case .mirror:
            if usesSoftwareWorkspace {
                enterSoftwareWorkspace()
                return
            }
            enterHardwareWorkspace(isLaunch: false)
        case .workspace:
            closeWorkspace()
        }
    }

    private func enterHardwareWorkspace(isLaunch: Bool) {
        beginWorkspaceSession()
        if !isLaunch {
            rootView.beginSceneTransitionCover()
        }
        rootView.setScene(.workspace)
        switcherTouchBarController.dismiss()
        guard desktopTouchBarPresentation == .scene else {
            rootView.setWorkspaceFallbackVisible(true)
            refreshQuotaDisplay()
            configureDesktopCapsule()
            synchronizePhysicalTouchBar()
            return
        }

        completeHardwareWorkspacePresentation(isLaunch: isLaunch)
    }

    private func completeHardwareWorkspacePresentation(isLaunch: Bool) {
        guard desktopTouchBarPresentation == .scene else { return }
        do {
            try physicalWorkspace().present()
            usesHardwareWorkspaceFallback = false
            rootView.setWorkspaceFallbackVisible(false)
            updateDesktopInteraction()
        } catch {
            usesHardwareWorkspaceFallback = true
            rootView.setWorkspaceFallbackVisible(true)
            updateDesktopInteraction()
            configureDesktopCapsule()
            refreshQuotaDisplay()
            if !isLaunch {
                rootView.scheduleSceneTransitionCoverFade()
            }
            return
        }

        refreshQuotaDisplay()
        rootView.suppressesCapture = false
        capture.start()
        configureDesktopCapsule()
        if !isLaunch {
            rootView.scheduleSceneTransitionCoverFade()
        }
    }

    private func closeWorkspace() {
        cancelWorkspaceAsyncWork(invalidateSession: true)
        if !usesSoftwareWorkspace {
            rootView.beginSceneTransitionCover()
            workspaceTouchBarController?.dismiss()
        }
        rootView.setWorkspaceFallbackVisible(false)
        rootView.setScene(.mirror)
        if usesSoftwareWorkspace {
            rootView.surfaceView.displaySoftwareWorkspaceIdle()
        }
        updateDesktopInteraction()
        usesHardwareWorkspaceFallback = false
        configureDesktopCapsule()
        presentPhysicalSwitcherIfNeeded()
        if !usesSoftwareWorkspace { rootView.scheduleSceneTransitionCoverFade() }
    }

    private func handleWorkspacePresentationInterrupted() {
        guard rootView.scene == .workspace else { return }

        guard !usesSoftwareWorkspace else { return }

        resumeToWorkspace = true
        cancelWorkspaceAsyncWork(invalidateSession: true)
        rootView.beginSceneTransitionCover()
        rootView.setWorkspaceFallbackVisible(false)
        rootView.setScene(.mirror)
        presentPhysicalSwitcherIfNeeded()
        updateDesktopInteraction()
        rootView.scheduleSceneTransitionCoverFade()
    }

    func reloadCustomAppsFromPreferences() {
        rootView.loadedWorkspaceView?.reloadCustomAppsFromPreferences()
        workspaceTouchBarController?.reloadCustomAppsFromPreferences()
    }

    func quotaProviderChoices() -> [QuotaProviderChoice] {
        let live = quotaStore.providerChoices()
        return live.isEmpty ? WorkspacePreferences.seenQuotaProviders : live
    }

    var quotaPreviewState: QuotaBoardState { quotaStore.boardState() }

    func reloadQuotaVisibilityFromPreferences() {
        applyQuotaPlate()
    }

    private func refreshQuotaDisplay() {
        applyQuotaPlate()
        updateWorkspaceRefreshActivity()
    }

    private func applyQuotaPlate() {
        let state = quotaStore.boardState()
        rootView.loadedWorkspaceView?.showQuota(state)
        workspaceTouchBarController?.showQuota(state)
    }

    private func updateWorkspaceRefreshActivity() {
        guard isRunning, !isHardwareSessionPaused, capsuleController.isExpanded, rootView.scene == .workspace else {
            cancelWorkspaceAsyncWork(invalidateSession: false)
            return
        }
        guard quotaRefreshTask == nil else { return }
        let generation = workspaceGeneration
        loadRefreshTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                let percent = await WindowServerLoad.sample()
                guard !Task.isCancelled, self?.canUpdateWorkspace(from: generation) == true else { return }
                self?.rootView.loadedWorkspaceView?.showWindowServerLoad(percent)
                self?.workspaceTouchBarController?.showWindowServerLoad(percent)
                try? await Task.sleep(for: .seconds(3), tolerance: .milliseconds(300))
            }
        }
        quotaRefreshTask = Task { @MainActor [weak self] in
            await self?.loadOpenUsageQuota(generation: generation)
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(QuotaRefreshSchedule.interval), tolerance: .seconds(5))
                guard !Task.isCancelled else { return }
                await self?.loadOpenUsageQuota(generation: generation)
            }
        }
    }

    private func loadOpenUsageQuota(generation: UInt64) async {
        guard !Task.isCancelled, canUpdateWorkspace(from: generation) else { return }
        do {
            let pools = try await OpenUsageQuotaReader.fetch()
            guard !Task.isCancelled, canUpdateWorkspace(from: generation) else { return }
            quotaStore.replace(pools)
            WorkspacePreferences.rememberSeenQuotaProviders(pools)
            onQuotaProvidersChanged?()
        } catch {
            guard !Task.isCancelled, canUpdateWorkspace(from: generation) else { return }
        }
        applyQuotaPlate()
    }

    private func openCustomWorkspaceApp(_ app: CustomWorkspaceApp) {
        guard launchingApps.insert(app.applicationPath).inserted else { return }
        let generation = workspaceGeneration
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.launchingApps.remove(app.applicationPath) }
            do {
                try await CustomWorkspaceAppLauncher.open(app)
                self.reconcilePhysicalTouchBar()
            } catch {
                guard self.canUpdateWorkspace(from: generation) else { return }
                self.onApplicationLaunchFailed?(app.displayName, error.localizedDescription)
            }
        }
    }

    @discardableResult
    private func beginWorkspaceSession() -> UInt64 {
        cancelWorkspaceAsyncWork(invalidateSession: false)
        workspaceGeneration &+= 1
        return workspaceGeneration
    }

    private func cancelWorkspaceAsyncWork(invalidateSession: Bool) {
        loadRefreshTask?.cancel()
        loadRefreshTask = nil
        quotaRefreshTask?.cancel()
        quotaRefreshTask = nil
        if invalidateSession {
            workspaceGeneration &+= 1
        }
    }

    private func canUpdateWorkspace(from generation: UInt64) -> Bool {
        WorkspaceAsyncSessionPolicy.canUpdate(
            capturedGeneration: generation,
            currentGeneration: workspaceGeneration,
            scene: rootView.scene
        )
    }

    private func installWorkspaceObservers() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshMirrorSize() }
        }
        let center = NSWorkspace.shared.notificationCenter
        workspaceObservers.append(center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.functionKeyMonitor.refresh()
                self?.reconcilePhysicalTouchBar()
            }
        })
        let pauseNotifications: [Notification.Name] = [
            NSWorkspace.sessionDidResignActiveNotification,
            NSWorkspace.screensDidSleepNotification,
            NSWorkspace.willSleepNotification,
        ]
        let resumeNotifications: [Notification.Name] = [
            NSWorkspace.sessionDidBecomeActiveNotification,
            NSWorkspace.screensDidWakeNotification,
            NSWorkspace.didWakeNotification,
        ]

        for name in pauseNotifications {
            workspaceObservers.append(
                center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    Task { @MainActor [weak self] in self?.pauseHardwareSession(reason: name) }
                }
            )
        }

        for name in resumeNotifications {
            workspaceObservers.append(
                center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    Task { @MainActor [weak self] in self?.scheduleHardwareSessionResume(reason: name) }
                }
            )
        }

        if unlockObserver == nil {
            let unlocked = Notification.Name("com.apple.screenIsUnlocked")
            unlockObserver = DistributedNotificationCenter.default().addObserver(
                forName: unlocked, object: nil, queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in self?.scheduleHardwareSessionResume(reason: unlocked) }
            }
        }
    }

    private func pauseHardwareSession(reason: Notification.Name) {
        hardwareResumeTask?.cancel()
        hardwareResumeTask = nil
        guard isRunning else { return }
        Self.powerLogger.notice("pause hardware session: \(reason.rawValue, privacy: .public)")
        resumeToWorkspace = WorkspaceSleepPausePolicy.latchedResumeToWorkspace(
            alreadyPaused: isHardwareSessionPaused,
            latchedResume: resumeToWorkspace,
            sceneIsWorkspace: rootView.scene == .workspace
        )
        isHardwareSessionPaused = true
        updateWorkspaceRefreshActivity()
        wakeTouchBarController.dismiss()
        updateFunctionKeyMonitoring()
        if rootView.scene == .workspace, !usesSoftwareWorkspace {
            workspaceTouchBarController?.dismiss()
        }
        switcherTouchBarController.dismiss()
        capture.shutdown()
    }

    private func scheduleHardwareSessionResume(reason: Notification.Name) {
        guard isRunning else { return }
        Self.powerLogger.notice("schedule hardware session resume: \(reason.rawValue, privacy: .public)")
        hardwareResumeTask?.cancel()
        hardwareResumeTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: Self.hardwareResumeSettle) }
            catch { return }
            guard !Task.isCancelled, let self else { return }
            self.hardwareResumeTask = nil
            self.resumeHardwareSession()
        }
    }

    private func resumeHardwareSession() {
        guard isRunning else { return }
        Self.powerLogger.notice("resume hardware session")
        rootView.suppressesCapture = true
        capture.shutdown()
        wakeTouchBarController.dismiss()
        workspaceTouchBarController?.dismiss()
        switcherTouchBarController.dismiss()
        isHardwareSessionPaused = false
        if usesSoftwareWorkspace {
            if rootView.scene != .workspace {
                enterSoftwareWorkspace()
            }
        } else if resumeToWorkspace && rootView.scene != .workspace {
            enterHardwareWorkspace(isLaunch: true)
        }
        resumeToWorkspace = false
        synchronizePhysicalTouchBar()
        updateWorkspaceRefreshActivity()
    }
}
