import { CaretDown, Laptop, Monitor } from "@phosphor-icons/react/dist/ssr";
import { SITE } from "@/lib/site";

export function Compatibility() {
  return (
    <section id="compat" className="section compatibility">
      <div className="shell">
        <div className="section-heading">
          <h2>有无 Touch Bar，都能用</h2>
          <p>{SITE.mac}，支持 Intel 和 Apple Silicon。</p>
        </div>
        <div className="compatibility-grid">
          <article>
            <Laptop size={27} className="detail-icon" aria-hidden />
            <h3>物理 Touch Bar</h3>
            <p>点左侧网格键进入全宽工作台，点 Escape 槽的返回键回到镜像。硬件画面实时显示在桌面，鼠标可穿透浮窗。</p>
          </article>
          <article>
            <Monitor size={27} className="detail-icon" aria-hidden />
            <h3>桌面工作区</h3>
            <p>没有物理栏时，从状态栏菜单切换到 Workspace。桌面条可以直接点击，照样查看额度和启动应用。</p>
          </article>
        </div>
        <div className="help-list">
          <details>
            <summary>工作区没有显示额度？<CaretDown size={16} aria-hidden /></summary>
            <p>
              安装并运行本机 <a href={SITE.openUsage} className="text-link">OpenUsage</a>，再到「设置 → 用量」勾选订阅。打开工作区时立即读取，显示期间每 5 分钟刷新，隐藏或休眠时暂停。
            </p>
          </details>
          <details>
            <summary>镜像画面没有更新？<CaretDown size={16} aria-hidden /></summary>
            <p>从菜单栏打开「Touch Bar 系统设置…」，检查触控栏内容与 Fn 行为。需要恢复 Control Strip 时，可在应用的「帮助…」查看操作指引。</p>
          </details>
        </div>
      </div>
    </section>
  );
}
