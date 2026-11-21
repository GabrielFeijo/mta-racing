import { Power } from 'lucide-react';
import type { Circuit } from '@/types/racing';
import { formatMoney } from '@/lib/formatters';
import { sendMtaAction } from '@/lib/mta-bridge';
import { TrackMapPreview } from '@/components/track-map-preview';
import { Button, Card, Tag } from '@/components/ui';

interface CircuitCatalogCardProps {
  circuit: Circuit;
  authorized: boolean;
}

export function CircuitCatalogCard({ circuit, authorized }: CircuitCatalogCardProps) {
  return (
    <Card>
      <div className="space-y-3">
        <div className="flex items-start justify-between gap-2">
          <div className="min-w-0">
            <div className="flex items-baseline gap-2">
              <span className="font-mono text-2xs tabular-nums text-ink-faint">#{circuit.id}</span>
              <h3 className="truncate text-sm font-semibold text-ink">{circuit.name}</h3>
            </div>
            <p className="mt-0.5 text-xs text-ink-dim">{circuit.description}</p>
          </div>
          {authorized && (
            <Button
              size="sm"
              variant="secondary"
              icon={Power}
              onClick={() => sendMtaAction('toggleCircuit', { circuitId: circuit.id, isActive: !circuit.isActive })}
            >
              <span className={circuit.isActive ? 'text-ok' : 'text-signal'}>
                {circuit.isActive ? 'Ativo' : 'Desativado'}
              </span>
            </Button>
          )}
        </div>

        <TrackMapPreview checkpoints={circuit.checkpoints} startGrid={circuit.startGrid} mode={circuit.mode} heightClass="h-36" />

        <div className="flex flex-wrap items-center justify-between gap-2 text-2xs text-ink-dim">
          <span className="font-mono tabular-nums">
            {circuit.mode === 'circuit' ? `${circuit.laps} voltas` : 'Arrancada'} · {circuit.distanceKm} km · {circuit.timeLimitSec}s
          </span>
          <span>
            Entrada <span className="font-mono tabular-nums text-brass">{formatMoney(circuit.entryFee)}</span>{' '}
            <Tag>{circuit.entryCurrency === 'dirty' ? 'Sujo' : 'Limpo'}</Tag>
          </span>
        </div>
      </div>
    </Card>
  );
}
