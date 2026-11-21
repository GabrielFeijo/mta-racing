import { cn } from '@/lib/cn';
import { TONE_BAR, type Tone } from './tone';

export function Meter({
  value,
  max = 100,
  tone,
  label,
  showValue = true,
}: {
  value: number;
  max?: number;
  tone?: Tone;
  label?: string;
  showValue?: boolean;
}) {
  const pct = Math.max(0, Math.min(100, (value / max) * 100));
  const auto: Tone = pct <= 25 ? 'signal' : pct <= 55 ? 'warn' : 'ok';
  return (
    <div className="flex items-center gap-3">
      {label && <span className="w-14 shrink-0 text-2xs text-ink-dim">{label}</span>}
      <div className="h-[3px] flex-1 overflow-hidden rounded-full bg-line">
        <div className={cn('h-full rounded-full', TONE_BAR[tone ?? auto])} style={{ width: `${pct}%` }} />
      </div>
      {showValue && <span className="w-9 shrink-0 text-right font-mono text-2xs tabular-nums text-ink-dim">{Math.round(pct)}%</span>}
    </div>
  );
}
