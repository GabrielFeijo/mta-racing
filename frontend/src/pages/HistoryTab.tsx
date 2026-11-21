import { useState } from 'react';
import { Search, Eye, Siren } from 'lucide-react';
import type { RacingSnapshot } from '@/types/racing';
import { formatDurationMs, formatMoney } from '@/lib/formatters';
import { Button, Card, EmptyState, Table, Tag } from '@/components/ui';
import { cn } from '@/lib/cn';

interface HistoryTabProps {
  snapshot: RacingSnapshot;
  onSelectRun: (runId: number) => void;
}

export function HistoryTab({ snapshot, onSelectRun }: HistoryTabProps) {
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState<'all' | 'finished' | 'cancelled'>('all');

  const filtered = snapshot.recentRuns.filter((run) => {
    if (statusFilter !== 'all' && run.status !== statusFilter) return false;
    if (!search.trim()) return true;
    const term = search.toLowerCase();
    return (
      run.circuit_name.toLowerCase().includes(term) ||
      (run.winner_name && run.winner_name.toLowerCase().includes(term)) ||
      run.host_name.toLowerCase().includes(term) ||
      String(run.id).includes(term)
    );
  });

  return (
    <div className="space-y-3">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="relative min-w-[220px] flex-1">
          <Search className="pointer-events-none absolute left-2.5 top-2 h-4 w-4 text-ink-faint" strokeWidth={1.75} />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Filtrar por circuito, vencedor, host ou #ID"
            className="h-8 w-full rounded-sm border border-line bg-bg2 pl-8 pr-3 text-[13px] text-ink outline-none placeholder:text-ink-faint focus:border-line-strong"
          />
        </div>

        <div className="flex items-center gap-1">
          {(['all', 'finished', 'cancelled'] as const).map((st) => (
            <button
              key={st}
              onClick={() => setStatusFilter(st)}
              className={cn(
                'h-8 rounded-sm px-3 text-[13px] transition-colors',
                statusFilter === st ? 'bg-bg3 text-ink' : 'text-ink-dim hover:bg-bg2 hover:text-ink',
              )}
            >
              {st === 'all' ? 'Todas' : st === 'finished' ? 'Finalizadas' : 'Canceladas'}
            </button>
          ))}
        </div>
      </div>

      <Card flush>
        {filtered.length === 0 ? (
          <EmptyState title="Nenhuma bateria encontrada" hint="Ajuste a busca ou o filtro de status." />
        ) : (
          <Table>
            <thead>
              <tr>
                <th>ID</th>
                <th>Circuito</th>
                <th>Vencedor</th>
                <th>Melhor tempo</th>
                <th>Pote</th>
                <th>Grid</th>
                <th>Polícia</th>
                <th className="text-right">Detalhes</th>
              </tr>
            </thead>
            <tbody>
              {filtered.map((run) => (
                <tr key={run.id} onClick={() => onSelectRun(run.id)} className="cursor-pointer">
                  <td className="font-mono tabular-nums text-ink-faint">#{run.id}</td>
                  <td>
                    <div className="font-medium text-ink">{run.circuit_name}</div>
                    <div className="text-2xs text-ink-faint">Host {run.host_name}</div>
                  </td>
                  <td className="text-ink">
                    {run.winner_name || (run.status === 'cancelled' ? 'Cancelada' : 'Todos DNF')}
                  </td>
                  <td className="font-mono tabular-nums text-ink">
                    {run.winner_time_ms ? formatDurationMs(run.winner_time_ms) : '–'}
                  </td>
                  <td>
                    <div className="font-mono tabular-nums text-brass">{formatMoney(run.total_pot)}</div>
                    <Tag tone={run.payout_currency === 'dirty' ? 'warn' : 'ok'} className="mt-0.5">
                      {run.payout_currency === 'dirty' ? 'Sujo' : 'Limpo'}
                    </Tag>
                  </td>
                  <td className="font-mono tabular-nums text-ink-dim">{run.participant_count}</td>
                  <td className="text-2xs">
                    {run.police_alerted === 1 ? (
                      <span className="inline-flex items-center gap-1 text-signal">
                        <Siren className="h-3.5 w-3.5" strokeWidth={1.75} /> Acionada
                      </span>
                    ) : (
                      <span className="text-ink-faint">Limpo</span>
                    )}
                  </td>
                  <td className="text-right">
                    <Button size="sm" variant="ghost" icon={Eye}>
                      Ver
                    </Button>
                  </td>
                </tr>
              ))}
            </tbody>
          </Table>
        )}
      </Card>
    </div>
  );
}
