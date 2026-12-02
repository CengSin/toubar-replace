import AppKit
import Darwin
import UniformTypeIdentifiers

@MainActor
final class ToubarReplaceAppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: TouchBarWindowController?
    private var statusItem: NSStatusItem?
    private var settingsWindowController: TouchBarSettingsWindowController?
    private var terminationSignalSources: [any DispatchSourceSignal] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        TouchBarPresentationModeGuard.restoreAfterUnexpectedExit(
            overrideMode: WorkspaceTouchBarLayout.presentationMode
        )
        installTerminationSignalHandlers()
        let controller = TouchBarWindowController()
        controller.onPixelSizeChanged = { [weak self] pixelSize in
            self?.settingsWindowController?.updatePixelSize(pixelSize)
        }
        controller.onOpenSettings = { [weak self] in
            self?.showSettings()
        }
        controller.onApplicationLaunchFailed = { [weak self] name, reason in
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "无法打开「\(name)」"
            alert.informativeText = reason
            alert.addButton(withTitle: "完成")
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
            self?.windowController?.suppressPhysicalSwitcherCloseBox()
            alert.runModal()
            if self?.settingsWindowController?.window?.isVisible != true {
                NSApp.setActivationPolicy(.accessory)
            }
            self?.windowController?.ensurePhysicalSwitcherPresented()
        }
        controller.onQuotaProvidersChanged = { [weak self] in
            guard let self, let settings = self.settingsWindowController else {
                return
            }
            settings.reloadQuotaProviderRows(
                self.windowController?.quotaProviderChoices()
                    ?? WorkspacePreferences.seenQuotaProviders
            )
        }
        windowController = controller
        installStatusItem()
        controller.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        windowController?.stop()
    }

    private func installTerminationSignalHandlers() {
        for signalNumber in [SIGTERM, SIGINT, SIGHUP] {
            signal(signalNumber, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: signalNumber, queue: .main)
            source.setEventHandler {
                MainActor.assumeIsolated { NSApp.terminate(nil) }
            }
            source.resume()
            terminationSignalSources.append(source)
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {


        windowController?.suppressPhysicalSwitcherCloseBox()
    }

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(
            systemSymbolName: "rectangle.inset.filled",
            accessibilityDescription: "ToubarReplace"
        )

        let menu = NSMenu()
        let capsuleItem = NSMenuItem(title: "显示 / 隐藏 ToubarReplace", action: #selector(toggleCapsule), keyEquivalent: "")
        capsuleItem.target = self
        menu.addItem(capsuleItem)

        let workspaceItem = NSMenuItem(title: "切换 Touch Bar / Workspace", action: #selector(toggleWorkspace), keyEquivalent: "")
        workspaceItem.target = self
        menu.addItem(workspaceItem)

        let settingsItem = NSMenuItem(
            title: "设置…",
            action: #selector(showSettings),
            keyEquivalent: ""
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        let systemSettingsItem = NSMenuItem(
            title: "Touch Bar 系统设置…", action: #selector(openTouchBarSystemSettings), keyEquivalent: ""
        )
        systemSettingsItem.target = self
        menu.addItem(systemSettingsItem)

        let versionItem = NSMenuItem(
            title: "版本 \(ToubarReplaceAppInfo.version)",
            action: nil,
            keyEquivalent: ""
        )
        versionItem.isEnabled = false
        menu.addItem(versionItem)

        let helpItem = NSMenuItem(
            title: "帮助…",
            action: #selector(showHelp),
            keyEquivalent: ""
        )
        helpItem.target = self
        menu.addItem(helpItem)
        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "退出 ToubarReplace",
            action: #selector(quit),
            keyEquivalent: ""
        )
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        statusItem = item
    }

    @objc
    private func showSettings() {
        if settingsWindowController == nil {
            settingsWindowController = makeSettingsWindowController()
            windowController?.onCustomTopLeftChanged = {
                [weak self] topLeft in
                self?.settingsWindowController?.updateCustomTopLeft(topLeft)
            }
        }


        settingsWindowController?.reloadCustomAppsRows()
        settingsWindowController?.reloadQuotaProviderRows(
            windowController?.quotaProviderChoices()
                ?? WorkspacePreferences.seenQuotaProviders
        )
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindowController?.window?.makeKeyAndOrderFront(nil)


        windowController?.suppressPhysicalSwitcherCloseBox()
        DispatchQueue.main.async { [weak self] in
            self?.windowController?.suppressPhysicalSwitcherCloseBox()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.windowController?.suppressPhysicalSwitcherCloseBox()
        }
    }

    private func makeSettingsWindowController()
        -> TouchBarSettingsWindowController
    {
        let position = windowController?.displayPosition
            ?? TouchBarPreferences.displayPosition
        let customTopLeft = windowController?.customTopLeft
            ?? (TouchBarPreferences.hasCustomTopLeft
                ? TouchBarPreferences.customTopLeft
                : .zero)
        let pixelSize = windowController?.mirrorPixelSize
            ?? TouchBarPreferences.mirrorPixelSize
        let switcherFloats = windowController?.workspaceSwitcherFloats
            ?? WorkspacePreferences.floatingSwitcher
        let startupScene = windowController?.workspaceStartupScene
            ?? WorkspacePreferences.startupScene
        return TouchBarSettingsWindowController(
            currentPosition: position,
            currentCustomTopLeft: customTopLeft,
            currentPixelSize: pixelSize,
            currentWorkspaceSwitcherFloats: switcherFloats,
            currentWorkspaceStartupScene: startupScene,
            onPositionChanged: { [weak self] position in
                self?.windowController?.setDisplayPosition(position)
                if let topLeft = self?.windowController?.customTopLeft {
                    self?.settingsWindowController?.updateCustomTopLeft(topLeft)
                }
            },
            onCustomTopLeftChanged: { [weak self] topLeft in
                self?.windowController?.setCustomTopLeft(topLeft)
            },
            onWorkspaceFloatingSwitcherChanged: { [weak self] floats in
                self?.windowController?.setWorkspaceSwitcherFloats(floats)
            },
            onWorkspaceStartupSceneChanged: { [weak self] scene in
                self?.windowController?.setWorkspaceStartupScene(scene)
            },
            onPixelSizeChanged: { [weak self] pixelSize in
                self?.windowController?.setMirrorPixelSize(pixelSize)
            },
            onPickApplication: { [weak self] completion in
                self?.chooseCustomApplication(completion: completion)
            },
            onCustomAppsChanged: { [weak self] in
                self?.windowController?.reloadCustomAppsFromPreferences()
            },
            onQuotaVisibilityChanged: { [weak self] in
                self?.windowController?.reloadQuotaVisibilityFromPreferences()
            },
            onQuotaLayoutChanged: { [weak self] in
                self?.windowController?.reloadWorkspaceRegionLayout()
            },
            onQuotaDisplayStyleChanged: { [weak self] in
                self?.windowController?.reloadQuotaVisibilityFromPreferences()
            },
            onWindowClosed: { [weak self] in
                self?.settingsWindowController = nil
                NSApp.setActivationPolicy(.accessory)
                self?.windowController?.ensurePhysicalSwitcherPresented()
            },
            onDesktopThemeChanged: { [weak self] in
                self?.windowController?.reloadDesktopTheme()
            }
        )
    }

    @objc
    private func openTouchBarSystemSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!)
    }

    @objc
    private func showHelp() {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "ToubarReplace 帮助"
        alert.informativeText = """
        Touch Bar 的显示内容与 Fn 行为，请在“系统设置 → 键盘 → 触控栏设置”中调整。

        如果镜像窗口显示 Touch Bar 错误，请打开“终端”并依次执行以下命令，随后等待几秒钟让显示流自动恢复：

        \(ToubarReplaceAppInfo.recoveryCommands)

        这些命令会恢复 Control Strip 的默认布局并重启 ControlStrip。
        """
        alert.addButton(withTitle: "完成")

        let settingsIsVisible =
            settingsWindowController?.window?.isVisible == true
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
        if !settingsIsVisible {
            NSApp.setActivationPolicy(.accessory)
        }
        windowController?.ensurePhysicalSwitcherPresented()
    }

    @objc
    private func toggleCapsule() { windowController?.toggleDesktopCapsule() }

    @objc
    private func toggleWorkspace() { windowController?.toggleWorkspace() }

    private func chooseCustomApplication(
        completion: @escaping (URL?) -> Void
    ) {
        let panel = NSOpenPanel()
        panel.title = "选择常用应用"
        panel.prompt = "选择"
        panel.message = "固定到 Workspace 应用区（最多 5 个，在设置中管理）"
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.treatsFilePackagesAsDirectories = false
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(
            fileURLWithPath: "/Applications",
            isDirectory: true
        )



        if let settingsWindow = settingsWindowController?.window,
            settingsWindow.isVisible
        {
            panel.beginSheetModal(for: settingsWindow) { response in
                Task { @MainActor in
                    completion(response == .OK ? panel.url : nil)
                }
            }
            return
        }

        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            Task { @MainActor in
                let applicationURL = response == .OK ? panel.url : nil
                if self?.settingsWindowController?.window?.isVisible != true {
                    NSApp.setActivationPolicy(.accessory)
                }
                self?.windowController?.ensurePhysicalSwitcherPresented()
                completion(applicationURL)
            }
        }
    }

    @objc
    private func quit() {
        NSApp.terminate(nil)
    }
}

@main
@MainActor
struct ToubarReplaceMain {
    static func main() async {
        if CommandLine.arguments.contains("--smoke-test") {
            let failures = await ToubarReplaceSmokeTest.failures()
            guard failures.isEmpty else {
                let message = "ToubarReplace smoke test failed:\n"
                    + failures.map { "- \($0)" }.joined(separator: "\n")
                    + "\n"
                FileHandle.standardError.write(Data(message.utf8))
                exit(EXIT_FAILURE)
            }
            print("ToubarReplace smoke test passed")
            return
        }
        let application = NSApplication.shared
        let delegate = ToubarReplaceAppDelegate()
        application.delegate = delegate
        application.run()
    }
}
