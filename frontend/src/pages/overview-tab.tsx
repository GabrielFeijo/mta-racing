import { useEffect, useState } from 'react';
import { Eye, Siren } from 'lucide-react';
import type { RacingSnapshot } from '@/types/racing';
import { RESULT_STATUS_META, formatClockSec, formatDurationMs, formatMoney } from '@/lib/formatters';
import { Card, EmptyState, Stat, Table, Tag } from '@/components/ui';

interface OverviewTabProps {
  snapshot: RacingSnapshot;
  onSelectRun: (runId: number) => void;
  onGoToLobbies: () => void;
}

export function OverviewTab({ snapshot, onSelectRun, onGoToLobbies }: OverviewTabProps) {
  const [tickOffset, setTickOffset] = useState(0);

  useEffect(() => {
    setTickOffset(0);
    if (snapshot.liveRuns.length === 0) return undefined;
    const id = window.setInterval(() => setTickOffset((prev) => prev + 1), 1000);
    return () => window.clearInterval(id);
  }, [snapshot]);

  const activePot = [...snapshot.liveRuns, ...snapshot.lobbies].reduce((acc, r) => acc + r.totalPot, 0);
  const topSpeedOverall = snapshot.topRacers.reduce((max, r) => Math.max(max, Number(r.max_speed_kmh) || 0), 0);

  return (
    <div className="space-y-4">
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        <Stat
          label="Corridas ao vivo"
          value={snapshot.liveRuns.length}
          tone={snapshot.liveRuns.length > 0 ? 'signal' : 'neutral'}
          hint={`${snapshot.lobbies.length} sala(s) em formação`}
        />
        <Stat label="Pote em disputa" value={formatMoney(activePot)} tone="brass" hint="Salas e corridas ativas" />
        <Stat
          label="Recorde de velocidade"
          value={topSpeedOverall > 0 ? `${topSpeedOverall.toFixed(1)} km/h` : '–'}
          hint="Maior marca da liga"
        />
        <Stat
          label="Circuitos ativos"
          value={snapshot.circuits.filter((c) => c.isActive).length}
          hint={
            <button onClick={onGoToLobbies} className="text-ink hover:underline">
              Abrir ou entrar em corrida →
            </button>
          }
        />
      </div>

      <Card
        title={
          <span className="flex items-center gap-2">
            {snapshot.liveRuns.length > 0 && <span className="h-1.5 w-1.5 rounded-full bg-signal" />}
            Em andamento
          </span>
        }
        flush
      >
        {snapshot.liveRuns.length === 0 ? (
          <EmptyState
            title="Nenhuma corrida na pista"
            hint="Abra uma sala em Salas e apostas para convocar corredores."
          />
        ) : (
          <div className="grid grid-cols-1 gap-3 p-3 lg:grid-cols-2">
            {snapshot.liveRuns.map((run) => {
              const isCountdown = run.status === 'countdown';
              const remain = isCountdown ? run.remainingSec : Math.max(0, run.remainingSec - tickOffset);
              return (
                <div key={run.id} className="rounded-md border border-line bg-bg2 p-3">
                  <div className="flex items-start justify-between gap-2">
                    <div className="min-w-0">
                      <div className="flex items-center gap-2 text-2xs">
                        <span className="font-mono tabular-nums text-signal">
                          {isCountdown ? `Contagem #${run.id}` : `Ao vivo #${run.id}`}
                        </span>
                        <Tag tone={run.payoutCurrency === 'dirty' ? 'warn' : 'ok'}>
                          Prêmio {run.payoutCurrency === 'dirty' ? 'sujo' : 'limpo'}
                        </Tag>
                      </div>
                      <h3 className="mt-1 truncate text-sm font-semibold text-ink">{run.circuitName}</h3>
                      <p className="text-2xs text-ink-dim">
                        {run.circuitMode === 'circuit' ? `${run.laps} voltas` : 'Arrancada'} · Pote{' '}
                        <span className="font-mono tabular-nums text-brass">{formatMoney(run.totalPot)}</span>
                      </p>
                    </div>
                    <div className="text-right">
                      <div className="font-mono text-lg tabular-nums text-ink">{formatClockSec(remain)}</div>
                      {run.policeAlerted && (
                        <Tag tone="signal" className="mt-1">
                          <Siren className="h-3 w-3" strokeWidth={1.75} /> Radar policial
                        </Tag>
                      )}
                    </div>
                  </div>

                  <div className="mt-3 space-y-1 border-t border-line pt-2">
                    {run.participants.map((p, idx) => (
                      <div key={`${p.charId}-${idx}`} className="flex items-center justify-between text-xs">
                        <span className="text-ink">
                          {p.name} <span className="text-ink-faint">{p.vehicleName}</span>
                        </span>
                        <span className="font-mono tabular-nums text-ink-dim">
                          V{p.lap}/{run.laps} · CP {p.cp}/{run.totalCheckpoints}
                        </span>
                      </div>
                    ))}
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </Card>

      <div className="grid grid-cols-1 gap-4 xl:grid-cols-12">
        <Card title="Últimas colocações" flush className="xl:col-span-7">
          {snapshot.recentPlacements.length === 0 ? (
            <EmptyState title="Nenhuma colocação registrada" />
          ) : (
            <Table>
              <thead>
                <tr>
                  <th>Pos</th>
                  <th>Piloto</th>
                  <th>Circuito</th>
                  <th>Status</th>
                  <th>Tempo</th>
                  <th className="text-right">Prêmio</th>
                </tr>
              </thead>
              <tbody>
                {snapshot.recentPlacements.slice(0, 10).map((row) => {
                  const meta = RESULT_STATUS_META[row.status] ?? RESULT_STATUS_META.dnf_abandoned;
                  return (
                    <tr key={row.id} onClick={() => onSelectRun(row.run_id)} className="cursor-pointer">
                      <td className="whitespace-nowrap font-mono tabular-nums text-brass">
                        {row.position > 0 ? `P${row.position}` : 'DNF'}
                      </td>
                      <td>
                        <div className="font-medium text-ink">{row.player_name}</div>
                        <div className="whitespace-nowrap text-2xs text-ink-faint">{row.vehicle_name}</div>
                      </td>
                      <td className="text-ink-dim">{row.circuit_name}</td>
                      <td className="whitespace-nowrap">
                        <Tag tone={meta.tone}>{meta.label}</Tag>
                      </td>
                      <td className="whitespace-nowrap font-mono tabular-nums text-ink">{formatDurationMs(row.finish_time_ms)}</td>
                      <td className="whitespace-nowrap text-right font-mono tabular-nums text-brass">
                        {row.prize_won > 0 ? formatMoney(row.prize_won) : '–'}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </Table>
          )}
        </Card>

        <Card title="Últimas baterias encerradas" flush className="xl:col-span-5">
          {snapshot.recentRuns.length === 0 ? (
            <EmptyState title="Nenhuma corrida finalizada" />
          ) : (
            <div className="divide-y divide-line/60">
              {snapshot.recentRuns.slice(0, 7).map((run) => (
                <div
                  key={run.id}
                  onClick={() => onSelectRun(run.id)}
                  className="flex cursor-pointer items-center justify-between gap-3 px-4 py-2.5 hover:bg-bg2/60"
                >
                  <div className="min-w-0">
                    <div className="flex items-baseline gap-2">
                      <span className="font-mono text-2xs tabular-nums text-ink-faint">#{run.id}</span>
                      <span className="truncate text-[13px] font-medium text-ink">{run.circuit_name}</span>
                    </div>
                    <div className="text-2xs text-ink-dim">
                      {run.winner_name || (run.status === 'cancelled' ? 'Cancelada' : 'Todos DNF')} · {run.participant_count} pilotos
                    </div>
                  </div>
                  <div className="flex shrink-0 items-center gap-3 text-right">
                    <div>
                      <div className="font-mono text-xs tabular-nums text-brass">{formatMoney(run.total_pot)}</div>
                      <div className="font-mono text-2xs tabular-nums text-ink-dim">
                        {run.winner_time_ms ? formatDurationMs(run.winner_time_ms) : 'DNF'}
                      </div>
                    </div>
                    <Eye className="h-4 w-4 text-ink-faint" strokeWidth={1.75} />
                  </div>
                </div>
              ))}
            </div>
          )}
        </Card>
      </div>
    </div>
  );
}
