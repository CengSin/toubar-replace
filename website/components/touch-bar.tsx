import Image from "next/image";
import { CaretDown, CaretLeft, GearSix } from "@phosphor-icons/react/dist/ssr";

const QUOTAS = [
  {
    name: "Codex",
    icon: "codex",
    short: 82,
    weekly: 94,
    reset: { time: "9h", ratio: 5 },
    recommended: true,
  },
  {
    name: "Claude Code",
    icon: "claudeCode",
    short: 63,
    weekly: 71,
    reset: { time: "4d", ratio: 57 },
  },
  {
    name: "Cursor",
    icon: "cursor",
    short: 47,
    weekly: 68,
    reset: { time: "3d", ratio: 43 },
  },
  {
    name: "Grok Build",
    icon: "grokBuild",
    short: 76,
    weekly: 51,
    reset: { time: "5d", ratio: 71 },
  },
] as const;

const PINNED_APPS = [
  { name: "Codex", icon: "codex" },
  { name: "Cursor", icon: "cursor" },
  { name: "Antigravity", icon: "antigravity" },
] as const;

function AgentIcon({ icon }: { icon: string }) {
  return (
    <Image
      src={`/agents/${icon}.png`}
      width={24}
      height={24}
      className="agent-icon"
      alt=""
    />
  );
}

function Metric({
  name,
  value,
  ratio,
  accent,
}: {
  name: string;
  value: string;
  ratio: number;
  accent?: "amber" | "cyan";
}) {
  return (
    <div className="quota-metric" data-accent={accent}>
      <dt>{name}</dt>
      <dd>
        <span className="metric-value">{value}</span>
        <span className="metric-track" aria-hidden="true">
          <span className="metric-fill" style={{ height: `${ratio}%` }} />
        </span>
      </dd>
    </div>
  );
}

export type QuotaDisplay = "bars" | "numbers";

export function TouchBar({
  display = "bars",
  compact = false,
}: {
  display?: QuotaDisplay;
  compact?: boolean;
}) {
  const quotas = compact ? QUOTAS.slice(0, 2) : QUOTAS;

  return (
    <div className="workspace-bar" data-display={display} data-compact={compact || undefined}>
      <div className="workspace-keys" aria-hidden="true">
        <span><CaretLeft size={16} /></span>
        <span><CaretDown size={16} /></span>
      </div>
      <div className="workspace-zones">
        <ul className="quota-rail" tabIndex={compact ? undefined : 0} aria-label="订阅额度示例，横向滚动查看">
          {quotas.map((quota) => {
            const recommended = "recommended" in quota && quota.recommended;
            return (
              <li key={quota.icon} className="quota-card" data-recommended={recommended || undefined}>
                <div className="quota-identity">
                  <AgentIcon icon={quota.icon} />
                  <span>{quota.name}</span>
                  {recommended && <span className="sr-only">，优先使用</span>}
                </div>
                <dl className="quota-metrics">
                  <Metric name="5h" value={`${quota.short}%`} ratio={quota.short} />
                  <Metric name="周" value={`${quota.weekly}%`} ratio={quota.weekly} accent={recommended ? "amber" : undefined} />
                  <Metric name="重置" value={quota.reset.time} ratio={quota.reset.ratio} accent="cyan" />
                </dl>
              </li>
            );
          })}
          {!compact && (
            <li className="quota-card credit-card">
              <div className="quota-identity">
                <AgentIcon icon="openrouter" />
                <span>OpenRouter</span>
              </div>
              <p><strong>$12.50</strong> 余额</p>
            </li>
          )}
        </ul>
        <div className="workspace-app-zone">
          <ul className="pinned-apps" aria-label="固定应用示例">
            {PINNED_APPS.map((app) => (
              <li key={app.icon} title={app.name}>
                <AgentIcon icon={app.icon} />
                <span className="pinned-app-name">{app.name}</span>
              </li>
            ))}
          </ul>
          {compact ? (
            <span className="preview-gear"><GearSix size={17} aria-hidden /></span>
          ) : (
            <a href="#setup" className="preview-gear" aria-label="查看应用设置">
              <GearSix size={19} aria-hidden />
            </a>
          )}
        </div>
      </div>
    </div>
  );
}
