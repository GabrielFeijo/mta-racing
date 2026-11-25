import { useState } from 'react';
import { LogOut, Play } from 'lucide-react';
import type { ActiveRun, PlayerProfile } from '@/types/racing';
import { formatCurrencyShort, formatMoney } from '@/lib/formatters';
import { sendMtaAction } from '@/lib/mta-bridge';
import { Button, Card, Select, Tag } from '@/components/ui';
import { cn } from '@/lib/cn';

interface LobbyCardProps {
  run: ActiveRun;
  profile: PlayerProfile;
  canEnterRace: boolean;
  isPoliceBlocked: boolean;
  minSideBet: number;
  maxSideBet: number;
  allowParticipantBetting: boolean;
}

const currencyLabel = (c: string) => (c === 'dirty' ? 'Sujo (blocos)' : formatCurrencyShort(c));

export function LobbyCard({
  run,
  profile,
  canEnterRace,
  isPoliceBlocked,
  minSideBet,
  maxSideBet,
  allowParticipantBetting,
}: LobbyCardProps) {
  const firstTarget = run.participants[0]?.charId ?? 0;
  const defaultBet = Math.min(maxSideBet, Math.max(minSideBet, 5000));
  const [selectedTarget, setSelectedTarget] = useState<number>(firstTarget);
  const [betAmount, setBetAmount] = useState<string>(String(defaultBet));

  const isJoined = run.participants.some((p) => p.charId === profile.charId);
  const isHost = run.hostCharId === profile.charId;
  const canStart = isHost || profile.canBuildCircuits;
  const hasMinPlayers = run.participants.length >= run.minPlayers;
  const hasRoom = run.participants.length < run.maxPlayers;
  const entryBalance = run.entryCurrency === 'dirty' ? profile.dirtyMoney : profile.cleanMoney;
  const hasJoinBalance = entryBalance >= run.entryFee;
  const canBet = !isPoliceBlocked && (allowParticipantBetting || !isJoined);

  const activeTarget = run.participants.some((p) => p.charId === selectedTarget) ? selectedTarget : firstTarget;

  const handlePlaceBet = () => {
    const amount = Number(betAmount);
    if (!activeTarget || !Number.isFinite(amount) || amount <= 0) return;
    sendMtaAction('placeBet', { runId: run.id, targetCharId: activeTarget, amount });
  };

  return (
    <Card>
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
            {!isJoined && (
              <Button
                variant="primary"
                disabled={!canEnterRace || !hasJoinBalance || !hasRoom}
                title={!hasRoom ? 'Sala lotada' : !hasJoinBalance ? 'Saldo insuficiente para inscrição' : undefined}
                onClick={() => sendMtaAction('joinRun', { runId: run.id })}
              >
                {!hasRoom ? 'Lotada' : 'Inscrever-se'}
              </Button>
            )}
            {canStart && (
              <Button
                variant={!isJoined ? 'secondary' : 'primary'}
                icon={Play}
                disabled={!hasMinPlayers}
                onClick={() => sendMtaAction('startRun', { runId: run.id })}
              >
                Dar largada ({run.participants.length}/{run.minPlayers}+)
              </Button>
            )}
            {isJoined && (
              <Button variant="danger" icon={LogOut} onClick={() => sendMtaAction('leaveRun')}>
                Sair
              </Button>
            )}
          </div>
        </div>

        <div className="grid grid-cols-1 gap-1.5 sm:grid-cols-2">
          {run.participants.map((p, idx) => (
            <div
              key={`${p.charId}-${idx}`}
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
            <span className="text-2xs text-ink-dim">
              {isPoliceBlocked
                ? 'Policiais em serviço não podem apostar'
                : canBet
                  ? `Moeda ${currencyLabel(run.entryCurrency).toLowerCase()}`
                  : 'Pilotos inscritos não apostam nesta sala'}
            </span>
          </div>

          <div className="flex flex-wrap items-center gap-2">
            <Select
              value={activeTarget}
              disabled={!canBet}
              onChange={setSelectedTarget}
              className="min-w-[140px] flex-1"
              options={run.participants.map((p) => ({
                value: p.charId,
                label: `Apostar em ${p.name}`,
              }))}
            />
            <input
              type="number"
              min={minSideBet}
              max={maxSideBet}
              step={500}
              disabled={!canBet}
              placeholder={`Valor (mín. ${minSideBet})`}
              value={betAmount}
              onChange={(e) => setBetAmount(e.target.value)}
              className="h-8 w-28 rounded-sm border border-line bg-bg2 px-2.5 font-mono text-[13px] tabular-nums text-ink outline-none focus:border-line-strong disabled:opacity-40"
            />
            <Button disabled={!canBet} onClick={handlePlaceBet}>
              Apostar
            </Button>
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
}
