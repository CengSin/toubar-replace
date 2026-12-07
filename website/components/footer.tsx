import Image from "next/image";
import { ArrowUpRight } from "@phosphor-icons/react/dist/ssr";
import { SITE } from "@/lib/site";

export function Footer() {
  return (
    <footer className="site-footer">
      <div className="shell footer-layout">
        <a href="#top" className="brand">
          <Image src="/icon.png" alt="" width={28} height={28} />
          {SITE.name}
        </a>
        <nav aria-label="页脚导航">
          <a href="#workspace">工作区</a>
          <a href="#compat">兼容</a>
          <a href={SITE.github}>GitHub <ArrowUpRight size={14} aria-hidden /></a>
        </nav>
      </div>
    </footer>
  );
}
