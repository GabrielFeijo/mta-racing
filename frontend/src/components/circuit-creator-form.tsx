import { useEffect, useState } from 'react';
import type { ReactNode } from 'react';
import { Plus, Save } from 'lucide-react';
import type { BuilderDraft, CircuitMode, CurrencyType, RacingClientConfig } from '@/types/racing';
import { sendMtaAction } from '@/lib/mta-bridge';
import { TrackMapPreview } from '@/components/track-map-preview';
import { Button, Card, Select } from '@/components/ui';
import { cn } from '@/lib/cn';

interface CircuitCreatorFormProps {
  config?: Partial<RacingClientConfig>;
  externalDraft: BuilderDraft | null;
  resetSignal: number;
}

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

function buildInitialDraft(cfg?: Partial<RacingClientConfig>): BuilderDraft {
  return {
    name: '',
    description: '',
    mode: 'sprint',
    laps: cfg?.defaultLaps ?? 1,
    timeLimitSec: cfg?.defaultTimeLimitSec ?? 180,
    minPlayers: cfg?.defaultMinPlayers ?? 2,
    maxPlayers: cfg?.defaultMaxPlayers ?? 8,
    entryFee: cfg?.defaultEntryFee ?? 10000,
    entryCurrency: cfg?.defaultEntryCurrency ?? 'clean',
    payoutCurrency: cfg?.defaultPayoutCurrency ?? 'dirty',
    checkpoints: [],
    startGrid: [],
  };
}

export function CircuitCreatorForm({ config, externalDraft, resetSignal }: CircuitCreatorFormProps) {
  const [draft, setDraft] = useState<BuilderDraft>(() => externalDraft ?? buildInitialDraft(config));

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

  useEffect(() => {
    if (resetSignal > 0) {
      setDraft(buildInitialDraft(config));
    }
  }, [resetSignal, config]);

  const minLaps = config?.minLaps ?? 1;
  const maxLaps = config?.maxLaps ?? 10;
  const minTimeLimitSec = config?.minTimeLimitSec ?? 45;
  const maxTimeLimitSec = config?.maxTimeLimitSec ?? 900;
  const minCircuitPlayers = config?.minCircuitPlayers ?? 1;
  const maxCircuitPlayers = config?.maxCircuitPlayers ?? 16;
  const minEntryFee = config?.minEntryFee ?? 1000;
  const maxEntryFee = config?.maxEntryFee ?? 2500000;
  const minCircuitNameLength = config?.minCircuitNameLength ?? 3;
  const minCheckpointsRequired =
    draft.mode === 'circuit' ? (config?.minCheckpointsCircuit ?? 4) : (config?.minCheckpointsSprint ?? 3);
  const houseFeePercent = config?.cleanHouseFeePercent ?? 10;

  return (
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
                value={draft.minPlayers ?? (config?.defaultMinPlayers ?? 2)}
                onChange={(e) => setDraft({ ...draft, minPlayers: Number(e.target.value) })}
                className={NUM}
              />
            </Field>
            <Field label="Máx. pilotos">
              <input
                type="number"
                min={minCircuitPlayers}
                max={maxCircuitPlayers}
                value={draft.maxPlayers ?? (config?.defaultMaxPlayers ?? 8)}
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
  );
}
