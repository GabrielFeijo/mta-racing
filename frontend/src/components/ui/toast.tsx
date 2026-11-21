import { cn } from '@/lib/cn';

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
