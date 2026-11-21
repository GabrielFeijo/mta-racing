import type { LucideIcon } from 'lucide-react';

export function EmptyState({ title, hint, icon: Icon }: { title: string; hint?: string; icon?: LucideIcon }) {
  return (
    <div className="flex flex-col items-center justify-center gap-1.5 px-6 py-10 text-center">
      {Icon && <Icon className="mb-1 h-5 w-5 text-ink-faint" strokeWidth={1.5} />}
      <div className="text-[13px] font-medium text-ink">{title}</div>
      {hint && <div className="max-w-xs text-2xs text-ink-dim">{hint}</div>}
    </div>
  );
}
