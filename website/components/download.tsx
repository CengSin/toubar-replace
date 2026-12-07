import Image from "next/image";
import { ArrowUpRight } from "@phosphor-icons/react/dist/ssr";
import { DownloadButton } from "@/components/download-button";
import { SITE } from "@/lib/site";

export function Download() {
  return (
    <section id="download" className="download-section">
      <div className="shell download-panel">
        <Image src="/icon.png" alt="" width={88} height={88} />
        <div className="download-copy">
          <h2>下载 {SITE.name}</h2>
          <p>{SITE.mac} · Intel 与 Apple Silicon</p>
          <p className="release-note">
            网页展示基于主分支，安装包对应的功能见 <a className="text-link" href={SITE.releases}>发布记录</a>。
          </p>
        </div>
        <div className="button-row">
          <DownloadButton />
          <a href={SITE.pkg} className="button button-outline">
            获取 PKG
            <ArrowUpRight size={16} aria-hidden />
          </a>
        </div>
      </div>
    </section>
  );
}
