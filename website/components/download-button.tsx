import { DownloadSimple } from "@phosphor-icons/react/dist/ssr";
import { cn } from "@/lib/cn";
import { SITE } from "@/lib/site";

export function DownloadButton({ className }: { className?: string }) {
  return (
    <a href={SITE.dmg} className={cn("button button-primary", className)}>
      <DownloadSimple size={18} aria-hidden />
      下载应用
    </a>
  );
}
