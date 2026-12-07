import { HandTap, Keyboard, Scan } from "@phosphor-icons/react/dist/ssr";
import { DesktopPreview } from "@/components/desktop-preview";

export function Desktop() {
  return (
    <section id="desktop" className="section desktop">
      <div className="shell desktop-layout">
        <div className="desktop-copy">
          <div className="section-heading">
            <h2>让触控栏来到桌面</h2>
            <p>镜像真实 Touch Bar，保留系统 Control Strip。桌面浮窗支持经典黑、低功耗烟晶和液态玻璃。</p>
          </div>
          <dl className="desktop-behaviors">
            <div>
              <dt><Scan size={22} aria-hidden /> 全屏自动隐藏</dt>
              <dd>进入全屏 Space 时隐藏，回到普通桌面时恢复原场景。</dd>
            </div>
            <div>
              <dt><HandTap size={22} aria-hidden /> 轻触整条栏唤醒</dt>
              <dd>隐藏后轻触物理 Touch Bar 任意位置，抬手即恢复。也可通过状态栏菜单显隐。</dd>
            </div>
            <div>
              <dt><Keyboard size={22} aria-hidden /> Fn 功能键同步</dt>
              <dd>液态玻璃工作台同步物理栏横滑。按住 Fn 可查看系统功能键，松开回到工作台。</dd>
            </div>
          </dl>
        </div>
        <DesktopPreview />
      </div>
    </section>
  );
}
