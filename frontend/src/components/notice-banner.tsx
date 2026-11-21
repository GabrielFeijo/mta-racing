import type { ReactNode } from 'react';
import { AlertTriangle } from 'lucide-react';
import { cn } from '@/lib/cn';

interface NoticeBannerProps {
  tone: 'signal' | 'warn';
  children: ReactNode;
}

export function NoticeBanner({ tone, children }: NoticeBannerProps) {
  return (
    <div
      className={cn(
        'flex items-start gap-2 rounded-sm border border-line bg-bg2 p-2.5 text-xs text-ink',
        tone === 'signal' ? 'border-l-2 border-l-signal' : 'border-l-2 border-l-warn',
      )}
    >
      <AlertTriangle
        className={cn('mt-0.5 h-3.5 w-3.5 shrink-0', tone === 'signal' ? 'text-signal' : 'text-warn')}
        strokeWidth={1.75}
      />
      <span>{children}</span>
    </div>
  );
}
