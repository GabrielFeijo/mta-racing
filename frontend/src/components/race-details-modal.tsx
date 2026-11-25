import { X, Siren } from 'lucide-react';
import type { RunDetailsPayload } from '@/types/racing';
import { BET_STATUS_META, RESULT_STATUS_META, formatCurrencyLabel, formatDurationMs, formatMoney } from '@/lib/formatters';
import { Button, EmptyState, Table, Tag } from '@/components/ui';

interface RaceDetailsModalProps {
  details: RunDetailsPayload | null;
  loading: boolean;
  onClose: () => void;
}

export function RaceDetailsModal({ details, loading, onClose }: RaceDetailsModalProps) {
  if (!loading && !details) return null;

  const finishers = details?.results.filter((r) => r.status === 'finished').slice(0, 3) ?? [];

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-bg0/80 p-4" onClick={onClose}>
      <div
        className="flex max-h-[88vh] w-full max-w-4xl flex-col overflow-hidden rounded-md border border-line-strong bg-bg1"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="flex items-start justify-between gap-3 border-b border-line px-5 py-3">
          <div className="min-w-0">
            <div className="flex items-baseline gap-2">
              <span className="font-mono text-xs tabular-nums text-brass">#{details?.run.id ?? '…'}</span>
              <h3 className="truncate text-base font-semibold text-ink">
                {details?.run.circuit_name ?? 'Carregando bateria…'}
              </h3>
            </div>
            {details && (
              <p className="mt-0.5 text-2xs text-ink-dim">
                Host {details.run.host_name} · <span className="font-mono tabular-nums">{details.run.distance_km} km</span> · Pote{' '}
                <span className="font-mono tabular-nums text-brass">{formatMoney(details.run.total_pot)}</span> (
                {formatCurrencyLabel(details.run.payout_currency).toLowerCase()})
              </p>
            )}
          </div>
          <Button variant="ghost" size="sm" icon={X} onClick={onClose} aria-label="Fechar" />
        </div>

        <div className="flex-1 space-y-4 overflow-y-auto p-5">
          {loading || !details ? (
            <EmptyState title="Carregando dados da bateria…" />
          ) : (
            <>
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
                {[0, 1, 2].map((idx) => {
                  const racer = finishers[idx];
                  return (
                    <div key={idx} className="rounded-md border border-line bg-bg2 px-4 py-3">
                      <div className="flex items-center justify-between text-2xs">
                        <span className="font-mono tabular-nums text-brass">{idx + 1}º lugar</span>
                        {racer && (
                          <span className="font-mono tabular-nums text-ink-dim">{formatMoney(racer.prize_won)}</span>
                        )}
                      </div>
                      {racer ? (
                        <div className="mt-1.5">
                          <div className="truncate text-sm font-semibold text-ink">{racer.player_name}</div>
                          <div className="text-2xs text-ink-dim">{racer.vehicle_name}</div>
                          <div className="mt-1 font-mono text-xs tabular-nums text-ink">
                            {formatDurationMs(racer.finish_time_ms)}
                            <span className="text-ink-dim"> · {racer.top_speed_kmh} km/h</span>
                          </div>
                        </div>
                      ) : (
                        <div className="mt-2 text-2xs text-ink-faint">Sem concluinte registrado</div>
                      )}
                    </div>
                  );
                })}
              </div>

              <div className="flex flex-wrap items-center gap-2 text-2xs text-ink-dim">
                <Tag>
                  {details.run.circuit_mode === 'circuit' ? 'Circuito' : 'Arrancada'} · {details.run.laps} volta
                  {details.run.laps > 1 ? 's' : ''}
                </Tag>
                <Tag>
                  Limite <span className="font-mono tabular-nums">{details.run.time_limit_sec}s</span>
                </Tag>
                {details.run.police_alerted === 1 && (
                  <Tag tone="signal">
                    <Siren className="h-3 w-3" strokeWidth={1.75} /> Alerta policial
                  </Tag>
                )}
              </div>

              <div className="overflow-hidden rounded-md border border-line">
                <div className="border-b border-line bg-bg2 px-4 py-2 text-[13px] font-semibold text-ink">
                  Classificação e estado dos veículos
                </div>
                <Table>
                  <thead>
                    <tr>
                      <th>Pos</th>
                      <th>Piloto</th>
                      <th>Veículo</th>
                      <th>Status</th>
                      <th>Tempo</th>
                      <th>Vel. máx.</th>
                      <th>Motor / pneus / comb.</th>
                      <th className="text-right">Prêmio</th>
                    </tr>
                  </thead>
                  <tbody>
                    {details.results.map((r, i) => {
                      const meta = RESULT_STATUS_META[r.status] ?? RESULT_STATUS_META.dnf_abandoned;
                      return (
                        <tr key={`${r.char_id}-${i}`}>
                          <td className="font-mono tabular-nums text-brass">{r.position > 0 ? `P${r.position}` : 'DNF'}</td>
                          <td className="font-medium text-ink">{r.player_name}</td>
                          <td className="text-ink-dim">{r.vehicle_name}</td>
                          <td>
                            <Tag tone={meta.tone}>{meta.label}</Tag>
                          </td>
                          <td className="font-mono tabular-nums text-ink">{formatDurationMs(r.finish_time_ms)}</td>
                          <td className="font-mono tabular-nums text-ink-dim">{Number(r.top_speed_kmh).toFixed(1)} km/h</td>
                          <td className="font-mono tabular-nums text-ink-dim">
                            {Math.round(r.wear_engine)}% / {Math.round(r.wear_tires)}% / {Math.round(r.wear_brakes)}%
                          </td>
                          <td className="text-right font-mono tabular-nums text-brass">
                            {r.prize_won > 0 ? formatMoney(r.prize_won) : '–'}
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </Table>
              </div>

              {details.bets.length > 0 && (
                <div className="overflow-hidden rounded-md border border-line">
                  <div className="border-b border-line bg-bg2 px-4 py-2 text-[13px] font-semibold text-ink">
                    Apostas ({details.bets.length})
                  </div>
                  <div className="divide-y divide-line/60 text-[13px]">
                    {details.bets.map((b, idx) => {
                      const betMeta = BET_STATUS_META[b.status] ?? BET_STATUS_META.pending;
                      return (
                        <div key={idx} className="flex items-center justify-between px-4 py-2">
                          <span className="text-ink-dim">
                            <span className="text-ink">{b.bettor_name}</span> → <span className="text-ink">{b.target_name}</span>
                          </span>
                          <div className="flex items-center gap-3 font-mono tabular-nums">
                            <span className="text-ink-dim">{formatMoney(b.amount)}</span>
                            <Tag tone={betMeta.tone}>
                              {b.status === 'won' ? `Retorno ${formatMoney(b.payout)}` : betMeta.label}
                            </Tag>
                          </div>
                        </div>
                      );
                    })}
                  </div>
                </div>
              )}
            </>
          )}
        </div>
      </div>
    </div>
  );
}
