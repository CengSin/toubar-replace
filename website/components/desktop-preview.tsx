"use client";

import Image from "next/image";
import { useState } from "react";
import {
  CaretDown,
  CornersOut,
  PlayPause,
  SkipBack,
  SkipForward,
  SpeakerHigh,
  SquaresFour,
  SunDim,
} from "@phosphor-icons/react";
import { TouchBar } from "@/components/touch-bar";

const THEMES = [
  { id: "black", label: "经典黑", description: "深色底板，保留触控栏的黑底外观。" },
  { id: "smoke", label: "烟晶", description: "低功耗的静态半透明材质，适用于 macOS 14 及以上。" },
  { id: "glass", label: "液态玻璃", description: "随桌面背景变化的原生液态玻璃，需要 macOS 26 及以上。" },
] as const;

const SCENES = [
  { id: "workspace", label: "工作区" },
  { id: "mirror", label: "镜像" },
] as const;

const MEDIA_KEYS = [SkipBack, PlayPause, SkipForward, SunDim, SpeakerHigh];

function MirrorBar() {
  return (
    <div className="mirror-preview-bar">
      <div><SquaresFour size={17} /><CaretDown size={15} /></div>
      <div>{MEDIA_KEYS.map((Icon, index) => <Icon key={index} size={17} />)}</div>
    </div>
  );
}

export function DesktopPreview() {
  const [theme, setTheme] = useState<(typeof THEMES)[number]>(THEMES[1]);
  const [scene, setScene] = useState<(typeof SCENES)[number]["id"]>("workspace");
  const [fullscreen, setFullscreen] = useState(false);

  return (
    <figure className="desktop-preview">
      <div className="desktop-preview-toolbar">
        <div className="segmented" role="group" aria-label="桌面场景">
          {SCENES.map(({ id, label }) => (
            <button key={id} type="button" aria-pressed={scene === id} onClick={() => setScene(id)}>
              {label}
            </button>
          ))}
        </div>
        <button
          type="button"
          className="fullscreen-toggle"
          aria-pressed={fullscreen}
          onClick={() => setFullscreen(!fullscreen)}
        >
          <CornersOut size={17} aria-hidden />
          模拟全屏
        </button>
      </div>
      <div className="desktop-preview-screen" aria-hidden="true" inert>
        <Image src="/images/desktop-wallpaper.webp" alt="" fill sizes="(max-width: 900px) 100vw, 720px" />
        <div className="desktop-preview-float" data-material={theme.id} data-hidden={fullscreen}>
          {scene === "workspace" ? <TouchBar compact /> : <MirrorBar />}
        </div>
      </div>
      <figcaption className="desktop-preview-caption">
        <div className="segmented" role="group" aria-label="桌面外观">
          {THEMES.map((option) => (
            <button
              key={option.id}
              type="button"
              aria-pressed={theme.id === option.id}
              onClick={() => setTheme(option)}
            >
              {option.label}
            </button>
          ))}
        </div>
        <p role="status">
          {fullscreen ? "全屏时自动隐藏浮窗，退出全屏后恢复当前场景。" : theme.description}
        </p>
      </figcaption>
    </figure>
  );
}
