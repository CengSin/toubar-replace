# ToubarReplace 核心需求

## 桌面镜像与唤醒
- 用户称呼：桌面 Touch Bar、镜像浮窗
- 入口：启动应用或从状态栏菜单显示浮窗。通过「设置」选择启动场景和尺寸。
- 关键选择器：`DesktopCapsuleView`、`ToubarReplace.DesktopCapsule`、`SwitcherTouchBarController`、`DesktopWakeTouchBarController`
- 子功能：曜石黑浮窗采用连续圆角，固定在屏幕底部居中。默认按捕获帧与屏幕缩放自动匹配尺寸，支持手动像素尺寸。镜像允许鼠标穿透。进入全屏时隐藏，返回普通桌面时恢复；同一空间保留手动显隐状态。手动隐藏后可轻触物理栏唤醒。镜像模式下，若左侧按键正常而右侧 Control Strip 持续空白，应用会按系统设置尝试刷新模式和重新挂载切换键，最多两次。
- 前置条件：物理镜像和触摸唤醒需要内置 Touch Bar。
- 常见故障现象：浮窗消失时先检查全屏状态，再从状态栏菜单恢复显示。

## 工作台与应用启动
- 用户称呼：Workspace、应用启动台
- 入口：轻触镜像模式的分栏键，或从状态栏菜单切换。通过齿轮配置应用。
- 关键选择器：`WorkspaceTouchBarController`、`WorkspaceReturnItemView`、`WorkspaceBarView`、`WorkspaceCustomAppsView`
- 子功能：镜像切换键使用 Placement 0 并保留 Control Strip。工作台独立使用 Placement 1 和 app 模式，默认项仅含托盘，Escape 槽负责返回并恢复原模式。物理栏宽度上限 1010 pt，托盘右侧预留 12 pt。额度与应用按 60% 和 40% 分区。应用区等分排列最多五个应用及设置键，满员时提示，启动失败时报告错误。
- 前置条件：物理栏可用时支持触摸操作，桌面软件工作台支持鼠标点击和左侧返回。
- 常见故障现象：应用启动失败时在设置中重新选择应用。切换键缺失时通过状态栏帮助检查 Control Strip。

## 额度与推荐
- 用户称呼：额度看板
- 入口：工作台左侧，在设置中选择订阅。
- 关键选择器：`QuotaPlateView`、`QuotaProviderGroupView`、`QuotaMetricView`
- 子功能：显示短周期和长周期剩余百分比及重置倒计时，按量计费项显示图标、金额和余额标签。周期订阅按各窗口中最大的「剩余额度比例 ÷ 剩余时间比例」参与推荐，时间比例下限为 1%。最高者置首并用琥珀色描边，其余保持原顺序。内容超宽时可横滑。工作台可见时每五分钟刷新，隐藏或休眠时暂停。
- 前置条件：优先读取 OpenUsage 的 `http://127.0.0.1:6736/v1/limits`，失败时调用应用内的 `openusage` 助手。
- 常见故障现象：显示「暂无用量数据」时检查订阅选择与 OpenUsage 数据。
