import { AppWindow, ChartBar, Sparkle } from "@phosphor-icons/react/dist/ssr";
import { WorkspacePreview } from "@/components/workspace-preview";
import { SITE } from "@/lib/site";

export function Workspace() {
  return (
    <section id="workspace" className="section workspace">
      <div className="shell">
        <div className="section-heading">
          <h2>用量随时看，应用随手开</h2>
          <p>左侧查看订阅额度和重置时间，右侧一键启动固定的 App。用量多时，可在左侧横滑浏览。</p>
        </div>
        <WorkspacePreview />
        <div className="workspace-details">
          <article>
            <ChartBar className="detail-icon" size={24} aria-hidden />
            <h3>额度与余额</h3>
            <p>
              通过本机 <a className="text-link" href={SITE.openUsage}>OpenUsage</a> 读取短时、周额度和重置倒计时。按量付费服务显示余额。
            </p>
          </article>
          <article>
            <Sparkle className="detail-icon" size={24} aria-hidden />
            <h3>优先用快重置的额度</h3>
            <p>比较剩余额度与周期剩余时间，把最容易浪费的订阅放在首位，用琥珀色标出。</p>
          </article>
          <article>
            <AppWindow className="detail-icon" size={24} aria-hidden />
            <h3>固定最多五个 App</h3>
            <p>点按图标启动或切回应用，点齿轮添加、替换或移除。应用槽位随数量自动等分。</p>
          </article>
        </div>
      </div>
    </section>
  );
}
