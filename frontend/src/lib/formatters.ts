import type { CurrencyType, ResultStatus } from '@/types/racing';
import type { Tone } from '@/components/ui';

export function formatMoney(amount: number | null | undefined): string {
  const num = Math.floor(Number(amount) || 0);
  return 'R$ ' + num.toLocaleString('pt-BR');
}

export function formatDurationMs(ms: number | null | undefined): string {
  const totalMs = Math.max(0, Math.floor(Number(ms) || 0));
  if (totalMs === 0) return '--:--.---';
  const minutes = Math.floor(totalMs / 60000);
  const seconds = Math.floor((totalMs % 60000) / 1000);
  const millis = totalMs % 1000;
  return `${String(minutes).padStart(2, '0')}:${String(seconds).padStart(2, '0')}.${String(millis).padStart(3, '0')}`;
}

export function formatClockSec(sec: number | null | undefined): string {
  const total = Math.max(0, Math.floor(Number(sec) || 0));
  const m = Math.floor(total / 60);
  const s = total % 60;
  return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`;
}

export function formatCurrencyLabel(currency: CurrencyType | string): string {
  return currency === 'dirty' ? 'Dinheiro sujo (blocos)' : 'Dinheiro limpo';
}

export function formatCurrencyShort(currency: CurrencyType | string): string {
  return currency === 'dirty' ? 'Sujo' : 'Limpo';
}

export const RESULT_STATUS_META: Record<ResultStatus, { label: string; tone: Tone }> = {
  finished: { label: 'Finalizou', tone: 'ok' },
  dnf_exploded: { label: 'Explodiu', tone: 'signal' },
  dnf_timeout: { label: 'Tempo esgotado', tone: 'warn' },
  dnf_arrested: { label: 'Preso', tone: 'warn' },
  dnf_abandoned: { label: 'Abandonou', tone: 'neutral' },
};

export const BET_STATUS_META: Record<'pending' | 'won' | 'lost' | 'refunded', { label: string; tone: Tone }> = {
  pending: { label: 'Pendente', tone: 'neutral' },
  won: { label: 'Venceu', tone: 'brass' },
  lost: { label: 'Perdeu', tone: 'signal' },
  refunded: { label: 'Estornada', tone: 'warn' },
};
