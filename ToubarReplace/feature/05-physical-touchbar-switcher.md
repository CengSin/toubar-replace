# 物理 Touch Bar 切换键 (Physical Switcher Item)

## 硬件触控栏网格切换按钮
- 用户称呼：物理栏切换键、Touch Bar 网格图标、栏上网格钮
- 入口：在配备物理 Touch Bar 的 Mac 上，桌面界面已显示且处于镜像场景
- 关键选择器：
  - Touch Bar Item Identifier：`NSTouchBarItem.Identifier("com.toubarreplace.switcher")`
  - Item Customization Label：`"Workspace"`
  - Placement：`0`（放置于左侧，保留系统右侧 Control Strip）
  - 宿主视图：`SwitcherTouchBarHostView`（网格键 `44 × 30` pt、隐藏键 `36 × 30` pt、间距 `6pt`）
  - 网格图标：`square.grid.2x2.fill`；桌面隐藏图标：`chevron.down`
  - 网格键 Accessibility Identifier：`ToubarReplace.TouchBar.Switcher`
  - 隐藏键 Accessibility Identifier：`ToubarReplace.TouchBar.Collapse`
  - 无障碍标签：`accessibilityLabel: "打开 Workspace"`
- 子功能：
  - 轻触实心四格键进入全宽 Workspace。两键使用圆角底色，四格键比隐藏键更亮，按下时底色提亮。
  - 轻触网格右侧的下箭头，整个桌面浮窗变为全透明，整条物理 Touch Bar 切换为唤醒入口。
  - 维持 Control Strip 协同：使用 Placement 0 策略，确保系统音量、亮度等 Control Strip 正常常驻
  - 系统关闭盒抑制：在设置窗口或其它应用激活时，异步抑制并隐藏系统插入的 "X" 关闭按钮（`suppressCloseBox` / `TBRHideSystemModalCloseButton`）
  - 异常脱离自愈恢复：`TouchBarPresentationRecovery` 在首次呈现、窗口挂载变化、应用激活和 Fn 松开后延迟 350ms 检查挂载。按住 Fn 时等待系统临时画面结束，松开后恢复切换钮；单轮恢复最多尝试 3 次，场景退出时取消旧任务
- 前置条件：配备 Touch Bar 的 Mac；私有 System Modal API 可用
- 常见故障现象：
  - 网格旁突然出现 "X" 关闭键：应用切换到前台或打开设置激活了系统模态关闭盒，ToubarReplace 会在激活后异步重新隐藏
  - 切换键消失：松开 Fn 后等待重新挂载，或从状态栏菜单隐藏后再显示
