import { useEffect, useRef, useState } from 'react';
import { Activity, Compass, Flag, History, RefreshCw, Trophy, X } from 'lucide-react';
import type {
  ActionFeedback,
  BuilderDraft,
  RacingSnapshot,
  RunDetailsPayload,
} from '@/types/racing';
import { formatMoney } from '@/lib/formatters';
import { sendMtaAction, subscribeMtaMessages } from '@/lib/mta-bridge';
import { OverviewTab } from '@/pages/overview-tab';
import { LobbiesTab } from '@/pages/lobbies-tab';
import { LeaderboardsTab } from '@/pages/leaderboards-tab';
import { HistoryTab } from '@/pages/history-tab';
import { TrackStudioTab } from '@/pages/track-studio-tab';
import { RaceDetailsModal } from '@/components/race-details-modal';
import { Chip372Icon } from '@/components/chip-372-icon';
import { Button, Meter, Tabs, Tag, Toast } from '@/components/ui';

type TabKey = 'overview' | 'lobbies' | 'leaderboards' | 'history' | 'studio';

const NAV_TABS: Array<{ key: TabKey; label: string; icon: typeof Activity }> = [
  { key: 'overview', label: 'Visão geral', icon: Activity },
  { key: 'lobbies', label: 'Salas e apostas', icon: Flag },
  { key: 'leaderboards', label: 'Rankings', icon: Trophy },
  { key: 'history', label: 'Histórico', icon: History },
  { key: 'studio', label: 'Track Studio', icon: Compass },
];

export default function App() {
  const [activeTab, setActiveTab] = useState<TabKey>('overview');
  const [snapshot, setSnapshot] = useState<RacingSnapshot | null>(null);
  const [builderDraft, setBuilderDraft] = useState<BuilderDraft | null>(null);
  const [saveSuccessSeq, setSaveSuccessSeq] = useState(0);
  const [selectedRunDetails, setSelectedRunDetails] = useState<RunDetailsPayload | null>(null);
  const [loadingDetails, setLoadingDetails] = useState(false);
  const [feedback, setFeedback] = useState<ActionFeedback | null>(null);

  const pendingDetailsRunIdRef = useRef<number | null>(null);
  const modalOpenRef = useRef(false);
  modalOpenRef.current = loadingDetails || selectedRunDetails !== null;

  useEffect(() => {
    const unsubscribe = subscribeMtaMessages((msg) => {
      if (msg.type === 'snapshot') {
        setSnapshot(msg.data);
      } else if (msg.type === 'liveState') {
        setSnapshot((prev) => (prev ? { ...prev, ...msg.data } : prev));
      } else if (msg.type === 'runDetails') {
        if (pendingDetailsRunIdRef.current === null) return;
        const expectedRunId = pendingDetailsRunIdRef.current;
        pendingDetailsRunIdRef.current = null;
        setLoadingDetails(false);
        if (!msg.data) {
          setSelectedRunDetails(null);
          setFeedback({ ok: false, message: `Não foi possível carregar os detalhes da bateria #${expectedRunId}.` });
          return;
        }
        if (msg.data.run.id !== expectedRunId) return;
        setSelectedRunDetails(msg.data);
      } else if (msg.type === 'feedback') {
        setFeedback(msg.data);
        if (msg.data.ok && msg.data.action === 'saveCircuit') {
          setBuilderDraft(null);
          setSaveSuccessSeq((seq) => seq + 1);
        }
      } else if (msg.type === 'builderDraft') {
        setBuilderDraft(msg.data);
        setActiveTab('studio');
      } else if (msg.type === 'escapePressed') {
        if (document.querySelector('[role="listbox"]')) {
          window.dispatchEvent(new Event('mta:escape'));
          return;
        }
        if (modalOpenRef.current) {
          pendingDetailsRunIdRef.current = null;
          setLoadingDetails(false);
          setSelectedRunDetails(null);
          return;
        }
        sendMtaAction('closePanel');
      }
    });

    sendMtaAction('uiReady');
    return unsubscribe;
  }, []);

  useEffect(() => {
    if (!feedback) return;
    const id = window.setTimeout(() => setFeedback(null), 4000);
    return () => window.clearTimeout(id);
  }, [feedback]);

  const handleOpenRunDetails = (runId: number) => {
    pendingDetailsRunIdRef.current = runId;
    setLoadingDetails(true);
    setSelectedRunDetails(null);
    sendMtaAction('requestRunDetails', { runId });
  };

  if (!snapshot) {
    return (
      <div className="flex h-full w-full items-center justify-center rounded-md border border-line bg-bg0 text-ink-dim">
        <div className="flex items-center gap-2.5 text-[13px]">
          <RefreshCw className="h-4 w-4 animate-spin text-ink-faint" strokeWidth={1.75} />
          Sincronizando dados da corrida…
        </div>
      </div>
    );
  }

  const { profile } = snapshot;
  const live = snapshot.liveRuns.length;

  return (
    <div className="relative flex h-full w-full overflow-hidden rounded-md border border-line-strong bg-bg0 text-ink">
      <aside className="flex w-56 shrink-0 flex-col border-r border-line bg-bg1">
        <div className="flex items-center gap-3 px-4 py-4">
          <Chip372Icon className="h-9 w-9 shrink-0" />
          <div className="min-w-0">
            <h1 className="truncate font-display text-lg font-semibold leading-5 text-ink">Racha</h1>
            <p className="truncate text-2xs text-ink-faint">{profile.name}</p>
          </div>
        </div>

        <div className="flex-1 px-2.5">
          <Tabs
            orientation="vertical"
            items={NAV_TABS.map((t) => ({
              key: t.key,
              label: t.label,
              icon: t.icon,
              badge:
                t.key === 'overview' && live > 0 ? (
                  <Tag tone="signal">{live} ao vivo</Tag>
                ) : t.key === 'lobbies' && snapshot.lobbies.length > 0 ? (
                  <span className="font-mono text-2xs text-ink-faint">{snapshot.lobbies.length}</span>
                ) : undefined,
            }))}
            value={activeTab}
            onChange={setActiveTab}
          />
        </div>

        {profile.vehicle && (
          <div className="space-y-2 border-t border-line px-4 py-3">
            <div className="truncate text-[13px] font-medium text-ink">{profile.vehicle.name}</div>
            <Meter label="Motor" value={profile.vehicle.stats.engine} />
            <Meter label="Pneus" value={profile.vehicle.stats.tires} />
            <Meter label="Comb." value={profile.vehicle.stats.fuel} />
          </div>
        )}
      </aside>

      <div className="flex min-w-0 flex-1 flex-col">
        <header className="flex shrink-0 items-center justify-between gap-4 border-b border-line px-6 py-3">
          <h2 className="text-[15px] font-semibold text-ink">
            {NAV_TABS.find((t) => t.key === activeTab)?.label}
          </h2>

          <div className="flex items-center gap-5">
            <div className="flex items-baseline gap-1.5">
              <span className="text-2xs text-ink-faint">Limpo</span>
              <span className="font-mono text-[13px] tabular-nums text-brass">{formatMoney(profile.cleanMoney)}</span>
            </div>
            <div className="flex items-baseline gap-1.5">
              <span className="text-2xs text-ink-faint">Sujo</span>
              <span className="font-mono text-[13px] tabular-nums text-ink">{formatMoney(profile.dirtyMoney)}</span>
            </div>
            <div className="flex items-center gap-1.5" title="Chips de inscrição">
              <Chip372Icon className="h-5 w-5" />
              <span
                className={`font-mono text-[13px] tabular-nums ${profile.tickets > 0 ? 'text-ink' : 'text-signal'}`}
              >
                ×{profile.tickets}
              </span>
            </div>
            <div className="flex items-center gap-1">
              <Button variant="ghost" size="sm" title="Atualizar" onClick={() => sendMtaAction('refresh')}>
                <RefreshCw className="h-3.5 w-3.5" strokeWidth={1.75} />
              </Button>
              <Button variant="ghost" size="sm" title="Fechar (ESC)" onClick={() => sendMtaAction('closePanel')}>
                <X className="h-4 w-4" strokeWidth={1.75} />
              </Button>
            </div>
          </div>
        </header>

        <main className="flex-1 overflow-y-auto p-6">
          {activeTab === 'overview' && (
            <OverviewTab
              snapshot={snapshot}
              onSelectRun={handleOpenRunDetails}
              onGoToLobbies={() => setActiveTab('lobbies')}
            />
          )}
          {activeTab === 'lobbies' && <LobbiesTab snapshot={snapshot} />}
          {activeTab === 'leaderboards' && <LeaderboardsTab snapshot={snapshot} />}
          {activeTab === 'history' && <HistoryTab snapshot={snapshot} onSelectRun={handleOpenRunDetails} />}
          {activeTab === 'studio' && (
            <TrackStudioTab snapshot={snapshot} externalDraft={builderDraft} saveSuccessSeq={saveSuccessSeq} />
          )}
        </main>
      </div>

      {feedback && <Toast message={feedback.message} ok={feedback.ok} />}

      {(loadingDetails || selectedRunDetails) && (
        <RaceDetailsModal
          details={selectedRunDetails}
          loading={loadingDetails}
          onClose={() => {
            pendingDetailsRunIdRef.current = null;
            setLoadingDetails(false);
            setSelectedRunDetails(null);
          }}
        />
      )}
    </div>
  );
}
