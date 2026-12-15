import { ChartBar, Monitor, SquaresFour } from "@phosphor-icons/react/dist/ssr";

const SETTINGS = [
  {
    icon: Monitor,
    title: "显示",
    description: "选择外观和启动场景，调整浮窗的位置、尺寸或自定义坐标。",
  },
  {
    icon: ChartBar,
    title: "用量",
    description: "勾选要显示的订阅，选择柱状图或百分比，将额度区宽度设为 30% 至 75%。",
  },
  {
    icon: SquaresFour,
    title: "应用",
    description: "从本机选择常用 App 并管理固定槽位，操作后立即生效。",
  },
];

export function How() {
  return (
    <section id="setup" className="section setup">
      <div className="shell setup-layout">
        <div className="section-heading">
          <h2>按你的习惯布置</h2>
          <p>从菜单栏或工作区右侧的齿轮打开原生设置。</p>
        </div>
        <dl className="settings-list">
          {SETTINGS.map(({ icon: Icon, title, description }) => (
            <div key={title}>
              <dt><Icon size={22} aria-hidden /> {title}</dt>
              <dd>{description}</dd>
            </div>
          ))}
        </dl>
      </div>
    </section>
  );
}
