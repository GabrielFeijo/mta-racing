import { useState } from 'react';
import type { RacingSnapshot } from '@/types/racing';
import { formatDurationMs, formatMoney } from '@/lib/formatters';
import { TopRacersChart } from '@/components/top-racers-chart';
import { Card, EmptyState, Select, Table } from '@/components/ui';

interface LeaderboardsTabProps {
  snapshot: RacingSnapshot;
}

export function LeaderboardsTab({ snapshot }: LeaderboardsTabProps) {
  const [circuitFilter, setCircuitFilter] = useState<number>(0);

  const filteredRecords = snapshot.trackRecords.filter(
    (rec) => circuitFilter === 0 || rec.circuit_id === circuitFilter
  );

  return (
    <div className="space-y-4">
      <div className="grid grid-cols-1 gap-4 xl:grid-cols-12">
        <Card title="Classificação geral dos pilotos" flush className="xl:col-span-7">
          {snapshot.topRacers.length === 0 ? (
            <EmptyState title="Ainda não há pilotos ranqueados" />
          ) : (
            <Table>
              <thead>
                <tr>
                  <th>#</th>
                  <th>Piloto</th>
                  <th>Vitórias</th>
                  <th>Pódios</th>
                  <th>Corridas (DNF)</th>
                  <th>Vel. máx.</th>
                  <th className="text-right">Premiação</th>
                </tr>
              </thead>
              <tbody>
                {snapshot.topRacers.map((racer, idx) => (
                  <tr key={racer.char_id}>
                    <td className={`whitespace-nowrap font-mono tabular-nums ${idx < 3 ? 'text-brass' : 'text-ink-faint'}`}>{idx + 1}</td>
                    <td className="whitespace-nowrap font-medium text-ink">{racer.player_name}</td>
                    <td className="whitespace-nowrap font-mono tabular-nums text-ink">{racer.wins}</td>
                    <td className="whitespace-nowrap font-mono tabular-nums text-ink-dim">{racer.podiums}</td>
                    <td className="whitespace-nowrap font-mono tabular-nums text-ink-dim">
                      {racer.total_races} <span className="text-ink-faint">({racer.dnfs})</span>
                    </td>
                    <td className="whitespace-nowrap font-mono tabular-nums text-ink-dim">{Number(racer.max_speed_kmh).toFixed(1)} km/h</td>
                    <td className="whitespace-nowrap text-right font-mono tabular-nums text-brass">{formatMoney(racer.total_prize)}</td>
                  </tr>
                ))}
              </tbody>
            </Table>
          )}
        </Card>

        <Card title="Vitórias e pódios (top 6)" className="xl:col-span-5">
          <TopRacersChart topRacers={snapshot.topRacers} />
        </Card>
      </div>

      <Card
        title="Melhores tempos por circuito"
        flush
        action={
          <Select
            size="sm"
            align="right"
            value={circuitFilter}
            onChange={setCircuitFilter}
            className="min-w-[160px]"
            options={[
              { value: 0, label: 'Todos os circuitos' },
              ...snapshot.circuits.map((c) => ({ value: c.id, label: c.name })),
            ]}
          />
        }
      >
        {filteredRecords.length === 0 ? (
          <EmptyState title="Nenhum recorde neste filtro" />
        ) : (
          <Table>
            <thead>
              <tr>
                <th>#</th>
                <th>Circuito</th>
                <th>Piloto</th>
                <th>Veículo</th>
                <th>Melhor tempo</th>
                <th>Vel. máx.</th>
                <th className="text-right">Data</th>
              </tr>
            </thead>
            <tbody>
              {filteredRecords.map((rec, i) => (
                <tr key={`${rec.circuit_id}-${rec.char_id}-${i}`}>
                  <td className={`font-mono tabular-nums ${i < 3 ? 'text-brass' : 'text-ink-faint'}`}>{i + 1}</td>
                  <td className="font-medium text-ink">{rec.circuit_name}</td>
                  <td className="text-ink">{rec.player_name}</td>
                  <td className="text-ink-dim">{rec.vehicle_name}</td>
                  <td className="font-mono tabular-nums text-brass">{formatDurationMs(rec.finish_time_ms)}</td>
                  <td className="font-mono tabular-nums text-ink-dim">{Number(rec.top_speed_kmh).toFixed(1)} km/h</td>
                  <td className="text-right font-mono text-2xs tabular-nums text-ink-faint">{rec.achieved_at}</td>
                </tr>
              ))}
            </tbody>
          </Table>
        )}
      </Card>
    </div>
  );
}
