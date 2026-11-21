import { useState } from 'react';
import { BarChart, Bar, XAxis, YAxis, Tooltip, ResponsiveContainer, CartesianGrid } from 'recharts';
import type { RacingSnapshot } from '@/types/racing';
import { formatDurationMs, formatMoney } from '@/lib/formatters';
import { Card, EmptyState, Table } from '@/components/ui';

interface LeaderboardsTabProps {
  snapshot: RacingSnapshot;
}

const C_BRASS = '#C8A455';
const C_DIM = '#A29F94';
const C_LINE = '#2C2E33';

export function LeaderboardsTab({ snapshot }: LeaderboardsTabProps) {
  const [circuitFilter, setCircuitFilter] = useState<number>(0);

  const filteredRecords = snapshot.trackRecords.filter(
    (rec) => circuitFilter === 0 || rec.circuit_id === circuitFilter
  );

  const chartData = snapshot.topRacers.slice(0, 6).map((r) => ({
    name: r.player_name.slice(0, 12),
    Vitorias: Number(r.wins),
    Podios: Number(r.podiums),
  }));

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
          <div className="h-60 w-full">
            {chartData.length > 0 ? (
              <ResponsiveContainer width="100%" height="100%">
                <BarChart data={chartData}>
                  <CartesianGrid stroke={C_LINE} vertical={false} />
                  <XAxis dataKey="name" stroke={C_DIM} fontSize={10} tickLine={false} axisLine={{ stroke: C_LINE }} />
                  <YAxis stroke={C_DIM} fontSize={10} allowDecimals={false} tickLine={false} axisLine={false} />
                  <Tooltip
                    cursor={{ fill: 'rgba(255,255,255,0.03)' }}
                    contentStyle={{
                      backgroundColor: '#16171A',
                      border: '1px solid #3D4046',
                      borderRadius: '2px',
                      fontSize: '11px',
                      color: '#ECE8DC',
                    }}
                  />
                  <Bar dataKey="Vitorias" fill={C_BRASS} radius={[1, 1, 0, 0]} />
                  <Bar dataKey="Podios" fill={C_DIM} radius={[1, 1, 0, 0]} />
                </BarChart>
              </ResponsiveContainer>
            ) : (
              <EmptyState title="Sem dados suficientes para o gráfico" />
            )}
          </div>
          <div className="mt-2 flex items-center gap-4 text-2xs text-ink-dim">
            <span className="flex items-center gap-1.5">
              <span className="h-2 w-2 rounded-sm bg-brass" /> Vitórias
            </span>
            <span className="flex items-center gap-1.5">
              <span className="h-2 w-2 rounded-sm bg-ink-dim" /> Pódios
            </span>
          </div>
        </Card>
      </div>

      <Card
        title="Melhores tempos por circuito"
        flush
        action={
          <select
            value={circuitFilter}
            onChange={(e) => setCircuitFilter(Number(e.target.value))}
            className="h-7 rounded-sm border border-line bg-bg2 px-2 text-xs text-ink outline-none focus:border-line-strong"
          >
            <option value={0}>Todos os circuitos</option>
            {snapshot.circuits.map((c) => (
              <option key={c.id} value={c.id}>
                {c.name}
              </option>
            ))}
          </select>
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
