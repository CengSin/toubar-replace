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
- 子功能：镜像切换键使用 Placement 0 并保留 Control Strip。工作台独立使用 Placement 1 和 app 模式，默认项仅含托盘，Escape 槽负责返回并恢复原模式。工作台左侧的灰色下箭头与黑色背景融为一体，轻触可隐藏浮窗。物理栏宽度上限 1010 pt，托盘右侧预留 12 pt。额度与应用按 60% 和 40% 分区。应用区用深灰圆角底色标示按键范围，等分排列最多五个应用及设置键，「设置 → 应用」标明最多 5 个，满员时用橙色提示，启动失败时报告错误。
- 前置条件：物理栏可用时支持触摸操作，桌面软件工作台支持鼠标点击和左侧返回。
- 常见故障现象：应用启动失败时在设置中重新选择应用。切换键缺失时通过状态栏帮助检查 Control Strip。

## 订阅额度
- 用户称呼：额度看板
- 入口：在「设置 → 用量 → 用量订阅」中选择订阅，工作台左侧同步显示所选额度。
- 关键选择器：`QuotaPlateView`、`QuotaProviderGroupView`、`QuotaMetricView`、`ToubarReplace.Settings.Quota`
- 子功能：每组左侧使用 OpenUsage 原版 SVG 图标，右侧依次显示 5h、周、重置三列。上排为标签，下排为剩余百分比和冰蓝色倒计时。双周期组最小宽度 144 pt，单周期组展示周和重置两列，最小宽度 104 pt。桌面工作台可悬停查看额度、倒计时和更新时间。按量计费项显示图标、金额和余额标签。订阅按读取顺序展示。内容超宽时可横滑。工作台可见时每五分钟刷新，隐藏或休眠时暂停。
- 前置条件：优先读取 OpenUsage 的 `http://127.0.0.1:6736/v1/limits`，失败时调用应用内的 `openusage` 助手。
- 常见故障现象：显示「暂无用量数据」时检查订阅选择与 OpenUsage 数据。

## WindowServer 负载浮窗
- 用户称呼：窗口服务器负载、WS CPU
- 入口：首次启动默认显示，在状态栏菜单勾选「WindowServer 负载浮窗」切换显隐，按住圆形浮窗拖动。
- 关键选择器：`WindowServerHUD`、`WindowServerDial`、`WindowServerLoad`、Autosave Name `ToubarReplace.WindowServerHUD`、辅助功能标签「WindowServer CPU 占用率」
- 子功能：直径 36 pt 的圆形浮窗独立于工作台，记住位置和显隐偏好。背景显示系统内存压力，绿色表示正常，黄色表示警告，红色表示危急，深灰色表示读数暂缺。中央以整数百分比显示 WindowServer 进程 CPU 占用率，100% 对应一个逻辑核心，达到一个核心时圆环变为橙色。可见时约每 2 秒刷新，复用进程号查询。隐藏、完全遮挡、休眠或切换到其他用户时暂停。
- 前置条件：应用可调用系统 `/bin/ps` 读取 WindowServer 进程信息。
- 常见故障现象：显示「—」时等待进程重新定位，连续失败时约每 15 秒重试。持续显示时用 `/bin/ps -A -o pid=,pcpu=,ucomm=` 检查 WindowServer 行。
