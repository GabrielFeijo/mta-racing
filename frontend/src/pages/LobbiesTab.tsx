import { useState } from 'react';
import { Play, LogOut, AlertTriangle, Flag } from 'lucide-react';
import type { RacingSnapshot } from '@/types/racing';
import { formatCurrencyShort, formatMoney } from '@/lib/formatters';
import { sendMtaAction } from '@/lib/mtaBridge';
import { TrackMapPreview } from '@/components/TrackMapPreview';
import { Chip372Icon } from '@/components/Chip372Icon';
import { Button, Card, EmptyState, Tag } from '@/components/ui';
import { cn } from '@/lib/cn';

interface LobbiesTabProps {
  snapshot: RacingSnapshot;
}

const FIELD_BASE =
  'h-8 rounded-sm border border-line bg-bg2 px-2.5 text-[13px] text-ink outline-none focus:border-line-strong';
const FIELD = cn(FIELD_BASE, 'w-full');

const currencyLabel = (c: string) => (c === 'dirty' ? 'Sujo (blocos)' : formatCurrencyShort(c));

function Notice({ tone, children }: { tone: 'signal' | 'warn'; children: React.ReactNode }) {
  return (
    <div
      className={cn(
        'flex items-start gap-2 rounded-sm border border-line bg-bg2 p-2.5 text-xs text-ink',
        tone === 'signal' ? 'border-l-2 border-l-signal' : 'border-l-2 border-l-warn',
      )}
    >
      <AlertTriangle
        className={cn('mt-0.5 h-3.5 w-3.5 shrink-0', tone === 'signal' ? 'text-signal' : 'text-warn')}
        strokeWidth={1.75}
      />
      <span>{children}</span>
    </div>
  );
}

export function LobbiesTab({ snapshot }: LobbiesTabProps) {
  const activeCircuits = snapshot.circuits.filter((c) => c.isActive);
  const [selectedCircuitId, setSelectedCircuitId] = useState<number>(activeCircuits[0]?.id ?? 0);
  const [betTargets, setBetTargets] = useState<Record<number, number>>({});
  const [betAmounts, setBetAmounts] = useState<Record<number, string>>({});

  const selectedCircuit =
    activeCircuits.find((c) => c.id === selectedCircuitId) ?? activeCircuits[0] ?? null;

  const { profile, config } = snapshot;
  const minHealth = config?.minHealthToJoin ?? 350;
  const ticketItemId = config?.ticketItemId ?? 372;
  const requiredTickets = config?.ticketRequiredAmount ?? 1;
  const minSideBet = config?.minSideBet ?? 500;
  const maxSideBet = config?.maxSideBet ?? 1000000;
  const blockPolice = config?.blockPoliceFromJoining ?? true;

  const canJoinVehicle = Boolean(profile.vehicle?.eligible) && (profile.vehicle?.health ?? 0) >= minHealth;
  const hasTicket = requiredTickets <= 0 || profile.tickets >= requiredTickets;
  const isInActiveRun = Boolean(profile.activeRunId);
  const isPoliceBlocked = blockPolice && Boolean(profile.isPolice);
  const canEnterRace = hasTicket && canJoinVehicle && !isInActiveRun && !isPoliceBlocked;

  const handlePlaceBet = (runId: number, defaultTargetId: number) => {
    const targetCharId = betTargets[runId] ?? defaultTargetId;
    const amount = Number(betAmounts[runId] ?? 5000);
    if (!targetCharId || !Number.isFinite(amount) || amount <= 0) return;
    sendMtaAction('placeBet', { runId, targetCharId, amount });
  };

  return (
    <div className="grid grid-cols-1 gap-4 xl:grid-cols-12">
      <Card
        title="Abrir nova bateria"
        className="self-start xl:col-span-5"
        action={
          <span className="flex items-center gap-1.5 font-mono text-2xs tabular-nums text-ink-dim">
            <Chip372Icon className="h-4 w-4" /> {profile.tickets}x chip #{ticketItemId}
          </span>
        }
      >
        <div className="space-y-3">
          {isPoliceBlocked && (
            <Notice tone="signal">Você está em serviço policial e não pode abrir ou participar de rachas ilegais.</Notice>
          )}

          {!hasTicket && (
            <Notice tone="warn">
              Exige {requiredTickets}x chip de racha clandestino (item {ticketItemId}). Adquira com o contato clandestino
              nas Docas de LS.
            </Notice>
          )}

          {!canJoinVehicle && (
            <Notice tone="signal">
              {profile.vehicle
                ? profile.vehicle.reason || 'Veículo com saúde crítica para correr.'
                : 'Entre como motorista em um carro ou moto elegível para abrir ou entrar em corridas.'}
            </Notice>
          )}

          <div>
            <label className="mb-1 block text-2xs text-ink-dim">Circuito</label>
            <select
              value={selectedCircuit?.id ?? ''}
              onChange={(e) => setSelectedCircuitId(Number(e.target.value))}
              className={FIELD}
            >
              {activeCircuits.map((c) => (
                <option key={c.id} value={c.id}>
                  {c.name} ({c.mode === 'circuit' ? `${c.laps}V` : 'Arrancada'} • {formatMoney(c.entryFee)})
                </option>
              ))}
            </select>
          </div>

          {selectedCircuit ? (
            <div className="space-y-3">
              <TrackMapPreview
                checkpoints={selectedCircuit.checkpoints}
                startGrid={selectedCircuit.startGrid}
                mode={selectedCircuit.mode}
              />

              <p className="text-xs text-ink-dim">{selectedCircuit.description || 'Circuito clandestino ativo.'}</p>

              <div className="grid grid-cols-2 gap-2">
                <div className="rounded-sm border border-line bg-bg2 p-2.5">
                  <div className="text-2xs text-ink-faint">Entrada</div>
                  <div className="mt-0.5 font-mono text-[13px] tabular-nums text-brass">
                    {formatMoney(selectedCircuit.entryFee)}
                  </div>
                  <div className="text-2xs text-ink-dim">{currencyLabel(selectedCircuit.entryCurrency)}</div>
                </div>
                <div className="rounded-sm border border-line bg-bg2 p-2.5">
                  <div className="text-2xs text-ink-faint">Bateria</div>
                  <div className="mt-0.5 font-mono text-[13px] tabular-nums text-ink">
                    {selectedCircuit.timeLimitSec}s · {selectedCircuit.distanceKm} km
                  </div>
                  <div className="text-2xs text-ink-dim">Paga {currencyLabel(selectedCircuit.payoutCurrency).toLowerCase()}</div>
                </div>
              </div>

              <Button
                variant="primary"
                icon={Flag}
                className="w-full"
                disabled={!canEnterRace}
                onClick={() => sendMtaAction('createRun', { circuitId: selectedCircuit.id })}
              >
                {isInActiveRun ? `Já inscrito na sala #${profile.activeRunId}` : 'Abrir sala e reservar grid'}
              </Button>
            </div>
          ) : (
            <EmptyState title="Nenhum circuito ativo" />
          )}
        </div>
      </Card>

      <div className="space-y-3 xl:col-span-7">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <h2 className="text-[13px] font-semibold text-ink">Salas abertas ({snapshot.lobbies.length})</h2>
          <span className="text-2xs text-ink-dim">
            {config?.ticketConsumeOnStart === false
              ? 'Inscrição controlada pela config'
              : `Chip #${ticketItemId} consumido apenas na largada`}
          </span>
        </div>

        {snapshot.lobbies.length === 0 ? (
          <Card flush>
            <EmptyState
              title="Nenhuma sala em formação"
              hint="Selecione um circuito ao lado para abrir o grid."
            />
          </Card>
        ) : (
          snapshot.lobbies.map((run) => {
            const isJoined = run.participants.some((p) => p.charId === profile.charId);
            const isHost = run.hostCharId === profile.charId;
            const firstTarget = run.participants[0]?.charId ?? 0;

            return (
              <Card key={run.id}>
                <div className="space-y-3">
                  <div className="flex flex-wrap items-start justify-between gap-3">
                    <div className="min-w-0">
                      <div className="flex items-baseline gap-2 text-2xs text-ink-dim">
                        <span className="font-mono tabular-nums text-ink-faint">#{run.id}</span>
                        <span>Host {run.hostName}</span>
                      </div>
                      <h3 className="mt-0.5 text-base font-semibold text-ink">{run.circuitName}</h3>
                      <div className="mt-1 flex flex-wrap items-center gap-x-4 gap-y-1 text-xs text-ink-dim">
                        <span>
                          Entrada <span className="font-mono tabular-nums text-ink">{formatMoney(run.entryFee)}</span> (
                          {currencyLabel(run.entryCurrency).toLowerCase()})
                        </span>
                        <span>
                          Pote <span className="font-mono tabular-nums text-brass">{formatMoney(run.totalPot)}</span>
                        </span>
                        <span>
                          Vagas{' '}
                          <span className="font-mono tabular-nums text-ink">
                            {run.participants.length}/{run.maxPlayers}
                          </span>
                        </span>
                      </div>
                    </div>

                    <div className="flex items-center gap-2">
                      {!isJoined ? (
                        <Button variant="primary" disabled={!canEnterRace} onClick={() => sendMtaAction('joinRun', { runId: run.id })}>
                          Inscrever-se
                        </Button>
                      ) : (
                        <>
                          {isHost && (
                            <Button variant="primary" icon={Play} onClick={() => sendMtaAction('startRun', { runId: run.id })}>
                              Dar largada ({run.participants.length}/{run.minPlayers}+)
                            </Button>
                          )}
                          <Button variant="danger" icon={LogOut} onClick={() => sendMtaAction('leaveRun')}>
                            Sair
                          </Button>
                        </>
                      )}
                    </div>
                  </div>

                  <div className="grid grid-cols-1 gap-1.5 sm:grid-cols-2">
                    {run.participants.map((p, idx) => (
                      <div
                        key={p.charId}
                        className={cn(
                          'flex items-center justify-between rounded-sm border px-2.5 py-1.5 text-xs',
                          p.charId === profile.charId ? 'border-line-strong bg-bg3' : 'border-line bg-bg2',
                        )}
                      >
                        <div className="flex items-center gap-2">
                          <span className="font-mono tabular-nums text-brass">P{idx + 1}</span>
                          <span className="font-medium text-ink">{p.name}</span>
                        </div>
                        <span className="text-2xs text-ink-dim">{p.vehicleName}</span>
                      </div>
                    ))}
                  </div>

                  <div className="border-t border-line pt-3">
                    <div className="mb-2 flex items-center justify-between text-xs">
                      <span className="font-medium text-ink">Apostas paralelas ({run.bets.length})</span>
                      <span className="text-2xs text-ink-dim">Moeda {currencyLabel(run.entryCurrency).toLowerCase()}</span>
                    </div>

                    <div className="flex flex-wrap items-center gap-2">
                      <select
                        value={betTargets[run.id] ?? firstTarget}
                        onChange={(e) => setBetTargets({ ...betTargets, [run.id]: Number(e.target.value) })}
                        className={cn(FIELD_BASE, 'min-w-[140px] flex-1')}
                      >
                        {run.participants.map((p) => (
                          <option key={p.charId} value={p.charId}>
                            Apostar em {p.name}
                          </option>
                        ))}
                      </select>
                      <input
                        type="number"
                        min={minSideBet}
                        max={maxSideBet}
                        step={500}
                        placeholder="Valor (ex: 5000)"
                        value={betAmounts[run.id] ?? '5000'}
                        onChange={(e) => setBetAmounts({ ...betAmounts, [run.id]: e.target.value })}
                        className={cn(FIELD_BASE, 'w-28 font-mono tabular-nums')}
                      />
                      <Button onClick={() => handlePlaceBet(run.id, firstTarget)}>Apostar</Button>
                    </div>

                    {run.bets.length > 0 && (
                      <div className="mt-2 flex flex-wrap gap-1.5">
                        {run.bets.map((b, i) => (
                          <Tag key={i}>
                            {b.bettorName} → {b.targetName}{' '}
                            <span className="font-mono tabular-nums text-brass">({formatMoney(b.amount)})</span>
                          </Tag>
                        ))}
                      </div>
                    )}
                  </div>
                </div>
              </Card>
            );
          })
        )}
      </div>
    </div>
  );
}
