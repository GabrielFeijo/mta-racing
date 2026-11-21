MtaRaceManager = {}

local activeRuns = {}
local playerRunMap = {}
local vehicleRunMap = {}
local pendingRunCreations = {}
local lobbyListeners = {}

local function clearPlayerRaceState(player)
    if isElement(player) then
        setElementData(player, "mta_race:activeRunId", false)
    end
    playerRunMap[player] = nil
end

local function emitSnapshotChanged()
    for _, cb in ipairs(lobbyListeners) do
        cb()
    end
end

local function invalidateHistoryCache()
    if MtaRaceSnapshot and MtaRaceSnapshot.invalidateHistoryCache then
        MtaRaceSnapshot.invalidateHistoryCache()
    end
end

function MtaRaceManager.onStateChanged(callback)
    table.insert(lobbyListeners, callback)
end

local function countActiveRacers(run)
    local count = 0
    for _, pData in ipairs(run.participants) do
        if pData.state == "racing" then
            count = count + 1
        end
    end
    return count
end

local function countContendingRacers(run)
    local count = 0
    for _, pData in ipairs(run.participants) do
        if pData.state == "racing" or pData.state == "countdown" then
            count = count + 1
        end
    end
    return count
end

local function findParticipant(run, player)
    for idx, pData in ipairs(run.participants) do
        if pData.player == player then
            return pData, idx
        end
    end
    return nil, nil
end

local function buildProgressPayload(run)
    local circuit = run.circuit
    local totalCps = #circuit.checkpoints
    local ranked = MtaRaceValidation.computeParticipantRankings(run)
    local standings = {}
    local nowTick = getTickCount()
    local elapsedMs = run.startedTick and (nowTick - run.startedTick) or 0
    local remainingMs = math.max(0, (circuit.timeLimitSec * 1000) - elapsedMs)

    for idx, pData in ipairs(ranked) do
        table.insert(standings, {
            position = idx,
            charId = pData.charId,
            name = pData.name,
            state = pData.state,
            lap = pData.currentLap,
            totalLaps = circuit.laps,
            cp = pData.currentCp,
            totalCps = totalCps,
            finishTimeMs = pData.finishTimeMs,
        })
    end

    return {
        runId = run.id,
        remainingMs = remainingMs,
        standings = standings,
    }
end

local function broadcastProgress(run)
    local payload = buildProgressPayload(run)
    for _, pData in ipairs(run.participants) do
        if isElement(pData.player) and (pData.state == "racing" or pData.state == "finished") then
            triggerClientEvent(pData.player, "mta_racing:raceProgress", pData.player, payload)
        end
    end
end

local function cleanupParticipantRuntime(run, pData)
    MtaRaceGrid.clearAbandonState(pData, true)
    if isElement(pData.vehicle) then
        setElementFrozen(pData.vehicle, false)
        vehicleRunMap[pData.vehicle] = nil
    end
    MtaRacePolice.removeRacerFromRun(run.id, pData.player)
    clearPlayerRaceState(pData.player)
    if isElement(pData.player) then
        triggerClientEvent(pData.player, "mta_racing:stopClientRace", pData.player)
    end
end

local function persistParticipantResult(run, pData, position, prizeWon)
    local stats = MtaRaceUtils.getVehicleRealStats(pData.vehicle)
    local status = pData.state == "finished" and "finished" or (pData.dnfReason or "dnf_abandoned")

    MtaRaceDB.exec([[
        INSERT INTO mta_race_results
        (run_id, circuit_id, char_id, player_name, vehicle_model, vehicle_name, position, status, finish_time_ms, best_lap_ms, top_speed_kmh, wear_engine, wear_brakes, wear_tires, prize_won)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]], run.id, run.circuit.id, pData.charId, pData.name, pData.vehicleModel, pData.vehicleName,
        position, status, pData.finishTimeMs or 0, pData.bestLapMs or 0, pData.topSpeedKmh or 0,
        stats.engine, stats.fuel, stats.tires, prizeWon)
end

local function resolveEffectivePayoutCurrency(run)
    if #run.participants == 1 and not Config.Race.allowSoloCurrencyConversion and run.payoutCurrency ~= run.entryCurrency then
        return run.entryCurrency
    end
    return run.payoutCurrency
end

local function concludeRun(runId)
    local run = activeRuns[runId]
    if not run or run.status == "finished" or run.status == "cancelled" then
        return
    end

    run.status = "finished"
    if isTimer(run.countdownTimer) then killTimer(run.countdownTimer) end
    if isTimer(run.timeoutTimer) then killTimer(run.timeoutTimer) end
    if isTimer(run.lobbyTimer) then killTimer(run.lobbyTimer) end
    if isTimer(run.posTrackTimer) then killTimer(run.posTrackTimer) end

    MtaRacePolice.stopTrackingRun(runId)

    local finishers = {}
    for _, pData in ipairs(run.participants) do
        if pData.state == "racing" then
            pData.state = "dnf"
            pData.dnfReason = "dnf_timeout"
        elseif pData.state == "countdown" then
            pData.state = "dnf"
            pData.dnfReason = "dnf_abandoned"
        end
        if pData.state == "finished" then
            table.insert(finishers, pData)
        end
        cleanupParticipantRuntime(run, pData)
    end

    table.sort(finishers, function(a, b) return a.finishTimeMs < b.finishTimeMs end)

    local payoutCurrency = resolveEffectivePayoutCurrency(run)
    local houseFee = 0
    if payoutCurrency == "clean" then
        houseFee = math.floor(run.totalPot * (Config.Currency.cleanHouseFeePercent / 100))
    end
    local netPot = math.max(0, run.totalPot - houseFee)

    local podiumCount = math.min(#finishers, 3)
    local splits = Config.Race.podiumSplits[podiumCount] or {}
    local winnerCharId = finishers[1] and finishers[1].charId or nil

    local positionMap = {}
    local prizeMap = {}
    for idx, pData in ipairs(finishers) do
        positionMap[pData.charId] = idx
        local share = splits[idx] or 0
        local prize = math.floor(netPot * share)
        prizeMap[pData.charId] = prize

        if prize > 0 then
            MtaRacePayoutQueue.creditOrQueue(
                pData.player,
                pData.charId,
                prize,
                payoutCurrency,
                "Prêmio corrida #" .. run.id,
                string.format("Você terminou em %dº lugar e ganhou R$ %d!", idx, prize)
            )
        end

        if isElement(pData.player) then
            MtaRaceIntegrations.logEvent(pData.player, "mta_race_finish", {
                runId = run.id,
                circuitId = run.circuit.id,
                position = idx,
                timeMs = pData.finishTimeMs,
                prize = prize,
            })
        end
    end

    for _, pData in ipairs(run.participants) do
        local pos = positionMap[pData.charId] or 0
        local prize = prizeMap[pData.charId] or 0
        persistParticipantResult(run, pData, pos, prize)

        if pData.state ~= "finished" and isElement(pData.player) then
            if not pData.dnfNotified then
                local msg = pData.dnfReason == "dnf_exploded" and "Seu veículo foi destruído! Corrida encerrada (DNF)."
                    or (pData.dnfReason == "dnf_timeout" and "Tempo esgotado! Você não concluiu a corrida a tempo.")
                    or "Você foi desclassificado da corrida."
                MtaRaceIntegrations.notify(pData.player, msg, "error")
            end
            MtaRaceIntegrations.logEvent(pData.player, "mta_race_dnf", {
                runId = run.id,
                circuitId = run.circuit.id,
                reason = pData.dnfReason or "dnf",
            })
        end
    end

    MtaRaceBetting.settleRunBets(runId, winnerCharId, payoutCurrency)

    MtaRaceDB.exec([[
        UPDATE mta_race_runs
        SET status = 'finished', payout_currency = ?, total_pot = ?, house_fee = ?, police_alerted = ?, ended_at = NOW()
        WHERE id = ?
    ]], payoutCurrency, run.totalPot, houseFee, run.policeAlerted and 1 or 0, run.id)

    local winnerText = finishers[1]
        and string.format("%s (%s)", finishers[1].name, MtaRaceUtils.formatDurationMs(finishers[1].finishTimeMs))
        or "Sem vencedores (todos DNF)"

    MtaRaceIntegrations.sendDiscordLog(string.format(
        "[CORRIDA #%d] Circuito: %s | Vencedor: %s | Pote: R$ %d (%s) | Pilotos: %d",
        run.id, run.circuit.name, winnerText, netPot, payoutCurrency, #run.participants
    ))

    activeRuns[runId] = nil
    invalidateHistoryCache()
    emitSnapshotChanged()
end

function MtaRaceManager.cancelLobby(runId, reason)
    local run = activeRuns[runId]
    if not run or run.status ~= "lobby" then
        return false
    end

    run.status = "cancelled"
    if isTimer(run.lobbyTimer) then killTimer(run.lobbyTimer) end

    for _, pData in ipairs(run.participants) do
        if run.entryFee > 0 then
            MtaRacePayoutQueue.creditOrQueue(
                pData.player,
                pData.charId,
                run.entryFee,
                run.entryCurrency,
                "Estorno sala corrida #" .. run.id,
                reason or "Sala cancelada. Taxa estornada."
            )
        end
        clearPlayerRaceState(pData.player)
    end

    MtaRaceBetting.refundAll(run.id)
    MtaRaceDB.exec("UPDATE mta_race_runs SET status = 'cancelled', ended_at = NOW() WHERE id = ?", run.id)
    activeRuns[runId] = nil
    invalidateHistoryCache()
    emitSnapshotChanged()
    return true
end

function MtaRaceManager.createRun(player, circuitId, callback)
    local circuit = MtaRaceCircuits.getById(circuitId)
    if not circuit or not circuit.isActive then
        callback(false, "Circuito indisponível.")
        return
    end

    local ok, vehicleOrErr = MtaRaceValidation.validateEntry(player, circuit, playerRunMap, pendingRunCreations, false)
    if not ok then
        callback(false, vehicleOrErr)
        return
    end

    local charId = tonumber(getElementData(player, "char:id")) or 0
    local playerName = MtaRaceUtils.stripColorCodes(getPlayerName(player))
    local vehModel = getElementModel(vehicleOrErr)
    local vehName = MtaRaceIntegrations.getVehicleDisplayName(vehModel)

    pendingRunCreations[player] = true

    if not MtaRaceIntegrations.debitMoney(player, circuit.entryFee, circuit.entryCurrency, "Inscrição corrida " .. circuit.name) then
        pendingRunCreations[player] = nil
        callback(false, "Não foi possível debitar a taxa de inscrição.")
        return
    end

    MtaRaceDB.insertAsync(function(inserted, runId)
        pendingRunCreations[player] = nil

        if not inserted or not runId then
            MtaRacePayoutQueue.creditOrQueue(
                player,
                charId,
                circuit.entryFee,
                circuit.entryCurrency,
                "Estorno erro criação corrida",
                nil
            )
            if isElement(player) then
                callback(false, "Erro ao criar sala no banco de dados.")
            end
            return
        end

        if not isElement(player) then
            MtaRaceDB.exec("UPDATE mta_race_runs SET status = 'cancelled', ended_at = NOW() WHERE id = ?", runId)
            MtaRacePayoutQueue.creditOrQueue(
                nil,
                charId,
                circuit.entryFee,
                circuit.entryCurrency,
                "Estorno sala cancelada na criação #" .. runId,
                nil
            )
            return
        end

        local run = {
            id = runId,
            circuit = circuit,
            host = player,
            hostCharId = charId,
            hostName = playerName,
            status = "lobby",
            entryFee = circuit.entryFee,
            entryCurrency = circuit.entryCurrency,
            payoutCurrency = circuit.payoutCurrency,
            totalPot = circuit.entryFee,
            policeAlerted = false,
            startedTick = nil,
            lobbyTimer = nil,
            countdownTimer = nil,
            timeoutTimer = nil,
            posTrackTimer = nil,
            participants = {
                {
                    player = player,
                    charId = charId,
                    name = playerName,
                    vehicle = vehicleOrErr,
                    vehicleModel = vehModel,
                    vehicleName = vehName,
                    state = "lobby",
                    currentCp = 1,
                    currentLap = 1,
                    lapStartTick = 0,
                    bestLapMs = 0,
                    finishTimeMs = 0,
                    topSpeedKmh = 0,
                    dnfReason = nil,
                    abandonTimer = nil,
                }
            },
        }

        activeRuns[runId] = run
        playerRunMap[player] = runId
        setElementData(player, "mta_race:activeRunId", runId)

        run.lobbyTimer = setTimer(function()
            MtaRaceManager.cancelLobby(runId, "Sala expirada por inatividade no lobby.")
        end, Config.Race.lobbyAutoCancelSec * 1000, 1)

        emitSnapshotChanged()
        callback(true, run)
    end, [[
        INSERT INTO mta_race_runs
        (circuit_id, host_char_id, host_name, status, entry_fee, entry_currency, payout_currency, total_pot)
        VALUES (?, ?, ?, 'lobby', ?, ?, ?, ?)
    ]], circuit.id, charId, playerName, circuit.entryFee, circuit.entryCurrency, circuit.payoutCurrency, circuit.entryFee)
end

function MtaRaceManager.joinRun(player, runId)
    local run = activeRuns[tonumber(runId)]
    if not run or run.status ~= "lobby" then
        return false, "Esta sala não está mais aberta para inscrição."
    end
    if #run.participants >= run.circuit.maxPlayers then
        return false, "Esta sala já atingiu o limite máximo de pilotos."
    end

    local ok, vehicleOrErr = MtaRaceValidation.validateEntry(player, run.circuit, playerRunMap, pendingRunCreations, false)
    if not ok then
        return false, vehicleOrErr
    end

    if not MtaRaceIntegrations.debitMoney(player, run.entryFee, run.entryCurrency, "Inscrição corrida #" .. run.id) then
        return false, "Não foi possível debitar a taxa de inscrição."
    end

    local charId = tonumber(getElementData(player, "char:id")) or 0
    local playerName = MtaRaceUtils.stripColorCodes(getPlayerName(player))
    local vehModel = getElementModel(vehicleOrErr)

    table.insert(run.participants, {
        player = player,
        charId = charId,
        name = playerName,
        vehicle = vehicleOrErr,
        vehicleModel = vehModel,
        vehicleName = MtaRaceIntegrations.getVehicleDisplayName(vehModel),
        state = "lobby",
        currentCp = 1,
        currentLap = 1,
        lapStartTick = 0,
        bestLapMs = 0,
        finishTimeMs = 0,
        topSpeedKmh = 0,
        dnfReason = nil,
        abandonTimer = nil,
    })

    run.totalPot = run.totalPot + run.entryFee
    playerRunMap[player] = run.id
    setElementData(player, "mta_race:activeRunId", run.id)

    emitSnapshotChanged()
    return true, run
end

function MtaRaceManager.leaveRun(player)
    local runId = playerRunMap[player]
    local run = runId and activeRuns[runId]
    if not run then
        return false, "Você não está em nenhuma corrida."
    end

    if run.status == "lobby" then
        local pData, idx = findParticipant(run, player)
        if pData then
            table.remove(run.participants, idx)
            run.totalPot = math.max(0, run.totalPot - run.entryFee)
            MtaRacePayoutQueue.creditOrQueue(
                player,
                pData.charId,
                run.entryFee,
                run.entryCurrency,
                "Saída do lobby corrida #" .. run.id,
                nil
            )
        end
        clearPlayerRaceState(player)

        if #run.participants == 0 then
            MtaRaceManager.cancelLobby(run.id, "Sala encerrada por falta de pilotos.")
        elseif run.host == player then
            local nextHost = run.participants[1]
            run.host = nextHost.player
            run.hostCharId = nextHost.charId
            run.hostName = nextHost.name
            MtaRaceIntegrations.notify(run.host, "Você agora é o organizador da sala #" .. run.id .. ".", "info")
        end

        emitSnapshotChanged()
        return true
    end

    MtaRaceManager.eliminateParticipant(player, "dnf_abandoned")
    return true
end

local function beginActiveRace(run)
    if not activeRuns[run.id] then
        return
    end

    run.status = "running"
    run.startedTick = getTickCount()

    for _, pData in ipairs(run.participants) do
        if pData.state == "countdown" and isElement(pData.player) and isElement(pData.vehicle) then
            local vx, vy, vz = getElementPosition(pData.vehicle)
            pData.state = "racing"
            pData.outOfVehicle = false
            pData.abandonEjected = false
            pData.dnfNotified = false
            pData.lapStartTick = run.startedTick
            pData.prevServerPos = { x = vx, y = vy, z = vz }
            pData.currServerPos = { x = vx, y = vy, z = vz }
            if Config.Race.freezeOnCountdown then
                setElementFrozen(pData.vehicle, false)
            end
            triggerClientEvent(pData.player, "mta_racing:raceGo", pData.player)
            if not MtaRaceValidation.isPlayerInParticipantSeat(pData) then
                MtaRaceGrid.markOutOfVehicle(run, pData, false, MtaRaceManager.eliminateParticipant)
            end
            MtaRaceIntegrations.logEvent(pData.player, "mta_race_start", {
                runId = run.id,
                circuitId = run.circuit.id,
                vehicleModel = pData.vehicleModel,
            })
        elseif pData.state == "countdown" then
            pData.state = "dnf"
            pData.dnfReason = "dnf_abandoned"
        end
    end

    if countActiveRacers(run) == 0 then
        concludeRun(run.id)
        return
    end

    broadcastProgress(run)

    run.posTrackTimer = setTimer(function(targetRunId)
        MtaRaceGrid.sampleRunPositions(activeRuns[targetRunId], MtaRaceManager.eliminateParticipant)
    end, Config.Race.serverTrackIntervalMs or 150, 0, run.id)

    run.timeoutTimer = setTimer(function()
        concludeRun(run.id)
    end, run.circuit.timeLimitSec * 1000, 1)

    if Config.Police.enabled then
        MtaRacePolice.startTrackingRun(run.id, run.circuit.name, run.participants, function()
            if activeRuns[run.id] then
                activeRuns[run.id].policeAlerted = true
                emitSnapshotChanged()
            end
        end)
    end

    emitSnapshotChanged()
end

function MtaRaceManager.startRun(player, runId)
    local run = activeRuns[tonumber(runId)]
    if not run or run.status ~= "lobby" then
        return false, "Esta sala não pode ser iniciada."
    end
    if run.host ~= player and not MtaRaceIntegrations.isAuthorizedBuilder(player) then
        return false, "Apenas o organizador da sala pode dar a largada."
    end

    local ticketCfg = Config.Ticket
    local requiredPlayers = MtaRaceUtils.getEffectiveMinPlayers(run.circuit)

    local ready = {}
    local hostSurvived = false
    for _, pData in ipairs(run.participants) do
        local okVeh, veh = MtaRaceValidation.validateForStart(pData, run.circuit)
        if okVeh then
            pData.vehicle = veh
            pData.vehicleModel = getElementModel(veh)
            pData.vehicleName = MtaRaceIntegrations.getVehicleDisplayName(pData.vehicleModel)
            table.insert(ready, pData)
            if pData.player == run.host then
                hostSurvived = true
            end
        else
            if run.entryFee > 0 then
                MtaRacePayoutQueue.creditOrQueue(
                    pData.player,
                    pData.charId,
                    run.entryFee,
                    run.entryCurrency,
                    "Estorno falha validação largada #" .. run.id,
                    string.format("Você foi removido na largada por não atender aos requisitos (veículo, pneus ou item %d).", ticketCfg.itemId)
                )
            end
            run.totalPot = math.max(0, run.totalPot - run.entryFee)
            clearPlayerRaceState(pData.player)
        end
    end

    run.participants = ready
    if #run.participants == 0 then
        MtaRaceManager.cancelLobby(run.id, "Sala encerrada: nenhum piloto atendeu aos requisitos na largada.")
        return false, "Nenhum piloto atendeu aos requisitos na largada."
    end

    if not hostSurvived then
        local nextHost = run.participants[1]
        run.host = nextHost.player
        run.hostCharId = nextHost.charId
        run.hostName = nextHost.name
        if isElement(run.host) then
            MtaRaceIntegrations.notify(run.host, "Você agora é o organizador da sala #" .. run.id .. ".", "info")
        end
    end

    if #run.participants < requiredPlayers then
        emitSnapshotChanged()
        return false, string.format("São necessários pelo menos %d piloto(s) pronto(s) para iniciar.", requiredPlayers)
    end

    for _, pData in ipairs(run.participants) do
        if ticketCfg.consumeOnStart and ticketCfg.requiredAmount > 0 then
            MtaRaceIntegrations.consumeTicket(pData.player, ticketCfg.requiredAmount)
        end
        vehicleRunMap[pData.vehicle] = { runId = run.id, player = pData.player }
        pData.state = "countdown"
    end

    if isTimer(run.lobbyTimer) then killTimer(run.lobbyTimer) end
    run.status = "countdown"
    MtaRaceGrid.positionVehiclesOnGrid(run)

    MtaRaceDB.exec("UPDATE mta_race_runs SET status = 'running', total_pot = ?, started_at = NOW() WHERE id = ?", run.totalPot, run.id)

    local clientCircuitPayload = {
        runId = run.id,
        circuitId = run.circuit.id,
        name = run.circuit.name,
        mode = run.circuit.mode,
        laps = run.circuit.laps,
        timeLimitSec = run.circuit.timeLimitSec,
        countdownSec = Config.Race.countdownSec,
        checkpoints = run.circuit.checkpoints,
        startGrid = run.circuit.startGrid,
    }

    for _, pData in ipairs(run.participants) do
        triggerClientEvent(pData.player, "mta_racing:startClientRace", pData.player, clientCircuitPayload)
    end

    run.countdownTimer = setTimer(function()
        beginActiveRace(run)
    end, Config.Race.countdownSec * 1000, 1)

    emitSnapshotChanged()
    return true
end

function MtaRaceManager.eliminateParticipant(player, reason)
    local runId = playerRunMap[player]
    local run = runId and activeRuns[runId]
    if not run then
        return
    end

    if run.status == "lobby" then
        MtaRaceManager.leaveRun(player)
        return
    end

    local pData = findParticipant(run, player)
    if not pData or (pData.state ~= "racing" and pData.state ~= "countdown") then
        return
    end

    pData.state = "dnf"
    pData.dnfReason = reason or "dnf_abandoned"
    cleanupParticipantRuntime(run, pData)

    if countContendingRacers(run) == 0 then
        concludeRun(run.id)
        return
    end

    if run.status == "running" then
        broadcastProgress(run)
    end
    emitSnapshotChanged()
end

local function finishParticipant(run, pData)
    local nowTick = getTickCount()
    local totalMs = math.max(100, nowTick - run.startedTick)
    local lapMs = math.max(100, nowTick - pData.lapStartTick)
    if pData.bestLapMs == 0 or lapMs < pData.bestLapMs then
        pData.bestLapMs = lapMs
    end

    pData.finishTimeMs = totalMs
    pData.state = "finished"
    cleanupParticipantRuntime(run, pData)

    MtaRaceIntegrations.notify(
        pData.player,
        "Você cruzou a linha de chegada em " .. MtaRaceUtils.formatDurationMs(totalMs) .. "!",
        "success"
    )

    if countActiveRacers(run) == 0 then
        concludeRun(run.id)
        return
    end

    broadcastProgress(run)
    emitSnapshotChanged()
end

function MtaRaceManager.handleCheckpointHit(player, cpIndex)
    local runId = playerRunMap[player]
    local run = runId and activeRuns[runId]
    if not run or run.status ~= "running" then
        return
    end

    local pData = findParticipant(run, player)
    if not pData or pData.state ~= "racing" then
        return
    end
    if not MtaRaceValidation.validateCheckpointHit(run, pData, cpIndex) then
        return
    end

    local totalCps = #run.circuit.checkpoints
    if pData.currentCp < totalCps then
        pData.currentCp = pData.currentCp + 1
        triggerClientEvent(player, "mta_racing:advanceCheckpoint", player, pData.currentLap, pData.currentCp)
        broadcastProgress(run)
        return
    end

    if run.circuit.mode == "circuit" and pData.currentLap < run.circuit.laps then
        local nowTick = getTickCount()
        local lapMs = math.max(100, nowTick - pData.lapStartTick)
        if pData.bestLapMs == 0 or lapMs < pData.bestLapMs then
            pData.bestLapMs = lapMs
        end
        pData.lapStartTick = nowTick
        pData.currentLap = pData.currentLap + 1
        pData.currentCp = 1
        triggerClientEvent(player, "mta_racing:advanceCheckpoint", player, pData.currentLap, pData.currentCp)
        broadcastProgress(run)
        return
    end

    finishParticipant(run, pData)
end

function MtaRaceManager.placeSideBet(player, runId, targetCharId, amount)
    local run = activeRuns[tonumber(runId)]
    local ok, result = MtaRaceBetting.placeBet(player, run, targetCharId, amount)
    if ok then
        emitSnapshotChanged()
    end
    return ok, result
end

function MtaRaceManager.getPublicActiveState()
    local lobbies = {}
    local live = {}
    local nowTick = getTickCount()

    for _, run in pairs(activeRuns) do
        local participantsPayload = {}
        for _, pData in ipairs(run.participants) do
            table.insert(participantsPayload, {
                charId = pData.charId,
                name = pData.name,
                vehicleModel = pData.vehicleModel,
                vehicleName = pData.vehicleName,
                state = pData.state,
                lap = pData.currentLap,
                cp = pData.currentCp,
                topSpeedKmh = pData.topSpeedKmh,
            })
        end

        local elapsedSec = run.startedTick and math.floor((nowTick - run.startedTick) / 1000) or 0
        local remainingSec = math.max(0, run.circuit.timeLimitSec - elapsedSec)

        local serialized = {
            id = run.id,
            circuitId = run.circuit.id,
            circuitName = run.circuit.name,
            circuitMode = run.circuit.mode,
            laps = run.circuit.laps,
            timeLimitSec = run.circuit.timeLimitSec,
            remainingSec = remainingSec,
            totalCheckpoints = #run.circuit.checkpoints,
            hostCharId = run.hostCharId,
            hostName = run.hostName,
            status = run.status,
            entryFee = run.entryFee,
            entryCurrency = run.entryCurrency,
            payoutCurrency = run.payoutCurrency,
            totalPot = run.totalPot,
            minPlayers = MtaRaceUtils.getEffectiveMinPlayers(run.circuit),
            maxPlayers = run.circuit.maxPlayers,
            policeAlerted = run.policeAlerted,
            participants = participantsPayload,
            bets = MtaRaceBetting.getRunBetsSummary(run.id),
        }

        if run.status == "lobby" then
            table.insert(lobbies, serialized)
        elseif run.status == "countdown" or run.status == "running" then
            table.insert(live, serialized)
        end
    end

    table.sort(lobbies, function(a, b) return a.id > b.id end)
    table.sort(live, function(a, b) return a.id > b.id end)
    return lobbies, live
end

function MtaRaceManager.shutdownAll()
    MtaRacePolice.stopAll()
    for runId, run in pairs(activeRuns) do
        if run.status == "lobby" then
            MtaRaceManager.cancelLobby(runId, "Sistema de corridas reiniciado. Taxas estornadas.")
        else
            if isTimer(run.countdownTimer) then killTimer(run.countdownTimer) end
            if isTimer(run.timeoutTimer) then killTimer(run.timeoutTimer) end
            if isTimer(run.posTrackTimer) then killTimer(run.posTrackTimer) end

            for _, pData in ipairs(run.participants) do
                if pData.state == "countdown" or pData.state == "racing" then
                    if run.entryFee > 0 then
                        MtaRacePayoutQueue.creditOrQueue(
                            pData.player,
                            pData.charId,
                            run.entryFee,
                            run.entryCurrency,
                            "Estorno reinício sistema corrida #" .. runId,
                            "Corrida cancelada por reinício do sistema. Taxa estornada."
                        )
                    end
                    if Config.Ticket.consumeOnStart and Config.Ticket.requiredAmount > 0 and isElement(pData.player) then
                        MtaRaceIntegrations.giveTicket(pData.player, Config.Ticket.requiredAmount)
                    end
                end
                cleanupParticipantRuntime(run, pData)
            end

            MtaRaceBetting.refundAll(runId)
            MtaRaceDB.exec("UPDATE mta_race_runs SET status = 'cancelled', ended_at = NOW() WHERE id = ?", runId)
        end
    end
    activeRuns = {}
    playerRunMap = {}
    vehicleRunMap = {}
    pendingRunCreations = {}
end

addEvent("mta_racing:checkpointHit", true)
addEventHandler("mta_racing:checkpointHit", root, function(cpIndex)
    if isElement(client) then
        MtaRaceManager.handleCheckpointHit(client, cpIndex)
    end
end)

addEventHandler("onVehicleExplode", root, function()
    local tracked = vehicleRunMap[source]
    if tracked and isElement(tracked.player) then
        MtaRaceManager.eliminateParticipant(tracked.player, "dnf_exploded")
    end
end)

addEventHandler("onPlayerWasted", root, function()
    if playerRunMap[source] then
        MtaRaceManager.eliminateParticipant(source, "dnf_exploded")
    end
end)

addEventHandler("onPlayerQuit", root, function()
    if playerRunMap[source] then
        MtaRaceManager.eliminateParticipant(source, "dnf_abandoned")
    end
end)

addEventHandler("onPlayerArrested", root, function()
    if playerRunMap[source] then
        MtaRaceManager.eliminateParticipant(source, "dnf_arrested")
    end
end)

addEventHandler("onVehicleExit", root, function(player, seat)
    if (Config.Race.requireDriverSeat and seat ~= 0) or not playerRunMap[player] then
        return
    end
    local run = activeRuns[playerRunMap[player]]
    if not run or run.status ~= "running" then
        return
    end

    local pData = findParticipant(run, player)
    if not pData or pData.state ~= "racing" or pData.vehicle ~= source then
        return
    end

    MtaRaceGrid.markOutOfVehicle(run, pData, false, MtaRaceManager.eliminateParticipant)
end)

addEventHandler("onPlayerSpawn", root, function()
    if not playerRunMap[source] then
        return
    end
    local run = activeRuns[playerRunMap[source]]
    if not run or run.status ~= "running" then
        return
    end

    local pData = findParticipant(run, source)
    if not pData or pData.state ~= "racing" or MtaRaceValidation.isPlayerInParticipantSeat(pData) then
        return
    end

    MtaRaceGrid.markOutOfVehicle(run, pData, true, MtaRaceManager.eliminateParticipant)
end)

addEventHandler("onVehicleEnter", root, function(player, seat)
    if (Config.Race.requireDriverSeat and seat ~= 0) or not playerRunMap[player] then
        return
    end
    local run = activeRuns[playerRunMap[player]]
    if not run then
        return
    end
    local pData = findParticipant(run, player)
    if pData and pData.vehicle == source and pData.outOfVehicle then
        MtaRaceGrid.markReturnedToVehicle(run, pData)
    end
end)
