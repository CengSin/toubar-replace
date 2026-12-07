import Image from "next/image";
import { ArrowDownRight } from "@phosphor-icons/react/dist/ssr";
import { DownloadButton } from "@/components/download-button";

export function Hero() {
  return (
    <section id="top" className="hero">
      <div className="shell hero-layout">
        <div className="hero-copy">
          <p className="hero-platform">macOS 菜单栏应用</p>
          <h1>
            <span>把 Touch Bar</span>
            <span className="hero-emphasis">变成工作台</span>
          </h1>
          <p className="hero-description">
            在物理 Touch Bar 或桌面查看 Agent 订阅额度，<span className="whitespace-nowrap">一键打开常用 App。</span>
          </p>
          <div className="button-row">
            <DownloadButton />
            <a className="button button-outline" href="#workspace">
              体验工作区
              <ArrowDownRight size={17} aria-hidden />
            </a>
          </div>
        </div>
        <div className="hero-image">
          <Image
            src="/images/touch-bar-hero.webp"
            alt="带 Touch Bar 的笔记本电脑近景示意"
            width={1536}
            height={1024}
            preload
          />
        </div>
      </div>
    </section>
  );
}
