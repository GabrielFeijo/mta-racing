import type { ButtonHTMLAttributes, ReactNode } from 'react';
import type { LucideIcon } from 'lucide-react';
import { cn } from '@/lib/cn';

export type Tone = 'neutral' | 'signal' | 'brass' | 'ok' | 'warn';

const TONE_TEXT: Record<Tone, string> = {
  neutral: 'text-ink-dim',
  signal: 'text-signal',
  brass: 'text-brass',
  ok: 'text-ok',
  warn: 'text-warn',
};

const TONE_BAR: Record<Tone, string> = {
  neutral: 'bg-ink-dim',
  signal: 'bg-signal',
  brass: 'bg-brass',
  ok: 'bg-ok',
  warn: 'bg-warn',
};

interface ButtonProps extends ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: 'primary' | 'secondary' | 'ghost' | 'danger';
  size?: 'sm' | 'md';
  icon?: LucideIcon;
}

export function Button({ variant = 'secondary', size = 'md', icon: Icon, className, children, ...rest }: ButtonProps) {
  const variants = {
    primary: 'bg-signal text-ink border border-signal hover:bg-signal/90',
    secondary: 'bg-bg2 text-ink border border-line hover:bg-bg3 hover:border-line-strong',
    ghost: 'bg-transparent text-ink-dim border border-transparent hover:bg-bg2 hover:text-ink',
    danger: 'bg-transparent text-signal border border-signal/50 hover:bg-signal/10',
  } as const;
  const sizes = { sm: 'h-7 px-2.5 text-xs gap-1.5', md: 'h-8 px-3 text-[13px] gap-2' } as const;
  return (
    <button
      {...rest}
      className={cn(
        'inline-flex shrink-0 items-center justify-center rounded-sm font-medium transition-colors',
        'disabled:cursor-not-allowed disabled:opacity-40',
        variants[variant],
        sizes[size],
        className,
      )}
    >
      {Icon && <Icon className="h-3.5 w-3.5" strokeWidth={1.75} />}
      {children}
    </button>
  );
}

interface CardProps {
  title?: ReactNode;
  action?: ReactNode;
  children: ReactNode;
  className?: string;
  flush?: boolean;
}

export function Card({ title, action, children, className, flush }: CardProps) {
  return (
    <section className={cn('rounded-md border border-line bg-bg1', className)}>
      {(title || action) && (
        <header className="flex items-center justify-between gap-3 border-b border-line px-4 py-2.5">
          <h2 className="text-[13px] font-semibold text-ink">{title}</h2>
          {action}
        </header>
      )}
      <div className={flush ? '' : 'p-4'}>{children}</div>
    </section>
  );
}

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

export function Toast({ message, ok }: { message: string; ok: boolean }) {
  return (
    <div
      role="status"
      className="pointer-events-none absolute bottom-5 left-1/2 z-50 flex -translate-x-1/2 items-center gap-2 rounded-md border border-line-strong bg-bg2 px-3.5 py-2 text-[13px] text-ink"
    >
      <span className={cn('h-1.5 w-1.5 rounded-full', ok ? 'bg-ok' : 'bg-signal')} />
      {message}
    </div>
  );
}

export function EmptyState({ title, hint, icon: Icon }: { title: string; hint?: string; icon?: LucideIcon }) {
  return (
    <div className="flex flex-col items-center justify-center gap-1.5 px-6 py-10 text-center">
      {Icon && <Icon className="mb-1 h-5 w-5 text-ink-faint" strokeWidth={1.5} />}
      <div className="text-[13px] font-medium text-ink">{title}</div>
      {hint && <div className="max-w-xs text-2xs text-ink-dim">{hint}</div>}
    </div>
  );
}

export function Meter({ value, max = 100, tone, label, showValue = true }: {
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

export function Kbd({ children }: { children: ReactNode }) {
  return (
    <kbd className="rounded-sm border border-line-strong bg-bg2 px-1.5 font-mono text-2xs text-ink-dim">{children}</kbd>
  );
}

export { Select } from './Select';
export type { SelectOption, SelectProps } from './Select';
