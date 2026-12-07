const GITHUB = "https://github.com/CengSin/toubar-replace";
const RELEASES = `${GITHUB}/releases/latest`;

export const SITE = {
  name: "ToubarReplace",
  tagline: "把 Touch Bar 变成工作台",
  description:
    "在物理 Touch Bar 或桌面工作区查看 Agent 订阅额度、一键启动常用 App，并在桌面镜像系统触控栏。",
  github: GITHUB,
  releases: RELEASES,
  dmg: `${RELEASES}/download/ToubarReplace.dmg`,
  pkg: `${RELEASES}/download/ToubarReplace.pkg`,
  mac: "macOS 14 及以上",
  openUsage: "https://github.com/robinebers/openusage",
} as const;

export const THEME_KEY = "toubar-theme";
