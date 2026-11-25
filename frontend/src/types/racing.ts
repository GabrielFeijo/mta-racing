export type CurrencyType = 'clean' | 'dirty';
export type CircuitMode = 'sprint' | 'circuit';
type RunStatus = 'lobby' | 'countdown' | 'running' | 'finished' | 'cancelled';
export type ResultStatus = 'finished' | 'dnf_timeout' | 'dnf_exploded' | 'dnf_abandoned' | 'dnf_arrested';

export interface CheckpointPoint {
  x: number;
  y: number;
  z: number;
  radius?: number;
}

export interface GridPoint {
  x: number;
  y: number;
  z: number;
  rot?: number;
}

export interface Circuit {
  id: number;
  name: string;
  description: string;
  mode: CircuitMode;
  laps: number;
  timeLimitSec: number;
  minPlayers: number;
  maxPlayers: number;
  entryFee: number;
  entryCurrency: CurrencyType;
  payoutCurrency: CurrencyType;
  checkpoints: CheckpointPoint[];
  startGrid: GridPoint[];
  distanceKm: number;
  creatorCharId: number;
  creatorName: string;
  isActive: boolean;
}

interface VehicleStats {
  engine: number;
  tires: number;
  fuel: number;
  health?: number;
}

interface PlayerVehicleSummary {
  model: number;
  name: string;
  eligible: boolean;
  reason: string;
  health: number;
  stats: VehicleStats;
}

export interface PlayerProfile {
  charId: number;
  name: string;
  cleanMoney: number;
  dirtyMoney: number;
  tickets: number;
  canBuildCircuits: boolean;
  isPolice: boolean;
  activeRunId?: number | null;
  vehicle?: PlayerVehicleSummary | null;
}

interface ActiveParticipant {
  charId: number;
  name: string;
  vehicleModel: number;
  vehicleName: string;
  state: string;
  lap: number;
  cp: number;
  topSpeedKmh: number;
}

interface ActiveBetSummary {
  bettorName: string;
  targetCharId: number;
  targetName: string;
  amount: number;
  currency: CurrencyType;
}

export interface ActiveRun {
  id: number;
  circuitId: number;
  circuitName: string;
  circuitMode: CircuitMode;
  laps: number;
  timeLimitSec: number;
  remainingSec: number;
  totalCheckpoints: number;
  hostCharId: number;
  hostName: string;
  status: RunStatus;
  entryFee: number;
  entryCurrency: CurrencyType;
  payoutCurrency: CurrencyType;
  totalPot: number;
  minPlayers: number;
  maxPlayers: number;
  policeAlerted: boolean;
  participants: ActiveParticipant[];
  bets: ActiveBetSummary[];
}

interface RecentRunRow {
  id: number;
  circuit_id: number;
  circuit_name: string;
  circuit_mode: CircuitMode;
  host_name: string;
  status: RunStatus;
  entry_fee: number;
  entry_currency: CurrencyType;
  payout_currency: CurrencyType;
  total_pot: number;
  house_fee: number;
  police_alerted: number;
  started_at: string | null;
  ended_at: string | null;
  winner_name: string | null;
  winner_time_ms: number | null;
  participant_count: number;
}

interface RecentPlacementRow {
  id: number;
  run_id: number;
  circuit_id: number;
  circuit_name: string;
  char_id: number;
  player_name: string;
  vehicle_model: number;
  vehicle_name: string;
  position: number;
  status: ResultStatus;
  finish_time_ms: number;
  best_lap_ms: number;
  top_speed_kmh: number;
  wear_engine: number;
  wear_brakes: number;
  wear_tires: number;
  prize_won: number;
  created_at: string;
}

export interface TopRacerRow {
  char_id: number;
  player_name: string;
  total_races: number;
  wins: number;
  podiums: number;
  dnfs: number;
  max_speed_kmh: number;
  total_prize: number;
}

interface TrackRecordRow {
  circuit_id: number;
  circuit_name: string;
  circuit_mode: CircuitMode;
  char_id: number;
  player_name: string;
  vehicle_name: string;
  finish_time_ms: number;
  top_speed_kmh: number;
  achieved_at: string;
}

interface RunDetailsResult {
  char_id: number;
  player_name: string;
  vehicle_model: number;
  vehicle_name: string;
  position: number;
  status: ResultStatus;
  finish_time_ms: number;
  best_lap_ms: number;
  top_speed_kmh: number;
  wear_engine: number;
  wear_brakes: number;
  wear_tires: number;
  prize_won: number;
}

interface RunDetailsBet {
  bettor_name: string;
  target_name: string;
  amount: number;
  currency: CurrencyType;
  payout: number;
  status: 'pending' | 'won' | 'lost' | 'refunded';
}

export interface RunDetailsPayload {
  run: RecentRunRow & {
    laps: number;
    time_limit_sec: number;
    distance_km: number;
  };
  results: RunDetailsResult[];
  bets: RunDetailsBet[];
}

export interface BuilderDraft {
  name: string;
  description: string;
  mode: CircuitMode;
  laps: number;
  timeLimitSec: number;
  minPlayers?: number;
  maxPlayers?: number;
  entryFee: number;
  entryCurrency: CurrencyType;
  payoutCurrency: CurrencyType;
  checkpoints: CheckpointPoint[];
  startGrid: GridPoint[];
}

export interface RacingClientConfig {
  minPlayers: number;
  useGlobalMinPlayers: boolean;
  defaultMinPlayers: number;
  defaultMaxPlayers: number;
  minCircuitPlayers: number;
  maxCircuitPlayers: number;
  defaultLaps: number;
  minLaps: number;
  maxLaps: number;
  defaultTimeLimitSec: number;
  minTimeLimitSec: number;
  maxTimeLimitSec: number;
  minCheckpointsSprint: number;
  minCheckpointsCircuit: number;
  minCircuitNameLength: number;
  minHealthToJoin: number;
  requireIntactTiresToJoin: boolean;
  blockPoliceFromJoining: boolean;
  ticketItemId: number;
  ticketRequiredAmount: number;
  ticketConsumeOnStart: boolean;
  ticketPriceClean: number;
  defaultEntryCurrency: CurrencyType;
  defaultPayoutCurrency: CurrencyType;
  defaultEntryFee: number;
  minEntryFee: number;
  maxEntryFee: number;
  minSideBet: number;
  maxSideBet: number;
  cleanHouseFeePercent: number;
  allowParticipantBetting: boolean;
}

export interface RacingSnapshot {
  config?: Partial<RacingClientConfig>;
  profile: PlayerProfile;
  circuits: Circuit[];
  lobbies: ActiveRun[];
  liveRuns: ActiveRun[];
  recentRuns: RecentRunRow[];
  recentPlacements: RecentPlacementRow[];
  topRacers: TopRacerRow[];
  trackRecords: TrackRecordRow[];
}

export interface LiveStatePatch {
  profile: PlayerProfile;
  lobbies: ActiveRun[];
  liveRuns: ActiveRun[];
}

export interface ActionFeedback {
  ok: boolean;
  message: string;
  action?: string;
}
