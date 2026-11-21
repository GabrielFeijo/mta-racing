import type { ReactNode } from 'react';
import { cn } from '@/lib/cn';
import { TONE_TEXT, type Tone } from './tone';

interface StatProps {
  label: string;
  value: ReactNode;
  hint?: ReactNode;
  tone?: Tone;
  className?: string;
}

export function Stat({ label, value, hint, tone = 'neutral', className }: StatProps) {
  return (
    <div className={cn('rounded-md border border-line bg-bg1 px-4 py-3', className)}>
      <div className="text-2xs text-ink-faint">{label}</div>
      <div className={cn('mt-1 font-mono text-xl font-medium tabular-nums', tone === 'neutral' ? 'text-ink' : TONE_TEXT[tone])}>
        {value}
      </div>
      {hint && <div className="mt-0.5 text-2xs text-ink-dim">{hint}</div>}
    </div>
  );
}
