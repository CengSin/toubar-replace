"use client";

import Image from "next/image";
import { useState } from "react";
import {
  CornersOut,
  PlayPause,
  SkipBack,
  SkipForward,
  SpeakerHigh,
  SunDim,
} from "@phosphor-icons/react";
import { CollapseGlyph, TouchBar } from "@/components/touch-bar";

const SCENES = [
  { id: "workspace", label: "工作区" },
  { id: "mirror", label: "镜像" },
] as const;

const MEDIA_KEYS = [SkipBack, PlayPause, SkipForward, SunDim, SpeakerHigh];

function MirrorBar() {
  return (
    <div className="mirror-preview-bar">
      <div aria-hidden="true">
        <svg width="20" height="16" viewBox="0 0 20 16" fill="none" stroke="currentColor" strokeWidth="1.75">
          <rect x="1" y="2" width="18" height="12" rx="2.5" />
          <path d="M12 2v12M12 8h7" />
        </svg>
        <CollapseGlyph />
      </div>
      <div>{MEDIA_KEYS.map((Icon, index) => <Icon key={index} size={17} />)}</div>
    </div>
  );
}

export function DesktopPreview() {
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
        <div className="desktop-preview-float" data-hidden={fullscreen}>
          {scene === "workspace" ? <TouchBar compact /> : <MirrorBar />}
        </div>
      </div>
      <figcaption className="desktop-preview-caption">
        <p role="status">
          {fullscreen ? "全屏时自动隐藏浮窗，退出全屏后恢复当前场景。" : "浮窗固定在屏幕底部居中，随显示分辨率自动调整尺寸。"}
        </p>
      </figcaption>
    </figure>
  );
}
