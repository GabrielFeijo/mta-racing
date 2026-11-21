import type { ReactNode } from 'react';
import { cn } from '@/lib/cn';
import { TONE_TEXT, type Tone } from './tone';

export function Tag({ tone = 'neutral', children, className }: { tone?: Tone; children: ReactNode; className?: string }) {
  return (
    <span
      className={cn(
        'inline-flex items-center gap-1 rounded-sm border border-line bg-bg2 px-1.5 text-2xs font-medium',
        TONE_TEXT[tone],
        className,
      )}
    >
      {children}
    </span>
  );
}
