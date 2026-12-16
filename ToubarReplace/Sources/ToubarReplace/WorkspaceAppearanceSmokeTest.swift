import AppKit

@MainActor
enum WorkspaceAppearanceSmokeTest {
    static func failures() -> [String] {
        var failures: [String] = []
        func check(_ condition: Bool, _ message: String) {
            if !condition { failures.append(message) }
        }

        let root = TouchBarRootView(frame: NSRect(x: 0, y: 0, width: 500, height: 30))
        if let context = CGContext(data: nil, width: 500, height: 30, bitsPerComponent: 8,
                                   bytesPerRow: 2000, space: CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
           let image = context.makeImage() {
            var changes = 0
            root.onCaptureSizeChanged = { _ in changes += 1 }
            root.setScene(.workspace)
            root.displayCapture(image: image)
            root.displayCapture(image: image)
            check(changes == 1 && root.surfaceView.currentFrameContents === image && root.loadedWorkspaceView == nil,
                  "硬件工作台应直接显示原始帧，同一尺寸只通知一次")
            root.suppressesCapture = true
            root.displayCapture(image: context.makeImage()!)
            check(root.scene == .workspace && root.surfaceView.currentFrameContents === image,
                  "隐藏期间保留工作台画面")
            root.beginSceneTransitionCover()
            root.suppressesCapture = false
            root.displayCapture(image: context.makeImage()!)
            let cover = root.subviews.last as? TouchBarSurfaceView
            check(cover?.currentFrameContents === image && cover?.isHidden == false && cover?.alphaValue == 1,
                  "唤醒期间应使用上一帧工作台遮住过渡画面")
            root.scheduleSceneTransitionCoverFade()
            root.setWorkspaceFallbackVisible(true)
            check(root.surfaceView.isHidden && root.loadedWorkspaceView?.isHidden == false, "软件工作台应显示交互控件")
            root.setScene(.mirror)
            check(!root.surfaceView.isHidden && root.loadedWorkspaceView?.isHidden == true, "返回后应恢复镜像")
        } else {
            failures.append("无法创建镜像测试帧")
        }
        let plate = QuotaPlateView(frame: NSRect(x: 0, y: 0, width: 500, height: 30))
        let metric = QuotaMetric(caption: "周", value: "50%")
        let group = QuotaProviderGroupState(provider: .codex, title: "Codex", fiveHour: metric,
            weekly: metric, reset: QuotaMetric(caption: "重置", value: "4d0h"), tooltip: "fixture")
        let board = QuotaBoardState(groups: [group])
        plate.display(board)
        let retainedGroup = plate.groupViews.first
        check(retainedGroup?.layer?.backgroundColor?.alpha == 0 && retainedGroup?.layer?.borderWidth == 0,
              "曜石黑普通订阅应使用透明背景")
        let resetLabel = retainedGroup?.subviews.compactMap { $0 as? QuotaMetricView }.last
        let resetColor = resetLabel?.text.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        check(resetColor == WorkspaceTouchBarStyle.countdownColor, "曜石黑倒计时应使用冰蓝色")
        plate.display(board)
        var updatedGroup = group
        updatedGroup.weekly.value = "45%"
        plate.display(QuotaBoardState(groups: [updatedGroup]))
        check(plate.groupViews.first === retainedGroup && retainedGroup?.state == updatedGroup
              && retainedGroup?.layer?.cornerCurve == .continuous && retainedGroup?.layer?.borderWidth == 0,
              "in-place quota updates must refresh values")
        let values = retainedGroup?.subviews.compactMap { $0 as? QuotaMetricView }
            .map { $0.text.string } ?? []
        check(values.contains { $0.hasSuffix("45%") }, "更新后的剩余额度必须显示为百分比")
        updatedGroup.fiveHour = QuotaMetric(caption: "5h", value: "100%")
        updatedGroup.weekly.value = "100%"
        updatedGroup.reset.value = "23h59m"
        let card = QuotaProviderGroupView(frame: NSRect(x: 0, y: 0, width: 144, height: 26))
        for width: CGFloat in [144, 128] {
            if width == 128 { updatedGroup.fiveHour.value = nil }
            card.setFrameSize(NSSize(width: width, height: 26))
            card.display(updatedGroup)
            card.layoutSubtreeIfNeeded()
            let rows = card.subviews.compactMap { $0 as? QuotaMetricView }
            check(rows.count == 3 && rows[0].frame.maxX == rows[1].frame.maxX
                  && rows[1].frame.maxX < rows[2].frame.minX && !rows[2].isHidden
                  && rows[2].frame.maxX == width - 6
                  && rows.allSatisfy { $0.text.size().width <= $0.bounds.width && card.bounds.contains($0.frame) },
                  "额度列和重置时间应对齐并完整显示")
        }
        plate.display(.empty)
        check(plate.groupViews.isEmpty && retainedGroup?.superview == nil,
              "removed providers must release their retained quota views")

        var scrollGroups = [group, group, group]
        for (index, provider) in [QuotaProviderID.codex, .cursor, .claude].enumerated() {
            scrollGroups[index].provider = provider
        }
        let scrollBoard = QuotaBoardState(groups: scrollGroups)
        let scrollPlate = QuotaPlateView(frame: NSRect(x: 0, y: 0, width: 290, height: 26))
        scrollPlate.display(scrollBoard)
        scrollPlate.layoutSubtreeIfNeeded()
        let separatorCount = scrollPlate.groupViews.filter { group in
            group.layer?.sublayers?.contains {
                !$0.isHidden && $0.backgroundColor == WorkspaceTouchBarStyle.dividerColor.cgColor
            } == true
        }.count
        check(separatorCount == 2,
              "静态分隔线仅出现在曜石黑相邻普通订阅之间")
        check(scrollPlate.needsHorizontalScroll && scrollPlate.contentWidth > scrollPlate.bounds.width
              && scrollPlate.groupViews.allSatisfy {
                  abs($0.frame.width - WorkspaceTouchBarLayout.quotaGroupMinimumWidth) < 0.5
              }, "layout must preserve readable card widths and quota overflow")
        guard let scrollView = scrollPlate.subviews.compactMap({ $0 as? NSScrollView }).first else {
            return failures + ["quota plate must retain its native scroll view"]
        }
        scrollView.contentView.scroll(to: NSPoint(x: 40, y: 0))
        scrollView.reflectScrolledClipView(scrollView.contentView)
        let offset = scrollView.contentView.bounds.origin.x
        check(abs(offset - 40) < 0.5 && !scrollView.hasHorizontalScroller,
              "quota overflow must expose later cards without drawing scrollbars")
        scrollPlate.display(scrollBoard)
        scrollPlate.needsLayout = true
        scrollPlate.layoutSubtreeIfNeeded()
        check(abs(scrollView.contentView.bounds.origin.x - offset) < 0.5,
              "unchanged quota refresh and layout must preserve the scroll position")
        scrollPlate.setFrameSize(NSSize(width: 500, height: 30))
        scrollPlate.layoutSubtreeIfNeeded()
        check(!scrollPlate.needsHorizontalScroll && abs(scrollPlate.contentWidth - 476) < 0.5,
              "quota cards that fit must fit without overflow")
        return failures
    }
}
