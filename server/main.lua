local function buildPlayerProfilePayload(player)
    local vehicle = getPedOccupiedVehicle(player)
    local eligibleVeh, vehReason = MtaRaceUtils.isVehicleEligible(vehicle)
    if eligibleVeh and Config.Race.requireDriverSeat and getPedOccupiedVehicleSeat(player) ~= 0 then
        eligibleVeh = false
        vehReason = "Você precisa estar no banco do motorista."
    end
    local stats = MtaRaceUtils.getVehicleRealStats(vehicle)

    return {
        charId = tonumber(getElementData(player, "char:id")) or 0,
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
            wear = { engine = stats.engine, brakes = stats.fuel, tires = stats.tires },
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
    }
end

local function sendSnapshotToPlayer(player)
    if not isElement(player) then
        return
    end

    local dbCfg = Config.Database
    local lobbies, liveRuns = MtaRaceManager.getPublicActiveState()
    local circuits = MtaRaceIntegrations.isAuthorizedBuilder(player)
        and MtaRaceCircuits.listAllForAdmin()
        or MtaRaceCircuits.listPublic()

    MtaRaceDB.fetchRecentRuns(dbCfg.recentRunsLimit, function(recentRuns)
        MtaRaceDB.fetchRecentPlacements(dbCfg.recentPlacementsLimit, function(recentPlacements)
            MtaRaceDB.fetchTopRacers(dbCfg.topRacersLimit, function(topRacers)
                MtaRaceDB.fetchTrackRecords(dbCfg.trackRecordsLimit, function(trackRecords)
                    if not isElement(player) then
                        return
                    end
                    triggerClientEvent(player, "mta_racing:receiveSnapshot", player, {
                        config = buildClientConfigPayload(),
                        profile = buildPlayerProfilePayload(player),
                        circuits = circuits,
                        lobbies = lobbies,
                        liveRuns = liveRuns,
                        recentRuns = recentRuns,
                        recentPlacements = recentPlacements,
                        topRacers = topRacers,
                        trackRecords = trackRecords,
                    })
                end)
            end)
        end)
    end)
end

local openPanelPlayers = {}

local function broadcastSnapshotToOpenPanels()
    for player in pairs(openPanelPlayers) do
        if isElement(player) then
            sendSnapshotToPlayer(player)
        else
            openPanelPlayers[player] = nil
        end
    end
end

local function handlePanelKeyToggle(target)
    if isElement(target) and getElementData(target, "loggedin") then
        triggerClientEvent(target, "mta_racing:togglePanel", target)
    end
end

local function bindPlayerPanelKey(player)
    if isElement(player) then
        bindKey(player, MtaRaceConfig.Keys.panel, "down", handlePanelKeyToggle)
    end
end

addEventHandler("onResourceStart", resourceRoot, function()
    if not MtaRaceDB.init() then
        outputDebugString("[mta_racing] Abortando inicialização por falha de banco de dados.", 1)
        return
    end

    MtaRaceDB.exec("UPDATE mta_race_runs SET status = 'cancelled', ended_at = NOW() WHERE status IN ('lobby', 'countdown', 'running')")

    MtaRaceCircuits.loadAll(function()
        outputDebugString("[mta_racing] Circuitos carregados com sucesso.")
    end)

    MtaRaceVendor.init()
    MtaRaceManager.onStateChanged(broadcastSnapshotToOpenPanels)

    for _, player in ipairs(getElementsByType("player")) do
        bindPlayerPanelKey(player)
    end
end)

addEventHandler("onResourceStop", resourceRoot, function()
    for _, player in ipairs(getElementsByType("player")) do
        unbindKey(player, MtaRaceConfig.Keys.panel, "down", handlePanelKeyToggle)
    end
    MtaRaceManager.shutdownAll()
    MtaRaceVendor.destroy()
end)

addEventHandler("onPlayerJoin", root, function()
    bindPlayerPanelKey(source)
end)

addEventHandler("onPlayerQuit", root, function()
    openPanelPlayers[source] = nil
end)

addCommandHandler(MtaRaceConfig.Commands.panel, function(player)
    if not getElementData(player, "loggedin") then
        return
    end
    triggerClientEvent(player, "mta_racing:togglePanel", player)
end)

addCommandHandler(MtaRaceConfig.Commands.builder, function(player)
    if not MtaRaceIntegrations.isAuthorizedBuilder(player) then
        MtaRaceIntegrations.notify(player, "Apenas Staff ou pessoas autorizadas podem criar circuitos.", "error")
        return
    end
    triggerClientEvent(player, "mta_racing:startBuilderMode", player)
end)

addEvent("mta_racing:requestSnapshot", true)
addEventHandler("mta_racing:requestSnapshot", root, function()
    if isElement(client) then
        openPanelPlayers[client] = true
        sendSnapshotToPlayer(client)
    end
end)

addEvent("mta_racing:panelClosed", true)
addEventHandler("mta_racing:panelClosed", root, function()
    if isElement(client) then
        openPanelPlayers[client] = nil
    end
end)

addEvent("mta_racing:requestRunDetails", true)
addEventHandler("mta_racing:requestRunDetails", root, function(runId)
    local requester = client
    if not isElement(requester) then
        return
    end
    MtaRaceDB.fetchRunDetails(runId, function(details)
        if isElement(requester) then
            triggerClientEvent(requester, "mta_racing:receiveRunDetails", requester, details)
        end
    end)
end)

addEvent("mta_racing:createRun", true)
addEventHandler("mta_racing:createRun", root, function(circuitId)
    local requester = client
    if not isElement(requester) then
        return
    end
    MtaRaceManager.createRun(requester, circuitId, function(ok, res)
        if not isElement(requester) then
            return
        end
        local msg = ok and ("Sala #" .. res.id .. " criada! Aguarde pilotos ou dê a largada.") or tostring(res)
        MtaRaceIntegrations.notify(requester, msg, ok and "success" or "error")
        triggerClientEvent(requester, "mta_racing:actionFeedback", requester, { ok = ok, message = msg })
    end)
end)

addEvent("mta_racing:joinRun", true)
addEventHandler("mta_racing:joinRun", root, function(runId)
    if not isElement(client) then
        return
    end
    local ok, res = MtaRaceManager.joinRun(client, runId)
    local msg = ok and ("Você entrou na sala #" .. res.id .. "!") or tostring(res)
    MtaRaceIntegrations.notify(client, msg, ok and "success" or "error")
    triggerClientEvent(client, "mta_racing:actionFeedback", client, { ok = ok, message = msg })
end)

addEvent("mta_racing:leaveRun", true)
addEventHandler("mta_racing:leaveRun", root, function()
    if not isElement(client) then
        return
    end
    local ok, err = MtaRaceManager.leaveRun(client)
    local msg = ok and "Você saiu da corrida." or tostring(err)
    MtaRaceIntegrations.notify(client, msg, ok and "info" or "error")
    triggerClientEvent(client, "mta_racing:actionFeedback", client, { ok = ok, message = msg })
end)

addEvent("mta_racing:startRun", true)
addEventHandler("mta_racing:startRun", root, function(runId)
    if not isElement(client) then
        return
    end
    local ok, err = MtaRaceManager.startRun(client, runId)
    local msg = ok and "Largada autorizada! Contagem regressiva iniciada." or tostring(err)
    MtaRaceIntegrations.notify(client, msg, ok and "success" or "error")
    triggerClientEvent(client, "mta_racing:actionFeedback", client, { ok = ok, message = msg })
end)

addEvent("mta_racing:placeBet", true)
addEventHandler("mta_racing:placeBet", root, function(runId, targetCharId, amount)
    if not isElement(client) then
        return
    end
    local ok, res = MtaRaceManager.placeSideBet(client, runId, targetCharId, amount)
    local msg = ok and ("Aposta registrada em " .. res.targetName .. "!") or tostring(res)
    MtaRaceIntegrations.notify(client, msg, ok and "success" or "error")
    triggerClientEvent(client, "mta_racing:actionFeedback", client, { ok = ok, message = msg })
end)

addEvent("mta_racing:saveCircuit", true)
addEventHandler("mta_racing:saveCircuit", root, function(payload)
    local requester = client
    if not isElement(requester) then
        return
    end
    MtaRaceCircuits.createCircuit(requester, payload, function(ok, res)
        if not isElement(requester) then
            return
        end
        local msg = ok and ("Circuito '" .. res.name .. "' salvo com sucesso!") or tostring(res)
        MtaRaceIntegrations.notify(requester, msg, ok and "success" or "error")
        triggerClientEvent(requester, "mta_racing:actionFeedback", requester, { ok = ok, message = msg })
        if ok then
            broadcastSnapshotToOpenPanels()
        end
    end)
end)

addEvent("mta_racing:toggleCircuit", true)
addEventHandler("mta_racing:toggleCircuit", root, function(circuitId, isActive)
    if not isElement(client) then
        return
    end
    local ok, res = MtaRaceCircuits.toggleActive(client, circuitId, isActive)
    local msg = ok and ("Status do circuito atualizado.") or tostring(res)
    MtaRaceIntegrations.notify(client, msg, ok and "success" or "error")
    triggerClientEvent(client, "mta_racing:actionFeedback", client, { ok = ok, message = msg })
    if ok then
        broadcastSnapshotToOpenPanels()
    end
end)

function getPublicRaceSnapshot()
    local lobbies, liveRuns = MtaRaceManager.getPublicActiveState()
    return {
        circuits = MtaRaceCircuits.listPublic(),
        lobbies = lobbies,
        liveRuns = liveRuns,
    }
end
