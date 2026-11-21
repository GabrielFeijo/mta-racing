import type {
  ActionFeedback,
  BuilderDraft,
  RacingSnapshot,
  RunDetailsPayload,
} from '@/types/racing';

declare global {
  interface Window {
    mta?: {
      triggerEvent: (eventName: string, ...args: unknown[]) => void;
    };
    mtaReceiveData?: (payload: MtaIncomingMessage) => void;
  }
}

export type MtaIncomingMessage =
  | { type: 'snapshot'; data: RacingSnapshot }
  | { type: 'runDetails'; data: RunDetailsPayload | null }
  | { type: 'feedback'; data: ActionFeedback }
  | { type: 'builderDraft'; data: BuilderDraft };

type MessageListener = (msg: MtaIncomingMessage) => void;

const listeners = new Set<MessageListener>();
const queuedMessages: MtaIncomingMessage[] = [];

window.mtaReceiveData = (payload: MtaIncomingMessage) => {
  if (!payload || typeof payload !== 'object') return;
  if (listeners.size === 0) {
    queuedMessages.push(payload);
    return;
  }
  listeners.forEach((listener) => listener(payload));
};

export function isInsideMtaCef(): boolean {
  return typeof window.mta?.triggerEvent === 'function';
}

export function subscribeMtaMessages(listener: MessageListener): () => void {
  listeners.add(listener);
  if (queuedMessages.length > 0) {
    const batch = queuedMessages.splice(0, queuedMessages.length);
    batch.forEach((msg) => listener(msg));
  }
  return () => {
    listeners.delete(listener);
  };
}

export function sendMtaAction(action: string, payload: Record<string, unknown> = {}): void {
  const message = { action, ...payload };
  if (isInsideMtaCef()) {
    window.mta!.triggerEvent('mta_racing:cefAction', JSON.stringify(message));
    return;
  }

  handleDevBrowserFallback(action, payload);
}

const DEV_MOCK_SNAPSHOT: RacingSnapshot = {
  config: {
    minPlayers: 1,
    useGlobalMinPlayers: true,
    defaultMinPlayers: 1,
    defaultMaxPlayers: 8,
    minCircuitPlayers: 1,
    maxCircuitPlayers: 16,
    defaultLaps: 1,
    minLaps: 1,
    maxLaps: 10,
    defaultTimeLimitSec: 180,
    minTimeLimitSec: 45,
    maxTimeLimitSec: 900,
    minCheckpointsSprint: 3,
    minCheckpointsCircuit: 4,
    minCircuitNameLength: 3,
    minHealthToJoin: 350,
    blockPoliceFromJoining: true,
    ticketItemId: 372,
    ticketRequiredAmount: 1,
    ticketConsumeOnStart: true,
    ticketPriceClean: 5000,
    defaultEntryCurrency: 'clean',
    defaultPayoutCurrency: 'dirty',
    defaultEntryFee: 10000,
    minEntryFee: 1000,
    maxEntryFee: 2500000,
    minSideBet: 500,
    maxSideBet: 1000000,
    cleanHouseFeePercent: 10,
  },
  profile: {
    charId: 1,
    name: 'Piloto_Preview',
    cleanMoney: 85000,
    dirtyMoney: 32000,
    tickets: 3,
    canBuildCircuits: true,
    isPolice: false,
    activeRunId: null,
    vehicle: {
      model: 603,
      name: 'Nissan GTR',
      eligible: true,
      reason: '',
      health: 960,
      stats: { engine: 96, tires: 100, fuel: 84, health: 960 },
      wear: { engine: 96, brakes: 84, tires: 100 },
    },
  },
  circuits: [
    {
      id: 1,
      name: 'Docas Express (LS Leste)',
      description: 'Arrancada clandestina ligando as Docas ao corredor leste.',
      mode: 'sprint',
      laps: 1,
      timeLimitSec: 180,
      minPlayers: 2,
      maxPlayers: 8,
      entryFee: 10000,
      entryCurrency: 'clean',
      payoutCurrency: 'dirty',
      distanceKm: 3.45,
      creatorCharId: 0,
      creatorName: 'Sistema',
      isActive: true,
      checkpoints: [
        { x: 2702, y: -2004, z: 13 },
        { x: 2714, y: -1937, z: 13 },
        { x: 2427, y: -1932, z: 13 },
        { x: 2413, y: -1744, z: 13 },
        { x: 2371, y: -1305, z: 23 },
        { x: 1864, y: -1004, z: 36 },
        { x: 1645, y: -18, z: 36 },
      ],
      startGrid: [{ x: 2648, y: -2003, z: 13, rot: 270 }],
    },
    {
      id: 2,
      name: 'Circuito Industrial LV',
      description: 'Traçado técnico de alta velocidade com risco térmico elevado.',
      mode: 'circuit',
      laps: 2,
      timeLimitSec: 240,
      minPlayers: 2,
      maxPlayers: 8,
      entryFee: 15000,
      entryCurrency: 'clean',
      payoutCurrency: 'dirty',
      distanceKm: 5.1,
      creatorCharId: 0,
      creatorName: 'Sistema',
      isActive: true,
      checkpoints: [
        { x: 2279, y: 1373, z: 10 },
        { x: 2072, y: 1011, z: 10 },
        { x: 1783, y: 748, z: 12 },
        { x: 2049, y: 833, z: 6 },
        { x: 2285, y: 1120, z: 10 },
      ],
      startGrid: [{ x: 2288, y: 1392, z: 10, rot: 155 }],
    },
  ],
  lobbies: [
    {
      id: 42,
      circuitId: 1,
      circuitName: 'Docas Express (LS Leste)',
      circuitMode: 'sprint',
      laps: 1,
      timeLimitSec: 180,
      remainingSec: 180,
      totalCheckpoints: 7,
      hostCharId: 7,
      hostName: 'Lucas_Drift',
      status: 'lobby',
      entryFee: 10000,
      entryCurrency: 'clean',
      payoutCurrency: 'dirty',
      totalPot: 20000,
      minPlayers: 2,
      maxPlayers: 8,
      policeAlerted: false,
      participants: [
        { charId: 7, name: 'Lucas_Drift', vehicleModel: 603, vehicleName: 'Nissan GTR', state: 'lobby', lap: 1, cp: 1, topSpeedKmh: 0 },
        { charId: 12, name: 'Kaio_Turbo', vehicleModel: 541, vehicleName: 'Ferrari F12', state: 'lobby', lap: 1, cp: 1, topSpeedKmh: 0 },
      ],
      bets: [
        { bettorName: 'Mecanico_Beto', targetCharId: 7, targetName: 'Lucas_Drift', amount: 5000, currency: 'clean' },
      ],
    },
  ],
  liveRuns: [
    {
      id: 41,
      circuitId: 2,
      circuitName: 'Circuito Industrial LV',
      circuitMode: 'circuit',
      laps: 2,
      timeLimitSec: 240,
      remainingSec: 112,
      totalCheckpoints: 5,
      hostCharId: 3,
      hostName: 'Vini_Apex',
      status: 'running',
      entryFee: 15000,
      entryCurrency: 'clean',
      payoutCurrency: 'dirty',
      totalPot: 45000,
      minPlayers: 2,
      maxPlayers: 8,
      policeAlerted: true,
      participants: [
        { charId: 3, name: 'Vini_Apex', vehicleModel: 477, vehicleName: 'Audi R8', state: 'racing', lap: 2, cp: 3, topSpeedKmh: 241.5 },
        { charId: 9, name: 'Rafa_R34', vehicleModel: 562, vehicleName: 'Audi RS5', state: 'racing', lap: 2, cp: 1, topSpeedKmh: 229.8 },
      ],
      bets: [],
    },
  ],
  recentRuns: [
    {
      id: 40,
      circuit_id: 1,
      circuit_name: 'Docas Express (LS Leste)',
      circuit_mode: 'sprint',
      host_name: 'Lucas_Drift',
      status: 'finished',
      entry_fee: 10000,
      entry_currency: 'clean',
      payout_currency: 'dirty',
      total_pot: 30000,
      house_fee: 0,
      police_alerted: 1,
      started_at: '2026-11-20 17:10:00',
      ended_at: '2026-11-20 17:12:14',
      winner_name: 'Lucas_Drift',
      winner_time_ms: 114320,
      participant_count: 3,
    },
  ],
  recentPlacements: [
    {
      id: 101,
      run_id: 40,
      circuit_id: 1,
      circuit_name: 'Docas Express (LS Leste)',
      char_id: 7,
      player_name: 'Lucas_Drift',
      vehicle_model: 603,
      vehicle_name: 'Nissan GTR',
      position: 1,
      status: 'finished',
      finish_time_ms: 114320,
      best_lap_ms: 114320,
      top_speed_kmh: 248.4,
      wear_engine: 42.1,
      wear_brakes: 38.0,
      wear_tires: 49.5,
      prize_won: 18000,
      created_at: '2026-11-20 17:12:14',
    },
    {
      id: 102,
      run_id: 40,
      circuit_id: 1,
      circuit_name: 'Docas Express (LS Leste)',
      char_id: 12,
      player_name: 'Kaio_Turbo',
      vehicle_model: 541,
      vehicle_name: 'Ferrari F12',
      position: 2,
      status: 'finished',
      finish_time_ms: 118905,
      best_lap_ms: 118905,
      top_speed_kmh: 244.1,
      wear_engine: 51.0,
      wear_brakes: 44.2,
      wear_tires: 56.8,
      prize_won: 7500,
      created_at: '2026-11-20 17:12:14',
    },
    {
      id: 103,
      run_id: 40,
      circuit_id: 1,
      circuit_name: 'Docas Express (LS Leste)',
      char_id: 19,
      player_name: 'Igor_Street',
      vehicle_model: 560,
      vehicle_name: 'Mercedes C63',
      position: 0,
      status: 'dnf_exploded',
      finish_time_ms: 0,
      best_lap_ms: 0,
      top_speed_kmh: 218.0,
      wear_engine: 98.5,
      wear_brakes: 71.0,
      wear_tires: 84.0,
      prize_won: 0,
      created_at: '2026-11-20 17:12:14',
    },
  ],
  topRacers: [
    { char_id: 7, player_name: 'Lucas_Drift', total_races: 18, wins: 11, podiums: 15, dnfs: 2, max_speed_kmh: 256.2, total_prize: 195000 },
    { char_id: 12, player_name: 'Kaio_Turbo', total_races: 16, wins: 7, podiums: 12, dnfs: 3, max_speed_kmh: 249.7, total_prize: 142000 },
    { char_id: 3, player_name: 'Vini_Apex', total_races: 14, wins: 5, podiums: 10, dnfs: 1, max_speed_kmh: 247.0, total_prize: 98000 },
  ],
  trackRecords: [
    {
      circuit_id: 1,
      circuit_name: 'Docas Express (LS Leste)',
      circuit_mode: 'sprint',
      char_id: 7,
      player_name: 'Lucas_Drift',
      vehicle_name: 'Nissan GTR',
      finish_time_ms: 114320,
      top_speed_kmh: 248.4,
      achieved_at: '2026-11-20 17:12:14',
    },
    {
      circuit_id: 2,
      circuit_name: 'Circuito Industrial LV',
      circuit_mode: 'circuit',
      char_id: 3,
      player_name: 'Vini_Apex',
      vehicle_name: 'Audi R8',
      finish_time_ms: 168450,
      top_speed_kmh: 241.5,
      achieved_at: '2026-11-20 16:40:00',
    },
  ],
};

function handleDevBrowserFallback(action: string, payload: Record<string, unknown>): void {
  setTimeout(() => {
    if (action === 'refresh') {
      window.mtaReceiveData?.({ type: 'snapshot', data: DEV_MOCK_SNAPSHOT });
    } else if (action === 'requestRunDetails') {
      const runId = Number(payload.runId) || 40;
      const run = DEV_MOCK_SNAPSHOT.recentRuns.find((r) => r.id === runId) || DEV_MOCK_SNAPSHOT.recentRuns[0];
      window.mtaReceiveData?.({
        type: 'runDetails',
        data: {
          run: { ...run, laps: 1, time_limit_sec: 180, distance_km: 3.45 },
          results: DEV_MOCK_SNAPSHOT.recentPlacements,
          bets: [{ bettor_name: 'Mecanico_Beto', target_name: 'Lucas_Drift', amount: 5000, currency: 'clean', payout: 9200, status: 'won' }],
        },
      });
    } else if (action !== 'closePanel') {
      window.mtaReceiveData?.({
        type: 'feedback',
        data: { ok: true, message: `[Modo Preview] Ação "${action}" simulada fora do MTA.` },
      });
    }
  }, 120);
}
