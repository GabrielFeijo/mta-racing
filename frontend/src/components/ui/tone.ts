export type Tone = 'neutral' | 'signal' | 'brass' | 'ok' | 'warn';

export const TONE_TEXT: Record<Tone, string> = {
  neutral: 'text-ink-dim',
  signal: 'text-signal',
  brass: 'text-brass',
  ok: 'text-ok',
  warn: 'text-warn',
};

export const TONE_BAR: Record<Tone, string> = {
  neutral: 'bg-ink-dim',
  signal: 'bg-signal',
  brass: 'bg-brass',
  ok: 'bg-ok',
  warn: 'bg-warn',
};
