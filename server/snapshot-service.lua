MtaRaceSnapshot = {}

local openPanelPlayers = {}
local historyCache = nil
local historyGeneration = 0
local isLoadingHistory = false
local waitingHistoryCallbacks = {}

local function buildPlayerProfilePayload(player)
    local vehicle = getPedOccupiedVehicle(player)
    local eligibleVeh, vehReason = MtaRaceUtils.isVehicleEligible(vehicle)
    if eligibleVeh and Config.Race.requireDriverSeat and getPedOccupiedVehicleSeat(player) ~= 0 then
        eligibleVeh = false
        vehReason = "Você precisa estar no banco do motorista."
    end
    local stats = MtaRaceUtils.getVehicleRealStats(vehicle)

    return {
        charId = MtaRaceIntegrations.getPlayerCharId(player),
        name = MtaRaceUtils.stripColorCodes(getPlayerName(player)),
        cleanMoney = MtaRaceIntegrations.getBalance(player, "clean"),
        dirtyMoney = MtaRaceIntegrations.getBalance(player, "dirty"),
        tickets = MtaRaceIntegrations.getTicketCount(player),
        canBuildCircuits = MtaRaceIntegrations.isAuthorizedBuilder(player),
        isPolice = MtaRaceIntegrations.isPoliceOnDuty(player),
        activeRunId = tonumber(getElementData(player, "mta_race:activeRunId")) or nil,
        vehicle = isElement(vehicle) and {
            model = getElementModel(vehicle),
            name = MtaRaceIntegrations.getVehicleDisplayName(getElementModel(vehicle)),
            eligible = eligibleVeh,
            reason = vehReason or "",
            health = stats.health,
            stats = stats,
        } or nil,
    }
end

local function buildClientConfigPayload()
    local raceCfg = Config.Race
    local ticketCfg = Config.Ticket
    local curCfg = Config.Currency
    return {
        minPlayers = MtaRaceUtils.getEffectiveMinPlayers(nil),
        useGlobalMinPlayers = raceCfg.useGlobalMinPlayers,
        defaultMinPlayers = raceCfg.defaultMinPlayers,
        defaultMaxPlayers = raceCfg.defaultMaxPlayers,
        minCircuitPlayers = raceCfg.minCircuitPlayers,
        maxCircuitPlayers = raceCfg.maxCircuitPlayers,
        defaultLaps = raceCfg.defaultLaps,
        minLaps = raceCfg.minLaps,
        maxLaps = raceCfg.maxLaps,
        defaultTimeLimitSec = raceCfg.defaultTimeLimitSec,
        minTimeLimitSec = raceCfg.minTimeLimitSec,
        maxTimeLimitSec = raceCfg.maxTimeLimitSec,
        minCheckpointsSprint = raceCfg.minCheckpointsSprint,
        minCheckpointsCircuit = raceCfg.minCheckpointsCircuit,
        minCircuitNameLength = raceCfg.minCircuitNameLength,
        minHealthToJoin = raceCfg.minHealthToJoin,
        requireIntactTiresToJoin = raceCfg.requireIntactTiresToJoin,
        blockPoliceFromJoining = raceCfg.blockPoliceFromJoining,
        ticketItemId = ticketCfg.itemId,
        ticketRequiredAmount = ticketCfg.requiredAmount,
        ticketConsumeOnStart = ticketCfg.consumeOnStart,
        ticketPriceClean = ticketCfg.priceClean,
        defaultEntryCurrency = curCfg.defaultEntryCurrency,
        defaultPayoutCurrency = curCfg.defaultPayoutCurrency,
        defaultEntryFee = curCfg.defaultEntryFee,
        minEntryFee = curCfg.minEntryFee,
        maxEntryFee = curCfg.maxEntryFee,
        minSideBet = curCfg.minSideBet,
        maxSideBet = curCfg.maxSideBet,
        cleanHouseFeePercent = curCfg.cleanHouseFeePercent,
        allowParticipantBetting = curCfg.allowParticipantBetting,
    }
end

local function fetchHistoryData(callback)
    if historyCache then
        callback(historyCache)
        return
    end

    table.insert(waitingHistoryCallbacks, callback)
    if isLoadingHistory then
        return
    end
    isLoadingHistory = true
    local requestGen = historyGeneration

    local dbCfg = Config.Database
    local loaded = {}
    local remaining = 4

    local function onPartReady(key, rows)
        loaded[key] = rows or {}
        remaining = remaining - 1
        if remaining > 0 then
            return
        end

        isLoadingHistory = false
        if requestGen == historyGeneration then
            historyCache = loaded
        end
        local callbacks = waitingHistoryCallbacks
        waitingHistoryCallbacks = {}
        for _, cb in ipairs(callbacks) do
            cb(loaded)
        end
    end

    MtaRaceDB.fetchRecentRuns(dbCfg.recentRunsLimit, function(rows)
        onPartReady("recentRuns", rows)
    end)
    MtaRaceDB.fetchRecentPlacements(dbCfg.recentPlacementsLimit, function(rows)
        onPartReady("recentPlacements", rows)
    end)
    MtaRaceDB.fetchTopRacers(dbCfg.topRacersLimit, function(rows)
        onPartReady("topRacers", rows)
    end)
    MtaRaceDB.fetchTrackRecords(dbCfg.trackRecordsLimit, function(rows)
        onPartReady("trackRecords", rows)
    end)
end

function MtaRaceSnapshot.invalidateHistoryCache()
    historyGeneration = historyGeneration + 1
    historyCache = nil
end

function MtaRaceSnapshot.registerOpenPanel(player)
    if isElement(player) then
        openPanelPlayers[player] = true
    end
end

function MtaRaceSnapshot.unregisterOpenPanel(player)
    openPanelPlayers[player] = nil
end

function MtaRaceSnapshot.sendToPlayer(player)
    if not isElement(player) then
        return
    end

    local lobbies, liveRuns = MtaRaceManager.getPublicActiveState()
    local circuits = MtaRaceIntegrations.isAuthorizedBuilder(player)
        and MtaRaceCircuits.listAllForAdmin()
        or MtaRaceCircuits.listPublic()

    fetchHistoryData(function(history)
        if not isElement(player) then
            return
        end

        triggerClientEvent(player, "mta_racing:receiveSnapshot", player, {
            config = buildClientConfigPayload(),
            profile = buildPlayerProfilePayload(player),
            circuits = circuits,
            lobbies = lobbies,
            liveRuns = liveRuns,
            recentRuns = history.recentRuns,
            recentPlacements = history.recentPlacements,
            topRacers = history.topRacers,
            trackRecords = history.trackRecords,
        })
    end)
end

function MtaRaceSnapshot.sendLiveStateToPlayer(player, lobbies, liveRuns)
    if not isElement(player) then
        return
    end
    if not lobbies or not liveRuns then
        lobbies, liveRuns = MtaRaceManager.getPublicActiveState()
    end
    triggerClientEvent(player, "mta_racing:receiveLiveState", player, {
        profile = buildPlayerProfilePayload(player),
        lobbies = lobbies,
        liveRuns = liveRuns,
    })
end

function MtaRaceSnapshot.broadcastLiveState()
    if next(openPanelPlayers) == nil then
        return
    end
    local lobbies, liveRuns = MtaRaceManager.getPublicActiveState()
    for player in pairs(openPanelPlayers) do
        if isElement(player) then
            MtaRaceSnapshot.sendLiveStateToPlayer(player, lobbies, liveRuns)
        else
            openPanelPlayers[player] = nil
        end
    end
end

function MtaRaceSnapshot.broadcastToOpenPanels()
    for player in pairs(openPanelPlayers) do
        if isElement(player) then
            MtaRaceSnapshot.sendToPlayer(player)
        else
            openPanelPlayers[player] = nil
        end
    end
end
