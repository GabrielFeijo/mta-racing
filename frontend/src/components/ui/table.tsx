import type { ReactNode } from 'react';
import { cn } from '@/lib/cn';

export function Table({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <div className={cn('overflow-x-auto', className)}>
      <table
        className={cn(
          'w-full border-collapse text-left text-[13px]',
          '[&_th]:border-b [&_th]:border-line [&_th]:px-3 [&_th]:py-2 [&_th]:text-2xs [&_th]:font-medium [&_th]:whitespace-nowrap [&_th]:text-ink-faint',
          '[&_td]:border-b [&_td]:border-line/60 [&_td]:px-3 [&_td]:py-2',
          '[&_tbody_tr:last-child_td]:border-b-0',
          '[&_tbody_tr:hover]:bg-bg2/60',
        )}
      >
        {children}
      </table>
    </div>
  );
}
