"use client";

import { useState } from "react";
import { TouchBar, type QuotaDisplay } from "@/components/touch-bar";

const STYLES = [
  { id: "bars", label: "柱状图" },
  { id: "numbers", label: "百分比" },
] as const;

export function WorkspacePreview() {
  const [display, setDisplay] = useState<QuotaDisplay>("bars");

  return (
    <figure className="workspace-preview">
      <figcaption className="workspace-toolbar">
        <span>工作区预览 · 示例数据</span>
        <div className="segmented" role="group" aria-label="额度样式">
          {STYLES.map(({ id, label }) => (
            <button key={id} type="button" aria-pressed={display === id} onClick={() => setDisplay(id)}>
              {label}
            </button>
          ))}
        </div>
      </figcaption>
      <TouchBar display={display} />
      <div className="workspace-legend" aria-hidden="true">
        <span>订阅用量</span>
        <span>常用应用</span>
      </div>
    </figure>
  );
}
