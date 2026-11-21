import type { ReactNode } from 'react';
import type { LucideIcon } from 'lucide-react';
import { cn } from '@/lib/cn';

interface TabsProps<T extends string> {
  items: Array<{ key: T; label: string; icon?: LucideIcon; badge?: ReactNode }>;
  value: T;
  onChange: (key: T) => void;
  orientation?: 'horizontal' | 'vertical';
}

export function Tabs<T extends string>({ items, value, onChange, orientation = 'horizontal' }: TabsProps<T>) {
  const vertical = orientation === 'vertical';
  return (
    <nav className={cn('flex gap-0.5', vertical ? 'flex-col' : 'flex-row items-center')}>
      {items.map(({ key, label, icon: Icon, badge }) => {
        const active = key === value;
        return (
          <button
            key={key}
            onClick={() => onChange(key)}
            className={cn(
              'flex h-8 items-center gap-2.5 rounded-sm px-2.5 text-[13px] transition-colors',
              active ? 'bg-bg2 text-ink' : 'text-ink-dim hover:bg-bg2/60 hover:text-ink',
            )}
          >
            {Icon && <Icon className={cn('h-4 w-4', active ? 'text-signal' : 'text-ink-faint')} strokeWidth={1.75} />}
            <span className="flex-1 text-left">{label}</span>
            {badge}
          </button>
        );
      })}
    </nav>
  );
}
