import { useEffect, useState } from 'react';
import type { ReactNode } from 'react';
import { Lock, Plus, Power, Save } from 'lucide-react';
import type { BuilderDraft, CircuitMode, CurrencyType, RacingSnapshot } from '@/types/racing';
import { formatMoney } from '@/lib/formatters';
import { sendMtaAction } from '@/lib/mtaBridge';
import { TrackMapPreview } from '@/components/TrackMapPreview';
import { Button, Card, Select, Tag } from '@/components/ui';
import { cn } from '@/lib/cn';

interface TrackStudioTabProps {
  snapshot: RacingSnapshot;
  externalDraft: BuilderDraft | null;
}

const EMPTY_DRAFT: BuilderDraft = {
  name: '',
  description: '',
  mode: 'sprint',
  laps: 1,
  timeLimitSec: 180,
  minPlayers: 1,
  maxPlayers: 8,
  entryFee: 10000,
  entryCurrency: 'clean',
  payoutCurrency: 'dirty',
  checkpoints: [],
  startGrid: [],
};

const FIELD =
  'h-8 w-full rounded-sm border border-line bg-bg2 px-2.5 text-[13px] text-ink outline-none focus:border-line-strong disabled:opacity-40';
const NUM = cn(FIELD, 'font-mono tabular-nums');

function Field({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div>
      <label className="mb-1 block text-2xs text-ink-dim">{label}</label>
      {children}
    </div>
  );
}

export function TrackStudioTab({ snapshot, externalDraft }: TrackStudioTabProps) {
  const cfg = snapshot.config;
  const [draft, setDraft] = useState<BuilderDraft>(() =>
    externalDraft ?? {
      ...EMPTY_DRAFT,
      laps: cfg?.defaultLaps ?? 1,
      timeLimitSec: cfg?.defaultTimeLimitSec ?? 180,
      minPlayers: cfg?.defaultMinPlayers ?? 1,
      maxPlayers: cfg?.defaultMaxPlayers ?? 8,
      entryFee: cfg?.defaultEntryFee ?? 10000,
      entryCurrency: cfg?.defaultEntryCurrency ?? 'clean',
      payoutCurrency: cfg?.defaultPayoutCurrency ?? 'dirty',
    }
  );

  useEffect(() => {
    if (externalDraft) {
      setDraft((prev) => ({
        ...prev,
        ...externalDraft,
        name: externalDraft.name || prev.name,
        description: externalDraft.description || prev.description,
      }));
    }
  }, [externalDraft]);

  const authorized = snapshot.profile.canBuildCircuits;
  const minLaps = cfg?.minLaps ?? 1;
  const maxLaps = cfg?.maxLaps ?? 10;
  const minTimeLimitSec = cfg?.minTimeLimitSec ?? 45;
  const maxTimeLimitSec = cfg?.maxTimeLimitSec ?? 900;
  const minCircuitPlayers = cfg?.minCircuitPlayers ?? 1;
  const maxCircuitPlayers = cfg?.maxCircuitPlayers ?? 16;
  const minEntryFee = cfg?.minEntryFee ?? 1000;
  const maxEntryFee = cfg?.maxEntryFee ?? 2500000;
  const minCircuitNameLength = cfg?.minCircuitNameLength ?? 3;
  const minCheckpointsRequired =
    draft.mode === 'circuit' ? (cfg?.minCheckpointsCircuit ?? 4) : (cfg?.minCheckpointsSprint ?? 3);
  const houseFeePercent = cfg?.cleanHouseFeePercent ?? 10;

  return (
    <div className="space-y-4">
      {authorized ? (
        <Card
          title="Track Studio"
          action={
            <Button variant="primary" size="sm" icon={Plus} onClick={() => sendMtaAction('startTrackBuilder', { draft })}>
              Capturar pontos no mapa
            </Button>
          }
        >
          <div className="grid grid-cols-1 gap-5 xl:grid-cols-12">
            <div className="space-y-3 xl:col-span-7">
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <Field label="Nome do circuito">
                  <input
                    type="text"
                    value={draft.name}
                    onChange={(e) => setDraft({ ...draft, name: e.target.value })}
                    placeholder="Ex: Marginal Sul Clandestina"
                    className={FIELD}
                  />
                </Field>
                <Field label="Modalidade">
                  <Select<CircuitMode>
                    value={draft.mode}
                    onChange={(mode) => setDraft({ ...draft, mode })}
                    className="w-full"
                    options={[
                      { value: 'sprint', label: 'Arrancada / ponto a ponto' },
                      { value: 'circuit', label: 'Circuito fechado (voltas)' },
                    ]}
                  />
                </Field>
              </div>

              <Field label="Descrição">
                <input
                  type="text"
                  value={draft.description}
                  onChange={(e) => setDraft({ ...draft, description: e.target.value })}
                  placeholder="Trecho de alta velocidade com curvas fechadas..."
                  className={FIELD}
                />
              </Field>

              <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
                <Field label="Voltas">
                  <input
                    type="number"
                    min={minLaps}
                    max={maxLaps}
                    disabled={draft.mode === 'sprint'}
                    value={draft.mode === 'sprint' ? 1 : draft.laps}
                    onChange={(e) => setDraft({ ...draft, laps: Number(e.target.value) })}
                    className={NUM}
                  />
                </Field>
                <Field label="Tempo limite (s)">
                  <input
                    type="number"
                    min={minTimeLimitSec}
                    max={maxTimeLimitSec}
                    value={draft.timeLimitSec}
                    onChange={(e) => setDraft({ ...draft, timeLimitSec: Number(e.target.value) })}
                    className={NUM}
                  />
                </Field>
                <Field label="Mín. pilotos">
                  <input
                    type="number"
                    min={minCircuitPlayers}
                    max={maxCircuitPlayers}
                    value={draft.minPlayers ?? (cfg?.defaultMinPlayers ?? 1)}
                    onChange={(e) => setDraft({ ...draft, minPlayers: Number(e.target.value) })}
                    className={NUM}
                  />
                </Field>
                <Field label="Máx. pilotos">
                  <input
                    type="number"
                    min={minCircuitPlayers}
                    max={maxCircuitPlayers}
                    value={draft.maxPlayers ?? (cfg?.defaultMaxPlayers ?? 8)}
                    onChange={(e) => setDraft({ ...draft, maxPlayers: Number(e.target.value) })}
                    className={NUM}
                  />
                </Field>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
                <Field label="Taxa de entrada (R$)">
                  <input
                    type="number"
                    min={minEntryFee}
                    max={maxEntryFee}
                    step={500}
                    value={draft.entryFee}
                    onChange={(e) => setDraft({ ...draft, entryFee: Number(e.target.value) })}
                    className={NUM}
                  />
                </Field>
                <Field label="Moeda de entrada">
                  <Select<CurrencyType>
                    value={draft.entryCurrency}
                    onChange={(entryCurrency) => setDraft({ ...draft, entryCurrency })}
                    className="w-full"
                    options={[
                      { value: 'clean', label: 'Dinheiro limpo' },
                      { value: 'dirty', label: 'Dinheiro sujo (blocos)' },
                    ]}
                  />
                </Field>
                <Field label="Moeda do prêmio">
                  <Select<CurrencyType>
                    value={draft.payoutCurrency}
                    onChange={(payoutCurrency) => setDraft({ ...draft, payoutCurrency })}
                    className="w-full"
                    options={[
                      { value: 'dirty', label: 'Dinheiro sujo (blocos)' },
                      { value: 'clean', label: `Dinheiro limpo (taxa ${houseFeePercent}%)` },
                    ]}
                  />
                </Field>
              </div>
            </div>

            <div className="space-y-3 xl:col-span-5">
              <TrackMapPreview
                checkpoints={draft.checkpoints}
                startGrid={draft.startGrid}
                mode={draft.mode}
                heightClass="h-52"
              />
              <div className="flex items-center justify-between rounded-sm border border-line bg-bg2 px-3 py-2 text-xs text-ink-dim">
                <span>
                  Checkpoints <span className="font-mono tabular-nums text-ink">{draft.checkpoints.length}</span>
                  <span className="text-ink-faint"> / mín. {minCheckpointsRequired}</span>
                </span>
                <span>
                  Slots de grid <span className="font-mono tabular-nums text-ink">{draft.startGrid.length}</span>
                </span>
              </div>
              <Button
                variant="primary"
                icon={Save}
                className="w-full"
                disabled={draft.checkpoints.length < minCheckpointsRequired || draft.name.trim().length < minCircuitNameLength}
                onClick={() => sendMtaAction('saveCircuit', { circuit: draft })}
              >
                Salvar circuito oficial
              </Button>
            </div>
          </div>
        </Card>
      ) : (
        <div className="flex items-center gap-3 rounded-md border border-line bg-bg1 p-3 text-xs text-ink-dim">
          <Lock className="h-4 w-4 shrink-0 text-ink-faint" strokeWidth={1.75} />
          <span>
            A criação e edição de circuitos oficiais é restrita à Staff / organizadores autorizados. Abaixo estão todas as
            pistas cadastradas.
          </span>
        </div>
      )}

      <div className="grid grid-cols-1 gap-3 md:grid-cols-2">
        {snapshot.circuits.map((c) => (
          <Card key={c.id}>
            <div className="space-y-3">
              <div className="flex items-start justify-between gap-2">
                <div className="min-w-0">
                  <div className="flex items-baseline gap-2">
                    <span className="font-mono text-2xs tabular-nums text-ink-faint">#{c.id}</span>
                    <h3 className="truncate text-sm font-semibold text-ink">{c.name}</h3>
                  </div>
                  <p className="mt-0.5 text-xs text-ink-dim">{c.description}</p>
                </div>
                {authorized && (
                  <Button
                    size="sm"
                    variant="secondary"
                    icon={Power}
                    onClick={() => sendMtaAction('toggleCircuit', { circuitId: c.id, isActive: !c.isActive })}
                  >
                    <span className={c.isActive ? 'text-ok' : 'text-signal'}>{c.isActive ? 'Ativo' : 'Desativado'}</span>
                  </Button>
                )}
              </div>

              <TrackMapPreview checkpoints={c.checkpoints} startGrid={c.startGrid} mode={c.mode} heightClass="h-36" />

              <div className="flex flex-wrap items-center justify-between gap-2 text-2xs text-ink-dim">
                <span className="font-mono tabular-nums">
                  {c.mode === 'circuit' ? `${c.laps} voltas` : 'Arrancada'} · {c.distanceKm} km · {c.timeLimitSec}s
                </span>
                <span>
                  Entrada <span className="font-mono tabular-nums text-brass">{formatMoney(c.entryFee)}</span>{' '}
                  <Tag>{c.entryCurrency === 'dirty' ? 'Sujo' : 'Limpo'}</Tag>
                </span>
              </div>
            </div>
          </Card>
        ))}
      </div>
    </div>
  );
}
