"use client";

import { Moon, Sun } from "@phosphor-icons/react";
import { useSyncExternalStore } from "react";
import { THEME_KEY } from "@/lib/site";

const SYSTEM_THEME = "(prefers-color-scheme: dark)";

function readTheme() {
  const { theme, systemTheme } = document.documentElement.dataset;
  return (theme ?? systemTheme) === "light" ? "light" : "dark";
}

function subscribe(onChange: () => void) {
  const root = document.documentElement;
  const observer = new MutationObserver(onChange);
  observer.observe(root, { attributes: true, attributeFilter: ["data-theme", "data-system-theme"] });
  const media = window.matchMedia(SYSTEM_THEME);

  function syncSystemTheme() {
    root.dataset.systemTheme = media.matches ? "dark" : "light";
  }

  syncSystemTheme();
  media.addEventListener("change", syncSystemTheme);

  function syncPreference(event: StorageEvent) {
    if (event.key !== THEME_KEY && event.key !== null) return;
    if (event.newValue === "dark" || event.newValue === "light") {
      root.dataset.theme = event.newValue;
    } else {
      delete root.dataset.theme;
    }
  }

  window.addEventListener("storage", syncPreference);
  return () => {
    observer.disconnect();
    media.removeEventListener("change", syncSystemTheme);
    window.removeEventListener("storage", syncPreference);
  };
}

export function ThemeToggle() {
  const theme = useSyncExternalStore(subscribe, readTheme, () => "dark");

  function toggle() {
    const next = theme === "dark" ? "light" : "dark";
    document.documentElement.dataset.theme = next;
    try {
      localStorage.setItem(THEME_KEY, next);
    } catch {}
  }

  return (
    <button
      type="button"
      onClick={toggle}
      className="icon-button"
      aria-label={theme === "dark" ? "切换到浅色模式" : "切换到深色模式"}
    >
      {theme === "dark" ? <Sun size={19} aria-hidden /> : <Moon size={19} aria-hidden />}
    </button>
  );
}
