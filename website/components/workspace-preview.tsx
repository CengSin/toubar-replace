import { TouchBar } from "@/components/touch-bar";

export function WorkspacePreview() {
  return (
    <figure className="workspace-preview">
      <figcaption className="workspace-toolbar">
        <span>工作区预览 · 示例数据</span>
      </figcaption>
      <TouchBar />
      <div className="workspace-legend" aria-hidden="true">
        <span>订阅用量</span>
        <span>常用应用</span>
      </div>
    </figure>
  );
}
