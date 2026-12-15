import AppKit
import CoreGraphics
import Foundation

@MainActor
private final class SmokeFrameDeliveryProbe {
    var deliveredWidths: [Int] = []
}

enum ToubarReplaceSmokeTest {
    @MainActor
    static func failures() async -> [String] {
        enum CustomAppOpenTestError: Error {
            case rejected
        }

        var failures: [String] = []
        failures.append(contentsOf: await DesktopThemeSmokeTest.failures())
        failures.append(contentsOf: DesktopCapsuleSmokeTest.failures())
        failures.append(contentsOf: await TouchBarCaptureSmokeTest.failures())
        failures.append(contentsOf: await TouchBarPresentationRecoverySmokeTest.failures())
        do {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                let completion = CustomWorkspaceAppLaunchCompletion(continuation)
                completion.finish(.failure(CustomWorkspaceAppLaunchError.timedOut))
                completion.finish(.success(()))
            }
            failures.append("a stalled app launch must report its timeout")
        } catch CustomWorkspaceAppLaunchError.timedOut {
        } catch {
            failures.append("app launch timeout must retain its error")
        }
        do {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                let completion = CustomWorkspaceAppLaunchCompletion(continuation)
                completion.finish(.success(()))
                completion.finish(.failure(CustomWorkspaceAppLaunchError.timedOut))
            }
        } catch {
            failures.append("a completed app launch must ignore a late timeout")
        }
        let glassKey = TouchBarPreferences.glassThemeKey
        let savedGlass = UserDefaults.standard.object(forKey: glassKey)
        defer {
            if let savedGlass { UserDefaults.standard.set(savedGlass, forKey: glassKey) }
            else { UserDefaults.standard.removeObject(forKey: glassKey) }
        }
        UserDefaults.standard.removeObject(forKey: glassKey)
        expect(!TouchBarPreferences.glassThemeEnabled,
               "missing glass preference must preserve black theme", failures: &failures)
        for enabled in [true, false] {
            TouchBarPreferences.glassThemeEnabled = enabled
            expect(TouchBarPreferences.glassThemeEnabled == enabled,
                   "manual glass preference must persist", failures: &failures)
            for supported in [true, false] {
                expect(DesktopThemePolicy.effectiveTheme(enabled: enabled, supportsGlass: supported)
                       == (enabled && supported ? .glass : .black),
                       "theme must depend only on manual choice and OS support", failures: &failures)
            }
        }
        let themeKey = TouchBarPreferences.desktopThemeKey
        let savedTheme = UserDefaults.standard.object(forKey: themeKey)
        defer {
            if let savedTheme { UserDefaults.standard.set(savedTheme, forKey: themeKey) }
            else { UserDefaults.standard.removeObject(forKey: themeKey) }
        }
        UserDefaults.standard.removeObject(forKey: themeKey)
        TouchBarPreferences.glassThemeEnabled = true
        expect(TouchBarPreferences.desktopTheme == .glass,
               "an existing glass checkbox must migrate to the glass theme", failures: &failures)
        TouchBarPreferences.desktopTheme = .smoke
        expect(TouchBarPreferences.desktopTheme == .smoke && !TouchBarPreferences.glassThemeEnabled,
               "choosing smoke must persist and clear the legacy glass flag", failures: &failures)
        for theme in DesktopTheme.allCases {
            expect(DesktopThemePolicy.effectiveTheme(preferred: theme, supportsGlass: false)
                   == (theme == .glass ? .black : theme)
                   && DesktopThemePolicy.effectiveTheme(preferred: theme, supportsGlass: true) == theme,
                   "only glass depends on OS support; smoke works everywhere", failures: &failures)
        }

        let guardSuite = "ToubarReplace.smoke.presentationModeGuard"
        if let defaults = UserDefaults(suiteName: guardSuite) {
            defaults.removePersistentDomain(forName: guardSuite)
            expect(TouchBarPresentationModeGuard.beginOverride(
                currentMode: "appWithControlStrip", overrideMode: "app", defaults: defaults) == "appWithControlStrip",
                   "the first override must remember the user's mode", failures: &failures)
            expect(TouchBarPresentationModeGuard.beginOverride(
                currentMode: "app", overrideMode: "app", defaults: defaults) == "appWithControlStrip",
                   "a leftover override from a killed run must not replace the user's mode", failures: &failures)
            TouchBarPresentationModeGuard.endOverride(defaults: defaults)
            expect(TouchBarPresentationModeGuard.beginOverride(
                currentMode: nil, overrideMode: "app", defaults: defaults) == nil
                   && TouchBarPresentationModeGuard.beginOverride(
                       currentMode: "app", overrideMode: "app", defaults: defaults) == nil,
                   "an absent user mode must still be restored by removal after a crash", failures: &failures)
            TouchBarPresentationModeGuard.endOverride(defaults: defaults)
            expect(defaults.object(forKey: TouchBarPresentationModeGuard.pendingKey) == nil,
                   "a clean dismissal must clear the crash marker", failures: &failures)
            defaults.removePersistentDomain(forName: guardSuite)
        }

        if let space = CGColorSpace(name: CGColorSpace.sRGB),
           let context = CGContext(data: nil, width: 2, height: 1, bitsPerComponent: 8, bytesPerRow: 8,
                                   space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) {
            context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
            context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
            context.fill(CGRect(x: 1, y: 0, width: 1, height: 1))
            let keyed = context.makeImage().flatMap(MirrorSmokeFrameKeyer.keyed)
            let bytes = (keyed?.dataProvider?.data).map { $0 as Data } ?? Data()
            expect(bytes.count >= 8 && bytes[3] == 0 && bytes[7] == 255,
                   "smoke keying must make black transparent and keep white opaque", failures: &failures)
        }
        let shareKey = "ToubarReplace.workspace.quotaShare"
        let savedShare = UserDefaults.standard.object(forKey: shareKey)
        defer {
            if let savedShare { UserDefaults.standard.set(savedShare, forKey: shareKey) }
            else { UserDefaults.standard.removeObject(forKey: shareKey) }
        }
        UserDefaults.standard.removeObject(forKey: shareKey)
        expect(WorkspacePreferences.quotaShare == 0.70,
               "missing quota share must default to 70 percent", failures: &failures)
        for share in [0.30, 0.50, 0.75] {
            WorkspacePreferences.quotaShare = share
            let zones = WorkspaceTouchBarLayout.trayZoneFrames(
                tray: NSRect(x: 0, y: 0, width: 956, height: 30))
            expect(abs(zones.quota.width - floor(944 * share)) < 0.5
                    && zones.apps.maxX == 944 && WorkspacePreferences.quotaShare == share,
                   "quota slider must persist and allocate both zones without overflow", failures: &failures)
        }
        expect(WorkspacePreferences.clampedQuotaShare(-1) == 0.30
                && WorkspacePreferences.clampedQuotaShare(2) == 0.75
                && WorkspacePreferences.clampedQuotaShare(.nan) == 0.70,
               "invalid quota shares must clamp safely", failures: &failures)
        WorkspacePreferences.quotaShare = 0.70


        expect(
            TouchBarWindowMetrics.defaultSize
                == CGSize(width: 1_150, height: 35),
            "default mirror size changed unexpectedly",
            failures: &failures
        )
        expect(
            TouchBarWindowMetrics.minimumSize.width
                < TouchBarWindowMetrics.defaultSize.width,
            "minimum mirror width must be below the default width",
            failures: &failures
        )
        expect(
            TouchBarWindowMetrics.pixelSize(
                forPointSize: CGSize(width: 1_150, height: 35),
                backingScaleFactor: 2
            ) == CGSize(width: 2_300, height: 70),
            "point-to-pixel conversion changed unexpectedly",
            failures: &failures
        )
        expect(
            TouchBarWindowMetrics.rootSize(
                forMirrorSize: TouchBarWindowMetrics.defaultSize
            ) == TouchBarWindowMetrics.defaultSize,
            "mirror root size equals viewport (no attached switcher rail)",
            failures: &failures
        )
        expect(
            TouchBarWindowMetrics.rootSize(
                forMirrorSize: TouchBarWindowMetrics.minimumSize
            ) == TouchBarWindowMetrics.minimumSize,
            "minimum root size equals minimum mirror size",
            failures: &failures
        )
        expect(
            WorkspaceTouchBarLayout.presentationMode == "app"
                && WorkspaceTouchBarLayout.placement == 1,
            "Workspace must use the full-width Touch Bar presentation",
            failures: &failures
        )
        expect(
            MirrorSceneTransition.fadeDuration > 0
                && MirrorSceneTransition.fadeDuration <= 0.3,
            "mirror scene cover fade should be a short crossfade",
            failures: &failures
        )
        expect(
            MirrorSceneTransition.settleDuration > .milliseconds(0)
                && MirrorSceneTransition.settleDuration <= .milliseconds(500),
            "mirror scene cover settle should hide modal-swap glitches briefly",
            failures: &failures
        )
        expect(
            WorkspacePresentationModePolicy.dismissalAction(
                currentMode: "app",
                workspaceMode: "app",
                previousMode: "quickActions",
                hadPreviousMode: true
            ) == .set("quickActions"),
            "closing Workspace must restore the mode saved at presentation",
            failures: &failures
        )
        expect(
            WorkspacePresentationModePolicy.dismissalAction(
                currentMode: "spaces",
                workspaceMode: "app",
                previousMode: "quickActions",
                hadPreviousMode: true
            ) == .preserveCurrent,
            "closing Workspace must preserve a mode changed by the user",
            failures: &failures
        )
        expect(
            WorkspacePresentationModePolicy.dismissalAction(
                currentMode: "app",
                workspaceMode: "app",
                previousMode: nil,
                hadPreviousMode: false
            ) == .remove,
            "closing Workspace must remove an originally absent mode",
            failures: &failures
        )
        expect(
            WorkspacePresentationModePolicy.dismissalAction(
                currentMode: "app",
                workspaceMode: "app",
                previousMode: "app",
                hadPreviousMode: true
            ) == .set("app"),
            "closing Workspace must preserve the user-selected app mode",
            failures: &failures
        )
        expect(
            CustomWorkspaceAppList.maxCount == 5,
            "Workspace custom apps must cap at five favorites",
            failures: &failures
        )
        for count in 0...5 {
            let footer = TouchBarSettingsWindowController.appFooter(count: count)
            expect(footer.button.isEnabled == (count < 5)
                && footer.status.stringValue.contains(count == 5 ? "替换或移除" : "\(count) / 5"),
                "固定应用数量与添加按钮状态应一致", failures: &failures)
        }
        let pinSeed = [
            CustomWorkspaceApp(
                bundleIdentifier: "a.one",
                applicationPath: "/Applications/One.app",
                displayName: "One"
            ),
            CustomWorkspaceApp(
                bundleIdentifier: "a.two",
                applicationPath: "/Applications/Two.app",
                displayName: "Two"
            ),
            CustomWorkspaceApp(
                bundleIdentifier: "a.three",
                applicationPath: "/Applications/Three.app",
                displayName: "Three"
            ),
            CustomWorkspaceApp(
                bundleIdentifier: "a.four",
                applicationPath: "/Applications/Four.app",
                displayName: "Four"
            ),
            CustomWorkspaceApp(
                bundleIdentifier: "a.five",
                applicationPath: "/Applications/Five.app",
                displayName: "Five"
            ),
        ]
        let fullAdd = CustomWorkspaceAppList.adding(
            CustomWorkspaceApp(
                bundleIdentifier: "a.six",
                applicationPath: "/Applications/Six.app",
                displayName: "Six"
            ),
            to: pinSeed
        )
        expect(
            fullAdd == nil,
            "custom app add must refuse when already at maxCount",
            failures: &failures
        )
        let replaceMid = CustomWorkspaceAppList.replacing(
            at: 1,
            with: CustomWorkspaceApp(
                bundleIdentifier: "a.six",
                applicationPath: "/Applications/Six.app",
                displayName: "Six"
            ),
            in: pinSeed
        )
        expect(
            replaceMid?.map(\.bundleIdentifier)
                == ["a.one", "a.six", "a.three", "a.four", "a.five"],
            "custom app replace must update the chosen slot only",
            failures: &failures
        )
        let refreshExisting = CustomWorkspaceAppList.adding(
            CustomWorkspaceApp(
                bundleIdentifier: "a.two",
                applicationPath: "/Applications/Two.app",
                displayName: "Two"
            ),
            to: pinSeed
        )
        expect(
            refreshExisting?.map(\.bundleIdentifier)
                == ["a.one", "a.two", "a.three", "a.four", "a.five"],
            "re-adding an existing custom app must refresh in place",
            failures: &failures
        )
        let removed = CustomWorkspaceAppList.removing(at: 0, from: pinSeed)
        expect(
            removed?.map(\.bundleIdentifier)
                == ["a.two", "a.three", "a.four", "a.five"],
            "custom app remove must drop the chosen slot",
            failures: &failures
        )
        let appendWhenRoom = CustomWorkspaceAppList.adding(
            CustomWorkspaceApp(
                bundleIdentifier: "a.four",
                applicationPath: "/Applications/Four.app",
                displayName: "Four"
            ),
            to: Array(pinSeed.prefix(2))
        )
        expect(
            appendWhenRoom?.map(\.bundleIdentifier)
                == ["a.one", "a.two", "a.four"],
            "custom app add must append when under capacity",
            failures: &failures
        )
        let missingCustomApp = CustomWorkspaceApp(
            bundleIdentifier: "a.missing",
            applicationPath:
                "/private/tmp/ToubarReplaceMissingCustomApp-\(UUID().uuidString).app",
            displayName: "Missing"
        )
        let fallbackCustomAppURL = URL(
            fileURLWithPath: "/Applications/Fallback.app",
            isDirectory: true
        )
        do {
            try await CustomWorkspaceAppLauncher.open(
                missingCustomApp,
                fileManager: .default,
                resolveBundleIdentifier: { _ in fallbackCustomAppURL },
                openApplication: { _ in
                    throw CustomAppOpenTestError.rejected
                }
            )
            failures.append("自定义 App completion error 不得被忽略")
        } catch CustomAppOpenTestError.rejected {

        } catch {
            failures.append("自定义 App 返回了意外错误：\(error)")
        }
        expect(
            WorkspaceTouchBarLayout.totalUnits == 10
                && WorkspaceTouchBarLayout.quotaUnits == 7
                && WorkspaceTouchBarLayout.appsUnits == 3
                && WorkspaceTouchBarLayout.minimumContentWidth == 400
                && WorkspaceTouchBarLayout.designReferenceBarWidth == 1_010
                && WorkspaceTouchBarLayout.maximumContentWidth == 1_010
                && WorkspaceTouchBarLayout.switcherWidth == 44
                && WorkspaceTouchBarLayout.zoneContentInset == 6
                && WorkspaceTouchBarLayout.slotVerticalInset == 3
                && WorkspaceTouchBarLayout.trayTrailingSafeInset == 12
                && WorkspaceTouchBarLayout.quotaGroupMinimumWidth == 144
                && WorkspaceTouchBarLayout.quotaGroupTwoBarMinimumWidth == 104
                && WorkspaceTouchBarLayout.quotaGroupSpacing == 4
                && WorkspaceTouchBarStyle.controlHeight == 30
                && WorkspaceTouchBarStyle.cornerRadius == 7
                && WorkspaceTouchBarStyle.trayCornerRadius == 8
                && WorkspaceTouchBarStyle.agentIconSize == 22
                && WorkspaceTouchBarStyle.itemSpacing == 6
                && WorkspaceTouchBarStyle.canvasInset == 4,
            "Workspace quota 7|3 geometry must stay stable",
            failures: &failures
        )
        let settingsPreferred = WorkspaceTouchBarLayout.preferredContentSize(
            mirrorPixelSize: TouchBarPreferences.defaultMirrorPixelSize,
            backingScaleFactor: 2
        )
        expect(
            abs(
                settingsPreferred.width
                    - WorkspaceTouchBarLayout.maximumContentWidth
            ) < 0.5
                && abs(settingsPreferred.height - 35) < 0.5,
            "preferred Workspace width must cap at hardware-class maximumContentWidth",
            failures: &failures
        )
        let narrowPreferred = WorkspaceTouchBarLayout.preferredContentWidth(
            mirrorPixelSize: CGSize(width: 400, height: 60),
            backingScaleFactor: 2
        )
        expect(
            narrowPreferred == WorkspaceTouchBarLayout.minimumContentWidth,
            "preferred width must not fall below minimumContentWidth",
            failures: &failures
        )
        let midMirrorPreferred = WorkspaceTouchBarLayout.preferredContentWidth(
            mirrorPixelSize: CGSize(width: 1_600, height: 70),
            backingScaleFactor: 2
        )
        expect(
            abs(midMirrorPreferred - 800) < 0.5,
            "preferred width must track mirror points when below the hardware cap",
            failures: &failures
        )
        let strip = WorkspaceTouchBarLayout.stripFrames(
            in: NSRect(
                x: 0,
                y: 0,
                width: WorkspaceTouchBarLayout.designReferenceBarWidth,
                height: 30
            )
        )
        let stripUsable = strip.tray.width
            - WorkspaceTouchBarLayout.trayTrailingSafeInset
        let expectedQuotaWidth = floor(
            stripUsable * CGFloat(WorkspaceTouchBarLayout.quotaUnits)
                / CGFloat(WorkspaceTouchBarLayout.totalUnits)
        )
        expect(
            abs(strip.switcher.width - WorkspaceTouchBarLayout.switcherWidth) < 1
                && strip.tray.minX > strip.switcher.maxX
                && abs(strip.quota.width - expectedQuotaWidth) < 1
                && abs(
                    strip.quota.width + strip.apps.width - stripUsable
                ) < 1
                && abs(
                    strip.switcher.width + WorkspaceTouchBarLayout.switcherContentGap
                        + WorkspaceTouchBarLayout.collapseButtonWidth + WorkspaceTouchBarLayout.collapseContentGap
                        + strip.tray.width
                        + WorkspaceTouchBarStyle.canvasInset * 2
                        - WorkspaceTouchBarLayout.designReferenceBarWidth
                ) < 2,
            "full bar strip: switcher outside; quota 7/10; apps 3/10",
            failures: &failures
        )
        expect(
            abs(
                WorkspaceTouchBarLayout.preferredTrayWidth(
                    mirrorPixelSize: TouchBarPreferences.defaultMirrorPixelSize,
                    backingScaleFactor: 2
                )
                    - (
                        WorkspaceTouchBarLayout.maximumContentWidth
                            - WorkspaceTouchBarLayout.switcherWidth
                            - WorkspaceTouchBarLayout.switcherContentGap
                    )
            ) < 0.5,
            "physical tray width must exclude the escape-slot return control",
            failures: &failures
        )
        let workspaceItemProbe = WorkspaceTouchBarContentView(
            quotaView: NSView(),
            customView: NSView()
        )
        expect(
            abs(
                workspaceItemProbe.intrinsicContentSize.width
                    - WorkspaceTouchBarLayout.preferredTrayWidth()
            ) < 0.5
                && workspaceItemProbe.intrinsicContentSize.width
                    >= WorkspaceTouchBarLayout.minimumContentWidth
                        - WorkspaceTouchBarLayout.switcherWidth
                        - WorkspaceTouchBarLayout.switcherContentGap
                && abs(
                    workspaceItemProbe.intrinsicContentSize.height
                        - WorkspaceTouchBarStyle.controlHeight
                ) < 0.5,
            "Workspace tray item must size to remaining width after the escape-slot return",
            failures: &failures
        )
        expect(
            WorkspaceReturnItemView().fittingSize.width
                <= WorkspaceTouchBarLayout.switcherWidth + 1,
            "physical Workspace return must stay a compact escape-replacement control",
            failures: &failures
        )
        let chromeProbe = WorkspaceChromeButton(
            frame: NSRect(x: 0, y: 0, width: 44, height: 28)
        )
        chromeProbe.highlight(true)
        expect(
            chromeProbe.layer?.borderWidth == 1
                && chromeProbe.layer?.backgroundColor != nil,
            "Workspace chrome button must show pressed chrome while highlighted",
            failures: &failures
        )
        chromeProbe.highlight(false)
        expect(
            chromeProbe.layer?.borderWidth == 0,
            "Workspace chrome button must clear pressed chrome after release",
            failures: &failures
        )
        expect(
            WorkspaceTouchBarStyle.failureSymbolName == nil,
            "undisplayed directories must not use a warning symbol",
            failures: &failures
        )
        let barWidth: CGFloat = 1_000
        let barBounds = NSRect(x: 0, y: 0, width: barWidth, height: 30)
        let fullStrip = WorkspaceTouchBarLayout.stripFrames(in: barBounds)
        let usableTray = fullStrip.tray.width
            - WorkspaceTouchBarLayout.trayTrailingSafeInset
        let expectedFullQuota = floor(
            usableTray * CGFloat(WorkspaceTouchBarLayout.quotaUnits)
                / CGFloat(WorkspaceTouchBarLayout.totalUnits)
        )
        expect(
            fullStrip.tray.maxX <= barWidth - WorkspaceTouchBarStyle.canvasInset + 0.5
                && fullStrip.switcher.minX
                    >= WorkspaceTouchBarStyle.canvasInset - 0.5,
            "strip must stay inside canvas insets",
            failures: &failures
        )
        expect(
            fullStrip.quota.maxX <= fullStrip.apps.minX + 0.5,
            "Workspace quota|apps regions must be separate and ordered",
            failures: &failures
        )
        expect(
            abs(fullStrip.quota.width - expectedFullQuota) < 1,
            "quota region must be 7/10 of usable tray",
            failures: &failures
        )
        expect(
            abs(
                fullStrip.quota.width + fullStrip.apps.width - usableTray
            ) < 1,
            "two zones must cover the usable tray width",
            failures: &failures
        )
        expect(
            WorkspaceTouchBarLayout.customSlotCount(appCount: 2) == 3
                && WorkspaceTouchBarLayout.customSlotCount(appCount: 0) == 1
                && WorkspaceTouchBarLayout.customSlotCount(appCount: 5) == 6,
            "slot counts: apps+settings or empty label",
            failures: &failures
        )
        let quotaPlate = QuotaPlateView(
            frame: NSRect(x: 0, y: 0, width: 360, height: 30)
        )
        quotaPlate.display(.empty)
        quotaPlate.layoutSubtreeIfNeeded()
        expect(
            quotaPlate.groupViews.isEmpty,
            "empty quota plate must have no group views",
            failures: &failures
        )
        let now = Date(timeIntervalSince1970: 1_000_000)
        let grokBuild = QuotaPool(
            provider: .grokBuild,
            windows: [
                QuotaWindow(
                    kind: .fiveHour,
                    remaining: 41,
                    limit: 100,
                    resetAt: now.addingTimeInterval(3 * 3600 + 21 * 60),
                    cycle: 5 * 3600
                ),
                QuotaWindow(
                    kind: .weekly,
                    remaining: 78,
                    limit: 100,
                    resetAt: now.addingTimeInterval(4 * 86400),
                    cycle: 7 * 86400
                ),
            ],
            fetchedAt: now
        )
        let grokBots = QuotaPool(
            provider: .grokBots,
            windows: [
                QuotaWindow(
                    kind: .fiveHour,
                    remaining: 20,
                    limit: 100,
                    resetAt: now.addingTimeInterval(24 * 3600),
                    cycle: 5 * 3600
                )
            ],
            fetchedAt: now
        )
        let codex = QuotaPool(
            provider: .codex,
            windows: [
                QuotaWindow(
                    kind: .weekly,
                    remaining: 80,
                    limit: 100,
                    resetAt: now.addingTimeInterval(72 * 3600),
                    cycle: 7 * 86400
                )
            ],
            fetchedAt: now
        )
        let grokWeeklyLeftover = QuotaWindow(
            kind: .weekly,
            remaining: 92,
            limit: 100,
            resetAt: now.addingTimeInterval(53 * 3600),
            cycle: 7 * 86400
        )
        let codexOnPaceSession = QuotaWindow(
            kind: .fiveHour,
            remaining: 91,
            limit: 100,
            resetAt: now.addingTimeInterval(2.8 * 3600),
            cycle: 5 * 3600
        )
        expect(
            QuotaRecommendationEngine.pressure(
                window: grokWeeklyLeftover,
                now: now
            ) > QuotaRecommendationEngine.pressure(
                window: codexOnPaceSession,
                now: now
            ),
            "weekly leftover vs remaining cycle must outrank an on-pace session window",
            failures: &failures
        )
        let grokOverSession = QuotaRecommendationEngine.recommend(
            pools: [
                QuotaPool(
                    provider: .codex,
                    windows: [codexOnPaceSession],
                    fetchedAt: now
                ),
                QuotaPool(
                    provider: .grokBuild,
                    windows: [grokWeeklyLeftover],
                    fetchedAt: now
                ),
            ],
            now: now
        )
        expect(
            grokOverSession?.provider == .grokBuild
                && grokOverSession?.highlightedKind == .weekly,
            "pressure ranking must prefer leftover weekly quota over a soon-reset session that is still on pace",
            failures: &failures
        )
        let decision = QuotaRecommendationEngine.recommend(
            pools: [codex, grokBuild, grokBots],
            now: now
        )
        expect(
            decision?.provider == .codex
                && decision?.highlightedKind == .weekly,
            "fuller weekly leftover relative to cycle remaining must outrank a behind-pace 5h window",
            failures: &failures
        )
        let botsPressure = QuotaRecommendationEngine.pressure(
            window: grokBots.windows[0],
            now: now
        )
        let codexPressure = QuotaRecommendationEngine.pressure(
            window: codex.windows[0],
            now: now
        )
        expect(
            codexPressure > botsPressure,
            "leftover relative to cycle remaining must outrank a nearer empty-ish window",
            failures: &failures
        )
        let emptyDecision = QuotaRecommendationEngine.recommend(
            pools: [
                QuotaPool(
                    provider: .codex,
                    windows: [
                        QuotaWindow(
                            kind: .weekly,
                            remaining: 0,
                            limit: 100,
                            resetAt: now.addingTimeInterval(3600),
                            cycle: 7 * 86400
                        )
                    ],
                    fetchedAt: now
                )
            ],
            now: now
        )
        expect(
            emptyDecision == nil,
            "exhausted pools must not be recommended",
            failures: &failures
        )
        let boardState = QuotaBoardState.from(
            pools: [grokBuild, grokBots, codex],
            now: now,
            hiddenProviderIDs: []
        )
        expect(
            boardState.groups.map(\.provider) == [.codex, .grokBuild, .grokBots]
                && boardState.recommendedProvider == .codex
                && boardState.groups.contains(where: {
                    $0.provider == .codex
                        && $0.isRecommended
                        && $0.weekly.isHighlighted
                        && $0.weekly.valueText == "80%"
                        && $0.reset.valueText == "3d0h"
                })
                && boardState.groups.contains(where: {
                    $0.provider == .grokBuild
                        && !$0.isRecommended
                        && !$0.fiveHour.isHighlighted
                        && $0.fiveHour.valueText == "41%"
                        && $0.reset.valueText == "4d0h"
                })
                && boardState.groups.contains(where: {
                    $0.provider == .grokBots
                        && $0.reset.ratio == nil
                        && $0.reset.valueText == "—"
                }),
            "quota board must promote the recommended pool to the front, show every pool as three bars, and time reset from the weekly window",
            failures: &failures
        )
        let hiddenCodex = QuotaBoardState.from(
            pools: [codex, grokBuild, grokBots],
            now: now,
            hiddenProviderIDs: [QuotaProviderID.codex.rawValue]
        )
        expect(
            hiddenCodex.groups.map(\.provider) == [.grokBuild, .grokBots]
                && hiddenCodex.recommendedProvider == .grokBuild
                && hiddenCodex.groups.contains(where: {
                    $0.provider == .grokBuild
                        && $0.isRecommended
                        && $0.weekly.isHighlighted
                })
                && !hiddenCodex.groups.contains(where: {
                    $0.provider == .codex
                }),
            "hidden quota providers must not appear on the board or win the recommendation",
            failures: &failures
        )
        let weeklyOnlyBoard = QuotaBoardState.from(
            pools: [
                QuotaPool(
                    provider: .codex,
                    windows: [
                        QuotaWindow(
                            kind: .weekly,
                            remaining: 80,
                            limit: 100,
                            resetAt: now.addingTimeInterval(3 * 86400),
                            cycle: 7 * 86400
                        )
                    ],
                    fetchedAt: now
                )
            ],
            now: now
        )
        expect(
            weeklyOnlyBoard.groups.count == 1
                && weeklyOnlyBoard.groups[0].fiveHour.isAvailable == false
                && weeklyOnlyBoard.groups[0].weekly.valueText == "80%"
                && !weeklyOnlyBoard.groups[0].tooltip.contains("5h"),
            "pools without a 5h window must not expose a 5h quota metric",
            failures: &failures
        )
        let weeklyOnlyPlate = QuotaPlateView(
            frame: NSRect(x: 0, y: 0, width: 360, height: 30)
        )
        weeklyOnlyPlate.display(weeklyOnlyBoard)
        weeklyOnlyPlate.layoutSubtreeIfNeeded()
        expect(
            weeklyOnlyPlate.groupViews.count == 1
                && abs(
                    weeklyOnlyPlate.groupViews[0].frame.width
                        - WorkspaceTouchBarLayout.quotaGroupTwoBarMinimumWidth
                ) < 1
                && weeklyOnlyPlate.groupViews[0].frame.width
                    < WorkspaceTouchBarLayout.quotaGroupMinimumWidth,
            "a lone two-bar group must use the narrower card width",
            failures: &failures
        )
        expect(
            QuotaMetricDisplayStyle.allCases.map(\.rawValue)
                == ["bars", "percent"],
            "quota metric display styles include bars and percent",
            failures: &failures
        )
        let previousStyle = WorkspacePreferences.quotaMetricDisplayStyle
        WorkspacePreferences.quotaMetricDisplayStyle = .percent
        expect(
            WorkspacePreferences.quotaMetricDisplayStyle == .percent,
            "quota metric display style must persist percent mode",
            failures: &failures
        )
        WorkspacePreferences.quotaMetricDisplayStyle = previousStyle
        let twoGroupFit = WorkspaceTouchBarLayout.quotaScrollArrangement(
            plateWidth: 360,
            groupCount: 2
        )
        expect(
            twoGroupFit.needsScroll == false
                && abs(twoGroupFit.contentWidth - 360) < 0.5
                && twoGroupFit.groupWidths.count == 2
                && twoGroupFit.groupWidths.allSatisfy {
                    $0 >= WorkspaceTouchBarLayout.quotaGroupMinimumWidth
                },
            "two three-bar groups that fit must fill the plate without scrolling",
            failures: &failures
        )
        let threeGroupScroll = WorkspaceTouchBarLayout.quotaScrollArrangement(
            plateWidth: 360,
            groupCount: 3
        )
        expect(
            threeGroupScroll.needsScroll
                && threeGroupScroll.contentWidth > 360
                && threeGroupScroll.groupWidths.allSatisfy {
                    abs(
                        $0 - WorkspaceTouchBarLayout.quotaGroupMinimumWidth
                    ) < 0.5
                },
            "three three-bar groups must keep a readable width and scroll in the 4/10 plate",
            failures: &failures
        )
        let mixedWidths = WorkspaceTouchBarLayout.quotaScrollArrangement(
            plateWidth: 360,
            showsFiveHourPerGroup: [true, false]
        )
        expect(
            mixedWidths.needsScroll == false
                && mixedWidths.groupWidths.count == 2
                && abs(
                    mixedWidths.groupWidths[1]
                        - WorkspaceTouchBarLayout.quotaGroupTwoBarMinimumWidth
                ) < 0.5
                && mixedWidths.groupWidths[0]
                    > mixedWidths.groupWidths[1] + 0.5,
            "two-bar groups must stay narrower than three-bar groups on the plate",
            failures: &failures
        )
        quotaPlate.display(boardState)
        quotaPlate.layoutSubtreeIfNeeded()
        expect(
            quotaPlate.groupViews.count == 3
                && quotaPlate.groupViews.first?.state?.provider == .codex
                && quotaPlate.needsHorizontalScroll
                && quotaPlate.contentWidth > quotaPlate.bounds.width
                && quotaPlate.groupViews.allSatisfy { view in
                    let expected = WorkspaceTouchBarLayout.quotaGroupMinimumWidth(
                        showsFiveHour: view.state?.fiveHour.isAvailable == true
                    )
                    return abs(view.frame.width - expected) < 1
                        && view.frame.maxX <= quotaPlate.contentWidth + 0.5
                }
                && (quotaPlate.groupViews.last?.frame.maxX ?? 0)
                    > quotaPlate.bounds.width
                && (
                    quotaPlate.groupViews.first {
                        $0.state?.provider == .codex
                    }?.frame.width
                        ?? 0
                )
                    < WorkspaceTouchBarLayout.quotaGroupMinimumWidth,
            "quota plate must size two-bar cards narrower and scroll overflow",
            failures: &failures
        )
        let appsZone = WorkspaceTouchBarLayout.zoneContentRect(
            WorkspaceTouchBarLayout.stripFrames(
                in: NSRect(
                    x: 0,
                    y: 0,
                    width: WorkspaceTouchBarLayout.designReferenceBarWidth,
                    height: 30
                )
            ).apps
        )
        let appsView = WorkspaceCustomAppsView(
            frame: NSRect(
                x: 0,
                y: 0,
                width: appsZone.width,
                height: 30
            )
        )
        let fixtureApps = [
            CustomWorkspaceApp(
                bundleIdentifier: "com.apple.finder",
                applicationPath: "/System/Library/CoreServices/Finder.app",
                displayName: "Finder"
            ),
            CustomWorkspaceApp(
                bundleIdentifier: "com.apple.Safari",
                applicationPath: "/Applications/Safari.app",
                displayName: "Safari"
            ),
            CustomWorkspaceApp(
                bundleIdentifier: "com.apple.TextEdit",
                applicationPath: "/System/Applications/TextEdit.app",
                displayName: "TextEdit"
            ),
        ]
        appsView.display(apps: fixtureApps)
        let launchers = appsView.subviews.compactMap { $0 as? WorkspaceChromeButton }.filter { !$0.isHidden }
        expect(launchers.count == 4 && launchers.allSatisfy { $0.layer?.backgroundColor?.alpha == 0 }
            && launchers.filter { $0.role == .application }.count == 3
            && launchers.first { $0.role == .settings }?.contentTintColor?.alphaComponent == 0.65
            && WorkspaceTouchBarStyle.appIconSize == 26,
            "应用图标默认透明，设置齿轮使用次级颜色", failures: &failures)
        if let key = launchers.first(where: { $0.role == .application }) {
            key.highlight(true)
            expect((key.layer?.backgroundColor?.alpha ?? 0) > 0, "按下应用按钮应高亮", failures: &failures)
            key.highlight(false)
            expect(key.layer?.backgroundColor?.alpha == 0, "松开应用按钮应恢复透明", failures: &failures)
        }
        let previousButtons = appsView.subviews
        appsView.display(apps: fixtureApps)
        expect(previousButtons.elementsEqual(appsView.subviews, by: { $0 === $1 }),
               "reapplying an unchanged app list must preserve its buttons", failures: &failures)
        appsView.layoutSubtreeIfNeeded()
        for width: CGFloat in [180, 300, 600] {
            appsView.frame.size.width = width
            appsView.needsLayout = true
            appsView.layoutSubtreeIfNeeded()
            let slots = appsView.slotFramesForValidation
            expect(slots.count == 4 && slots.first?.minX == 0 && slots.first?.height == 28
                    && abs((slots.last?.maxX ?? 0) - width) < 4
                    && slots.allSatisfy { abs($0.width - slots[0].width) < 0.5 },
                   "app buttons must evenly fill the region as its width changes", failures: &failures)
        }
        let settingsFrame = appsView.settingsButtonFrame
        expect(
            settingsFrame.width > 20
                && settingsFrame.maxX <= appsView.bounds.maxX + 0.5
                && settingsFrame.minX >= appsView.bounds.minX - 0.5,
            "settings gear must sit fully inside the apps zone",
            failures: &failures
        )
        expect(
            QuotaDisplayFormatting.percent(0.41) == "41%"
                && QuotaDisplayFormatting.countdown(3 * 3600 + 21 * 60) == "3h21m"
                && QuotaDisplayFormatting.countdown(72 * 3600) == "3d0h",
            "quota display formatting must keep compact countdown text",
            failures: &failures
        )
        expect(
            QuotaProviderID.preferredDisplayOrder.allSatisfy { provider in
                guard let name = provider.iconResourceName,
                      let icon = WorkspaceTouchBarStyle.bundledIcon(named: name)
                else { return false }
                return WorkspaceTouchBarStyle.providerIcon(for: provider) === icon
            },
            "quota providers must ship matching brand icons",
            failures: &failures
        )
        expect(
            QuotaProviderLaunch.matchingCustomApp(
                provider: .codex,
                apps: [
                    CustomWorkspaceApp(
                        bundleIdentifier: "com.openai.codex",
                        applicationPath: "/Applications/Codex.app",
                        displayName: "Codex"
                    )
                ]
            )?.displayName == "Codex",
            "recommended tap must resolve a matching pinned app",
            failures: &failures
        )
        let openUsageFixture = """
        {
          "schema": "openusage.limits.v1",
          "providers": {
            "codex": {
              "fetchedAt": "2026-09-08T13:42:50.000Z",
              "resources": {
                "session": {
                  "kind": "consumption",
                  "limit": 100,
                  "remaining": 100,
                  "resetsAt": "2026-09-08T18:42:48.000Z",
                  "windowSeconds": 18000
                },
                "weekly": {
                  "kind": "consumption",
                  "limit": 100,
                  "remaining": 95,
                  "resetsAt": "2026-09-15T05:15:54.000Z",
                  "windowSeconds": 604800
                },
                "credits": {
                  "kind": "balance",
                  "available": 999
                }
              }
            },
            "grok": {
              "fetchedAt": "2026-09-08T13:44:43.559Z",
              "resources": {
                "weekly": {
                  "kind": "consumption",
                  "limit": 100,
                  "remaining": 63,
                  "resetsAt": "2026-09-09T14:01:32.864Z",
                  "windowSeconds": 604800
                }
              }
            },
            "cursor": {
              "fetchedAt": "2026-09-08T13:42:51.000Z",
              "resources": {
                "grokBot": {
                  "kind": "consumption",
                  "limit": 100,
                  "remaining": 100,
                  "windowSeconds": 604800
                },
                "totalUsage": {
                  "kind": "consumption",
                  "limit": 20,
                  "remaining": 0
                },
                "autoUsage": {
                  "kind": "consumption",
                  "unit": "percent",
                  "limit": 100,
                  "remaining": 75,
                  "windowSeconds": 2678400
                }
              }
            },
            "antigravity": {
              "displayName": "Antigravity",
              "fetchedAt": "2026-09-08T13:42:50.000Z",
              "resources": {
                "geminiSession": {
                  "kind": "consumption",
                  "unit": "percent",
                  "limit": 100,
                  "remaining": 80,
                  "windowSeconds": 18000
                },
                "geminiWeekly": {
                  "kind": "consumption",
                  "unit": "percent",
                  "limit": 100,
                  "remaining": 90,
                  "windowSeconds": 604800
                }
              }
            },
            "openrouter": {
              "displayName": "OpenRouter",
              "fetchedAt": "2026-09-08T13:42:50.000Z",
              "resources": {
                "credits": {
                  "kind": "consumption",
                  "unit": "usd",
                  "limit": 35,
                  "remaining": 4
                },
                "keyLimit": {
                  "kind": "consumption",
                  "unit": "usd",
                  "limit": 0.01,
                  "remaining": 0.01
                },
                "balance": {
                  "kind": "balance",
                  "unit": "usd",
                  "available": 12
                }
              }
            }
          }
        }
        """.data(using: .utf8)!
        do {
            let envelope = try OpenUsageLimitsMapper.decodeEnvelope(
                from: openUsageFixture
            )
            let mapped = OpenUsageLimitsMapper.pools(
                from: envelope,
                now: OpenUsageDateParser.date(
                    from: "2026-09-08T13:44:43.000Z"
                ) ?? Date()
            )
            let mappedIDs = mapped.map(\.provider)
            expect(
                mappedIDs == [
                    .grokBuild, .grokBots, .codex, .cursor, .antigravity,
                    .openrouter,
                ],
                "OpenUsage mapper must emit every consumption provider, not only the first three",
                failures: &failures
            )
            let mappedCodex = mapped.first { $0.provider == .codex }
            let mappedGrok = mapped.first { $0.provider == .grokBuild }
            let mappedBots = mapped.first { $0.provider == .grokBots }
            expect(
                mappedCodex?.windows.contains(where: {
                    $0.kind == .fiveHour && abs($0.remainingRatio - 1) < 0.001
                }) == true
                    && mappedCodex?.windows.contains(where: {
                        $0.kind == .weekly && abs($0.remainingRatio - 0.95) < 0.001
                    }) == true,
                "OpenUsage Codex session maps to 5h and weekly remaining",
                failures: &failures
            )
            expect(
                mappedGrok?.windows.contains(where: {
                    $0.kind == .weekly && abs($0.remainingRatio - 0.63) < 0.001
                }) == true
                    && mappedGrok?.windows.contains(where: {
                        $0.kind == .fiveHour
                    }) != true,
                "OpenUsage Grok SuperGrok maps to Grok Build weekly only",
                failures: &failures
            )
            expect(
                mappedBots?.windows.contains(where: {
                    $0.kind == .weekly && abs($0.remainingRatio - 1) < 0.001
                }) == true,
                "OpenUsage Cursor grokBot maps to Grok Bots weekly",
                failures: &failures
            )
            let mappedCursor = mapped.first { $0.provider == .cursor }
            let mappedAntigravity = mapped.first { $0.provider == .antigravity }
            let mappedOpenRouter = mapped.first { $0.provider == .openrouter }
            expect(
                mappedCursor?.title == "Cursor"
                    && mappedCursor?.windows.contains(where: {
                        $0.kind == .weekly && abs($0.remainingRatio - 0.75) < 0.001
                    }) == true,
                "Cursor keeps its own usage pool besides Grok Bots",
                failures: &failures
            )
            expect(
                mappedAntigravity?.title == "Antigravity"
                    && mappedAntigravity?.windows.contains(where: {
                        $0.kind == .fiveHour && abs($0.remainingRatio - 0.8) < 0.001
                    }) == true
                    && mappedAntigravity?.windows.contains(where: {
                        $0.kind == .weekly && abs($0.remainingRatio - 0.9) < 0.001
                    }) == true,
                "Antigravity session and weekly must both appear",
                failures: &failures
            )
            expect(
                mappedOpenRouter?.title == "OpenRouter"
                    && mappedOpenRouter?.windows.isEmpty == true
                    && mappedOpenRouter?.balance?.valueText == "$12.00",
                "OpenRouter must prefer account balance and omit time windows and keyLimit",
                failures: &failures
            )
        } catch {
            failures.append(
                "OpenUsage fixture JSON failed to decode: \(error)"
            )
        }
        let accountFixture = """
        {
          "schema": "openusage.limits.v2",
          "providers": {
            "codex@a1": {
              "displayName": "ChatGPT · Personal",
              "resources": {"weekly": {"kind": "consumption", "limit": 100, "remaining": 70}}
            },
            "codex@b2": {
              "displayName": "ChatGPT · Work",
              "resources": {"weekly": {"kind": "consumption", "limit": 100, "remaining": 90}}
            },
            "cursor@c3": {
              "displayName": "Cursor · Work",
              "resources": {
                "autoUsage": {"kind": "consumption", "limit": 100, "remaining": 60},
                "grokBot": {"kind": "consumption", "limit": 100, "remaining": 80}
              }
            },
            "grok@d4": {
              "displayName": "Grok · Personal",
              "resources": {"weekly": {"kind": "consumption", "limit": 100, "remaining": 50}}
            },
            "antigravity@e5": {
              "resources": {"geminiSession": {"kind": "consumption", "limit": 100, "remaining": 40, "windowSeconds": 18000}}
            },
            "openrouter@f6": {
              "resources": {
                "balance": {"kind": "balance", "unit": "usd", "available": 12},
                "keyLimit": {"kind": "consumption", "limit": 100, "remaining": 70}
              }
            }
          }
        }
        """
        do {
            let envelope = try OpenUsageLimitsMapper.decodeEnvelope(from: Data(accountFixture.utf8))
            let now = Date()
            let pools = OpenUsageLimitsMapper.pools(from: envelope, now: now)
            let expectedIcons = [
                ("grok@d4", "grokBuild"), ("grokBots@c3", "grokBots"),
                ("codex@a1", "codex"), ("codex@b2", "codex"), ("cursor@c3", "cursor"),
                ("antigravity@e5", "antigravity"), ("openrouter@f6", "openrouter"),
            ]
            expect(
                pools.map(\.provider.rawValue) == expectedIcons.map { $0.0 }
                    && zip(pools, expectedIcons).allSatisfy { pool, expected in
                        guard let icon = WorkspaceTouchBarStyle.bundledIcon(named: expected.1)
                        else { return false }
                        return WorkspaceTouchBarStyle.providerIcon(for: pool.provider) === icon
                    },
                "account-scoped providers must retain distinct IDs and resolve bundled brand icons",
                failures: &failures
            )
            let openRouter = pools.last
            expect(
                openRouter?.windows.isEmpty == true
                    && openRouter?.balance?.valueText == "$12.00"
                    && pools.first { $0.provider.rawValue == "cursor@c3" }?.windows.first?.remaining == 60
                    && pools.first { $0.provider.rawValue == "grokBots@c3" }?.windows.first?.remaining == 80,
                "account-scoped OpenRouter and Cursor must retain their provider-specific quota rules",
                failures: &failures
            )
            let providers = pools.map(\.provider)
            let hidden = WorkspacePreferences.migratedHiddenQuotaProviderIDs(
                ["codex", "grokBots", "claude", "grok@d4"], providers: providers
            )
            expect(
                hidden == ["codex@a1", "codex@b2", "grokBots@c3", "claude", "grok@d4"]
                    && WorkspacePreferences.migratedHiddenQuotaProviderIDs(
                        hidden.subtracting(["codex@a1"]), providers: providers
                    ) == hidden.subtracting(["codex@a1"])
                    && QuotaBoardState.from(
                        pools: pools, now: now, hiddenProviderIDs: ["codex@a1"]
                    ).groups.filter { $0.provider.family == .codex }.map(\.title) == ["ChatGPT · Work"],
                "legacy hidden providers must migrate to account IDs and allow independent visibility",
                failures: &failures
            )
        } catch {
            failures.append("OpenUsage account fixture failed to decode: \(error)")
        }
        for (resources, expected) in [
            (#"{"balance":{"kind":"balance","unit":"usd","available":0}}"#, "$0.00"),
            (#"{"credits":{"kind":"consumption","unit":"usd","limit":35,"used":30.63}}"#, "$4.37"),
            (#"{"balance":{"kind":"balance","unit":"usd","available":-1.25}}"#, "$-1.25"),
        ] {
            do {
                let json = "{\"providers\":{\"openrouter\":{\"resources\":" + resources + "}}}"
                let envelope = try OpenUsageLimitsMapper.decodeEnvelope(from: Data(json.utf8))
                let pools = OpenUsageLimitsMapper.pools(from: envelope)
                let board = QuotaBoardState.from(pools: pools, now: Date())
                expect(pools.count == 1 && pools[0].windows.isEmpty
                        && board.groups.first?.balance?.valueText == expected
                        && board.recommendedProvider == nil
                        && board.groups.first?.reset.isAvailable == false,
                       "pay-as-you-go balances must preserve zero, fallback and debt without resets or recommendations",
                       failures: &failures)
            } catch { failures.append("balance fixture failed: \(error)") }
        }
        expect(
            Array(QuotaProviderID.preferredDisplayOrder.prefix(3))
                == [.grokBuild, .grokBots, .codex],
            "known quota providers must keep their fallback display order",
            failures: &failures
        )
        expect(
            QuotaRefreshSchedule.interval == 5 * 60,
            "quota fetch and reorder must run about every 5 minutes",
            failures: &failures
        )
        expect(
            TouchBarPreferences.settingsWindowAutosaveName
                == "ToubarReplaceSettingsWindow",
            "settings window resize persistence name changed unexpectedly",
            failures: &failures
        )
        if let firstImage = makeTestImage(width: 1),
            let secondImage = makeTestImage(width: 2),
            let latestImage = makeTestImage(width: 3)
        {
            let probe = SmokeFrameDeliveryProbe()
            let coalescer = TouchBarFrameDeliveryCoalescer { image in
                probe.deliveredWidths.append(image.width)
            }
            coalescer.submit(firstImage)
            coalescer.submit(secondImage)
            coalescer.submit(latestImage)
            await Task.yield()
            await Task.yield()
            expect(
                probe.deliveredWidths == [3],
                "main-actor frame delivery must coalesce queued frames to the latest",
                failures: &failures
            )
        } else {
            failures.append("could not create frame-coalescing smoke-test images")
        }
        expect(
            TouchBarSystemState.isControlStripExplicitlyEmpty(
                fullCustomized: [],
                miniCustomized: []
            ),
            "empty Control Strip must be detected",
            failures: &failures
        )
        expect(
            !TouchBarSystemState.isControlStripExplicitlyEmpty(
                fullCustomized: ["com.apple.system.volume"],
                miniCustomized: []
            ),
            "non-empty Control Strip must not be reported as empty",
            failures: &failures
        )
        expect(
            !TouchBarSystemState.isControlStripExplicitlyEmpty(
                fullCustomized: nil,
                miniCustomized: []
            ),
            "missing Control Strip settings must not be reported as empty",
            failures: &failures
        )

        for presentationMode in [
            "app",
            "appWithControlStrip",
            "quickActions",
            "quickActionsWithControlStrip",
            "workflows",
            "workflowsWithControlStrip",
        ] {
            expect(
                TouchBarSystemState.allowsEmptyContent(
                    presentationMode: presentationMode
                ),
                "\(presentationMode) must allow empty content",
                failures: &failures
            )
        }
        for presentationMode in [
            "fullControlStrip",
            "functionKeys",
            "spaces",
            "spacesWithControlStrip",
        ] {
            expect(
                !TouchBarSystemState.allowsEmptyContent(
                    presentationMode: presentationMode
                ),
                "\(presentationMode) must not allow empty content",
                failures: &failures
            )
        }
        expect(
            !TouchBarSystemState.allowsEmptyContent(presentationMode: nil),
            "missing presentation mode must not allow empty content",
            failures: &failures
        )


        expect(
            !TouchBarHardwareCapability.softwareWorkspaceMode(
                canPresentSystemModal: true,
                canCreateDisplayStream: true,
                canInstantiateDisplayStream: true
            ),
            "usable physical Touch Bar stack must not enter software Workspace mode",
            failures: &failures
        )
        expect(
            TouchBarHardwareCapability.softwareWorkspaceMode(
                canPresentSystemModal: false,
                canCreateDisplayStream: true,
                canInstantiateDisplayStream: true
            ),
            "missing system-modal present must enter software Workspace mode",
            failures: &failures
        )
        expect(
            TouchBarHardwareCapability.softwareWorkspaceMode(
                canPresentSystemModal: true,
                canCreateDisplayStream: false,
                canInstantiateDisplayStream: false
            ),
            "missing display-stream symbol must enter software Workspace mode",
            failures: &failures
        )
        expect(
            TouchBarHardwareCapability.softwareWorkspaceMode(
                canPresentSystemModal: true,
                canCreateDisplayStream: true,
                canInstantiateDisplayStream: false
            ),
            "stream symbol without instantiable stream must enter software Workspace mode",
            failures: &failures
        )
        expect(
            WorkspaceStartupScenePolicy.scene(storedRawValue: nil) == .workspace
                && WorkspaceStartupScenePolicy.scene(storedRawValue: "mirror")
                    == .mirror
                && WorkspaceStartupScenePolicy.scene(storedRawValue: "bogus")
                    == .workspace,
            "未配置或非法值时启动场景默认为 Workspace",
            failures: &failures
        )
        expect(
            SoftwareWorkspaceLaunchPolicy.shouldEnterWorkspaceAtLaunch(
                usesSoftwareWorkspace: true,
                preferredScene: .workspace
            )
                && SoftwareWorkspaceLaunchPolicy.shouldEnterWorkspaceAtLaunch(
                    usesSoftwareWorkspace: false,
                    preferredScene: .workspace
                )
                && !SoftwareWorkspaceLaunchPolicy.shouldEnterWorkspaceAtLaunch(
                    usesSoftwareWorkspace: false,
                    preferredScene: .mirror
                )
                && !SoftwareWorkspaceLaunchPolicy.shouldEnterWorkspaceAtLaunch(
                    usesSoftwareWorkspace: true,
                    preferredScene: .mirror
                ),
            "启动是否进入 Workspace 只看启动场景偏好，与有无物理栏无关",
            failures: &failures
        )
        expect(
            SoftwareWorkspaceLaunchPolicy.shouldStartHardwareCapture(
                usesSoftwareWorkspace: false
            )
                && !SoftwareWorkspaceLaunchPolicy.shouldStartHardwareCapture(
                    usesSoftwareWorkspace: true
                ),
            "硬件模式启动 Workspace 仍要开显示流；软件模式不能开",
            failures: &failures
        )
        expect(
            TouchBarResumePolicy.action(
                usesSoftwareWorkspace: true,
                restoreWorkspace: false
            ) == .restoreSoftwareWorkspace,
            "软件 Workspace 唤醒后不能重启捕获流",
            failures: &failures
        )
        expect(
            TouchBarResumePolicy.action(
                usesSoftwareWorkspace: false,
                restoreWorkspace: false
            ) == .restartHardwareCapture,
            "物理栏从镜像睡眠后只恢复捕获流",
            failures: &failures
        )
        expect(
            TouchBarResumePolicy.action(
                usesSoftwareWorkspace: false,
                restoreWorkspace: true
            ) == .restoreHardwareWorkspace,
            "物理栏从 Workspace 睡眠后要重新 present Workspace",
            failures: &failures
        )
        expect(
            WorkspaceSleepPausePolicy.latchedResumeToWorkspace(
                alreadyPaused: false,
                latchedResume: false,
                sceneIsWorkspace: true
            )
                && WorkspaceSleepPausePolicy.latchedResumeToWorkspace(
                    alreadyPaused: true,
                    latchedResume: true,
                    sceneIsWorkspace: false
                )
                && !WorkspaceSleepPausePolicy.latchedResumeToWorkspace(
                    alreadyPaused: false,
                    latchedResume: false,
                    sceneIsWorkspace: false
                ),
            "睡眠多次通知不能把 Workspace 唤醒闩锁冲成镜像",
            failures: &failures
        )
        expect(
            WorkspaceAsyncSessionPolicy.canUpdate(
                capturedGeneration: 4,
                currentGeneration: 4,
                scene: .workspace
            ),
            "当前 Workspace generation 应允许异步回写",
            failures: &failures
        )
        expect(
            !WorkspaceAsyncSessionPolicy.canUpdate(
                capturedGeneration: 3,
                currentGeneration: 4,
                scene: .workspace
            ) && !WorkspaceAsyncSessionPolicy.canUpdate(
                capturedGeneration: 4,
                currentGeneration: 4,
                scene: .mirror
            ),
            "旧 generation 或已关闭 Workspace 不得异步回写",
            failures: &failures
        )
        let switcher = SwitcherTouchBarHostView()
        let keys = switcher.subviews.compactMap { $0 as? NSButton }
        var actions: [String] = []
        switcher.onToggle = { actions.append("open") }
        switcher.onCollapse = { actions.append("hide") }
        keys.forEach { $0.performClick(nil) }
        expect(
            switcher.fittingSize == NSSize(width: 86, height: 30)
                && keys.map { $0.accessibilityIdentifier() } == [
                    "ToubarReplace.TouchBar.Switcher", "ToubarReplace.TouchBar.Collapse"
                ]
                && keys.allSatisfy { $0.image != nil }
                && actions == ["open", "hide"],
            "切换键与隐藏键应保持原尺寸、独立图标和操作",
            failures: &failures
        )
        expect(
            MirrorClickThroughPolicy.ignoresMouseEvents(
                usesSoftwareWorkspace: false,
                scene: .mirror,
                showsWorkspaceFallback: false
            )
                && MirrorClickThroughPolicy.ignoresMouseEvents(
                    usesSoftwareWorkspace: false,
                    scene: .workspace,
                    showsWorkspaceFallback: false
                ),
            "hardware mirror and physical Workspace must stay click-through",
            failures: &failures
        )
        expect(
            !MirrorClickThroughPolicy.ignoresMouseEvents(
                usesSoftwareWorkspace: true,
                scene: .workspace,
                showsWorkspaceFallback: true
            )
                && !MirrorClickThroughPolicy.ignoresMouseEvents(
                    usesSoftwareWorkspace: false,
                    scene: .workspace,
                    showsWorkspaceFallback: true
                ),
            "desktop Workspace fallback must accept mouse events",
            failures: &failures
        )
        expect(
            MirrorClickThroughPolicy.ignoresMouseEvents(
                usesSoftwareWorkspace: true,
                scene: .mirror,
                showsWorkspaceFallback: false
            ),
            "software idle/mirror surface must stay click-through",
            failures: &failures
        )


        if TouchBarHardwareCapability.canPresentSystemModal
            && TouchBarHardwareCapability.canInstantiateDisplayStream
        {
            expect(
                !TouchBarHardwareCapability.usesSoftwareWorkspace,
                "live hardware probe must keep software Workspace mode off",
                failures: &failures
            )
        }

        return failures
    }

    private static func expect(
        _ condition: @autoclosure () -> Bool,
        _ message: String,
        failures: inout [String]
    ) {
        if !condition() {
            failures.append(message)
        }
    }

    private static func makeTestImage(width: Int) -> CGImage? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        return CGContext(
            data: nil,
            width: width,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )?.makeImage()
    }
}
