"use client";

import Image from "next/image";
import { List, X } from "@phosphor-icons/react";
import { useRef, useState } from "react";
import { ThemeToggle } from "@/components/theme-toggle";
import { SITE } from "@/lib/site";

const LINKS = [
  { href: "#workspace", label: "工作区" },
  { href: "#desktop", label: "桌面体验" },
  { href: "#compat", label: "兼容" },
] as const;

export function Nav() {
  const [open, setOpen] = useState(false);
  const menuButton = useRef<HTMLButtonElement>(null);

  return (
    <header
      className="site-header"
      onKeyDown={(event) => {
        if (event.key === "Escape" && open) {
          setOpen(false);
          menuButton.current?.focus();
        }
      }}
    >
      <div className="shell header-layout">
        <a href="#top" className="brand" onClick={() => setOpen(false)}>
          <Image src="/icon.png" alt="" width={32} height={32} />
          {SITE.name}
        </a>
        <nav className="header-links" aria-label="主导航">
          {LINKS.map(({ href, label }) => (
            <a key={href} href={href}>{label}</a>
          ))}
        </nav>
        <div className="header-actions">
          <ThemeToggle />
          <a href="#download" className="button button-outline header-download" onClick={() => setOpen(false)}>
            下载应用
          </a>
          <button
            ref={menuButton}
            type="button"
            className="icon-button menu-toggle"
            aria-controls="mobile-navigation"
            aria-expanded={open}
            aria-label={open ? "关闭菜单" : "打开菜单"}
            onClick={() => setOpen(!open)}
          >
            {open ? <X size={21} aria-hidden /> : <List size={21} aria-hidden />}
          </button>
        </div>
      </div>
      <nav
        id="mobile-navigation"
        className="shell mobile-nav"
        aria-label="移动端导航"
        hidden={!open}
      >
        {LINKS.map(({ href, label }) => (
          <a key={href} href={href} onClick={() => setOpen(false)}>{label}</a>
        ))}
        <a href="#download" className="mobile-download" onClick={() => setOpen(false)}>下载应用</a>
      </nav>
    </header>
  );
}
