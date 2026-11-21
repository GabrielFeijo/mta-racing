import type { ButtonHTMLAttributes } from 'react';
import type { LucideIcon } from 'lucide-react';
import { cn } from '@/lib/cn';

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
