# 自定义应用启动区 (Workspace Custom Apps Zone)

## 常用应用触控启动栏
- 用户称呼：常用应用区、自定义 App、App 槽位、快捷启动区、桌面 App 快捷栏
- 入口：位于 Workspace 触控托盘右侧（宽度由设置「区域比例」决定，默认占据托盘 30% 宽度）
- 关键选择器：
  - 应用区容器：`WorkspaceCustomAppsView`
  - 启动与完成控制：`CustomWorkspaceAppLauncher`、`CustomWorkspaceAppLaunchCompletion`、`TouchBarWindowController.openCustomWorkspaceApp(_:)`
  - 空态添加按钮：`WorkspaceChromeButton`
    - 标题：`"管理应用"`
    - Tooltip：`"打开设置，在「应用」页管理固定应用"`
    - 无障碍标签：`accessibilityLabel: "管理应用"`
  - 已固定应用按钮：`WorkspaceChromeButton`
    - 图标：应用原生高清图标（如 `Xcode`、`VSCode`、`Cursor` 等，回退到 `app.dashed`）
    - 无障碍标签：应用显示名称（如 `"Visual Studio Code"`）
    - Tooltip：`"打开 \(app.displayName)"`
  - 管理设置齿轮按钮：`WorkspaceChromeButton`
    - 图标：`gearshape`（系统 SF Symbol）
    - 无障碍标签：`accessibilityLabel: "打开设置"`
    - Tooltip：`"打开设置，在「应用」页管理固定应用"`
- 子功能：
  - 启动应用：轻触应用图标，通过 `NSWorkspace.shared.openApplication(at:configuration:completionHandler:)` 启动或聚焦对应应用程序
  - 首次添加：点击「管理应用」打开设置，进入「应用」页后点击「添加应用…」
  - 已固定应用时，点击右侧齿轮打开设置。
  - 等分自适应网格排布：槽位宽度根据当前已固定应用数量自适应均分铺满，原生图标按 26pt 居中显示，空间不足时等比缩小。应用和齿轮按钮默认背景透明，按下时显示圆角高亮，齿轮默认使用 65% 不透明度
  - 启动失败错误反馈：当被选应用移动、丢失或无执行权限时，弹窗提示明确错误原因；系统超过 15 秒未完成时提示超时并允许重试，同一应用启动期间合并连续点击，迟到回调仅完成一次
- 前置条件：已进入 Workspace，最多可固定 5 个本机应用
- 常见故障现象：
  - 提示无法打开应用：若应用路径变化，在「设置 → 应用」点击「替换…」重新选择
