import { useState } from 'react';
import { Flag } from 'lucide-react';
import type { RacingSnapshot } from '@/types/racing';
import { formatCurrencyShort, formatMoney } from '@/lib/formatters';
import { sendMtaAction } from '@/lib/mta-bridge';
import { TrackMapPreview } from '@/components/track-map-preview';
import { Chip372Icon } from '@/components/chip-372-icon';
import { NoticeBanner } from '@/components/notice-banner';
import { LobbyCard } from '@/components/lobby-card';
import { Button, Card, EmptyState, Select } from '@/components/ui';

interface LobbiesTabProps {
  snapshot: RacingSnapshot;
}

const currencyLabel = (c: string) => (c === 'dirty' ? 'Sujo (blocos)' : formatCurrencyShort(c));

export function LobbiesTab({ snapshot }: LobbiesTabProps) {
  const activeCircuits = snapshot.circuits.filter((c) => c.isActive);
  const [selectedCircuitId, setSelectedCircuitId] = useState<number>(activeCircuits[0]?.id ?? 0);

  const selectedCircuit =
    activeCircuits.find((c) => c.id === selectedCircuitId) ?? activeCircuits[0] ?? null;

  const { profile, config } = snapshot;
  const minHealth = config?.minHealthToJoin ?? 350;
  const ticketItemId = config?.ticketItemId ?? 372;
  const requiredTickets = config?.ticketRequiredAmount ?? 1;
  const minSideBet = config?.minSideBet ?? 500;
  const maxSideBet = config?.maxSideBet ?? 1000000;
  const blockPolice = config?.blockPoliceFromJoining ?? true;
  const requireIntactTires = config?.requireIntactTiresToJoin ?? true;
  const allowParticipantBetting = config?.allowParticipantBetting ?? false;

  const hasIntactTires = !requireIntactTires || (profile.vehicle?.stats.tires ?? 100) >= 100;
  const hasMinHealth = (profile.vehicle?.health ?? 0) >= minHealth;
  const canJoinVehicle = Boolean(profile.vehicle?.eligible) && hasMinHealth && hasIntactTires;
  const hasTicket = requiredTickets <= 0 || profile.tickets >= requiredTickets;
  const isInActiveRun = Boolean(profile.activeRunId);
  const isPoliceBlocked = blockPolice && Boolean(profile.isPolice);
  const canEnterRace = hasTicket && canJoinVehicle && !isInActiveRun && !isPoliceBlocked;

  const selectedCurrencyBalance = selectedCircuit
    ? (selectedCircuit.entryCurrency === 'dirty' ? profile.dirtyMoney : profile.cleanMoney)
    : 0;
  const hasCreateBalance = !selectedCircuit || selectedCurrencyBalance >= selectedCircuit.entryFee;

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
            <NoticeBanner tone="signal">
              Você está em serviço policial e não pode abrir ou participar de rachas ilegais.
            </NoticeBanner>
          )}

          {!hasTicket && (
            <NoticeBanner tone="warn">
              Exige {requiredTickets}x chip de racha clandestino (item {ticketItemId}). Adquira com o contato clandestino
              nas Docas de LS.
            </NoticeBanner>
          )}

          {!canJoinVehicle && (
            <NoticeBanner tone="signal">
              {profile.vehicle
                ? (!profile.vehicle.eligible
                    ? profile.vehicle.reason
                    : !hasMinHealth
                      ? 'Motor muito danificado! Procure um mecânico antes de correr.'
                      : 'Seu veículo está com pneu furado.')
                : 'Entre como motorista em um carro ou moto elegível para abrir ou entrar em corridas.'}
            </NoticeBanner>
          )}

          {selectedCircuit && !hasCreateBalance && (
            <NoticeBanner tone="warn">
              Saldo insuficiente em {currencyLabel(selectedCircuit.entryCurrency).toLowerCase()} (necessário{' '}
              {formatMoney(selectedCircuit.entryFee)}).
            </NoticeBanner>
          )}

          <div>
            <label className="mb-1 block text-2xs text-ink-dim">Circuito</label>
            <Select
              value={selectedCircuit?.id ?? ''}
              onChange={setSelectedCircuitId}
              placeholder="Nenhum circuito ativo"
              className="w-full"
              options={activeCircuits.map((c) => ({
                value: c.id,
                label: `${c.name} (${c.mode === 'circuit' ? `${c.laps}V` : 'Arrancada'} • ${formatMoney(c.entryFee)})`,
              }))}
            />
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
                disabled={!canEnterRace || !hasCreateBalance}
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
          snapshot.lobbies.map((run) => (
            <LobbyCard
              key={run.id}
              run={run}
              profile={profile}
              canEnterRace={canEnterRace}
              isPoliceBlocked={isPoliceBlocked}
              minSideBet={minSideBet}
              maxSideBet={maxSideBet}
              allowParticipantBetting={allowParticipantBetting}
            />
          ))
        )}
      </div>
    </div>
  );
}
