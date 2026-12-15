import { Percent, Monitor, SquaresFour } from "@phosphor-icons/react/dist/ssr";

const SETTINGS = [
  {
    icon: Monitor,
    title: "显示",
    description: "浮窗固定在屏幕底部居中。可选择启动场景，自动匹配 Touch Bar 尺寸或手动调整。",
  },
  {
    icon: Percent,
    title: "用量",
    description: "勾选要在工作台显示的订阅，查看剩余额度百分比和重置时间。",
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
