MtaRaceManager = {}

local activeRuns = {}
local playerRunMap = {}
local vehicleRunMap = {}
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

local function getVehicleSpeedKmh(vehicle)
    if not isElement(vehicle) then
        return 0
    end
    local vx, vy, vz = getElementVelocity(vehicle)
    return math.sqrt(vx * vx + vy * vy + vz * vz) * (Config.Race.speedUnitFactor or 187.5)
end

local function computeParticipantRankings(run)
    local sorted = {}
    for _, pData in ipairs(run.participants) do
        table.insert(sorted, pData)
    end

    table.sort(sorted, function(a, b)
        local aFinished = a.state == "finished"
        local bFinished = b.state == "finished"
        if aFinished ~= bFinished then
            return aFinished
        end
        if aFinished and bFinished then
            return a.finishTimeMs < b.finishTimeMs
        end

        local aRacing = a.state == "racing"
        local bRacing = b.state == "racing"
        if aRacing ~= bRacing then
            return aRacing
        end

        if a.currentLap ~= b.currentLap then
            return a.currentLap > b.currentLap
        end
        return a.currentCp > b.currentCp
    end)

    return sorted
end

local function buildProgressPayload(run)
    local circuit = run.circuit
    local totalCps = #circuit.checkpoints
    local ranked = computeParticipantRankings(run)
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

local function isPlayerInParticipantSeat(pData)
    if not pData or not isElement(pData.player) or not isElement(pData.vehicle) then
        return false
    end
    if getPedOccupiedVehicle(pData.player) ~= pData.vehicle then
        return false
    end
    if Config.Race.requireDriverSeat and getPedOccupiedVehicleSeat(pData.player) ~= 0 then
        return false
    end
    return true
end

local function clearAbandonState(pData, skipClientReset)
    if not pData then
        return
    end
    if isTimer(pData.abandonTimer) then
        killTimer(pData.abandonTimer)
    end
    pData.abandonTimer = nil
    pData.outOfVehicle = false
    pData.abandonEjected = false
    if not skipClientReset and isElement(pData.player) then
        triggerClientEvent(pData.player, "mta_racing:abandonCountdown", pData.player, 0, false)
    end
end

local function getAbandonNoticeMessage(ejectionMode, grace)
    if ejectionMode == "seatbelt" then
        return string.format("Você foi ejetado por estar sem cinto! Volte ao veículo em %ds ou será desclassificado!", grace)
    end
    if ejectionMode == "moto" then
        return string.format("Você foi arremessado do veículo! Volte em %ds ou será desclassificado!", grace)
    end
    return string.format("Volte para o veículo em %ds ou será desclassificado!", grace)
end

local function markParticipantOutOfVehicle(run, pData, wasEjected)
    if not run or run.status ~= "running" or not pData or pData.state ~= "racing" then
        return
    end
    if pData.outOfVehicle or not isElement(pData.player) then
        return
    end

    local raceCfg = MtaRaceConfig.Race
    local grace = wasEjected and (raceCfg.ejectGraceSec or raceCfg.abandonGraceSec) or raceCfg.abandonGraceSec
    local ejectionMode = false
    if wasEjected then
        ejectionMode = MtaRaceUtils.vehicleSupportsSeatbelt(pData.vehicle) and "seatbelt" or "moto"
    end

    pData.outOfVehicle = true
    pData.abandonEjected = ejectionMode
    if isTimer(pData.abandonTimer) then
        killTimer(pData.abandonTimer)
    end

    MtaRaceIntegrations.notify(pData.player, getAbandonNoticeMessage(ejectionMode, grace), "warning")
    triggerClientEvent(pData.player, "mta_racing:abandonCountdown", pData.player, grace, ejectionMode)

    local player = pData.player
    pData.abandonTimer = setTimer(function()
        pData.abandonTimer = nil
        if isElement(player) then
            pData.dnfNotified = true
            MtaRaceIntegrations.notify(player, "Tempo para retornar ao veículo esgotado! Você foi desclassificado.", "error")
            MtaRaceManager.eliminateParticipant(player, "dnf_abandoned")
        end
    end, grace * 1000, 1)
end

local function markParticipantReturnedToVehicle(run, pData)
    if not run or not pData or not pData.outOfVehicle then
        return
    end
    clearAbandonState(pData, false)
    if isElement(pData.vehicle) then
        local vx, vy, vz = getElementPosition(pData.vehicle)
        pData.prevServerPos = { x = vx, y = vy, z = vz }
        pData.currServerPos = { x = vx, y = vy, z = vz }
    end
    if isElement(pData.player) then
        MtaRaceIntegrations.notify(pData.player, "Você retornou ao veículo! Continue a corrida.", "info")
    end
end

local function cleanupParticipantRuntime(run, pData)
    clearAbandonState(pData, true)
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
        end
        if pData.state == "finished" then
            table.insert(finishers, pData)
        end
        cleanupParticipantRuntime(run, pData)
    end

    table.sort(finishers, function(a, b) return a.finishTimeMs < b.finishTimeMs end)

    local payoutCurrency = run.payoutCurrency
    local houseFee = 0
    if payoutCurrency == "clean" then
        houseFee = math.floor(run.totalPot * (MtaRaceConfig.Currency.cleanHouseFeePercent / 100))
    end
    local netPot = math.max(0, run.totalPot - houseFee)

    local podiumCount = math.min(#finishers, 3)
    local splits = MtaRaceConfig.Race.podiumSplits[podiumCount] or {}
    local winnerCharId = finishers[1] and finishers[1].charId or nil

    local positionMap = {}
    local prizeMap = {}
    for idx, pData in ipairs(finishers) do
        positionMap[pData.charId] = idx
        local share = splits[idx] or 0
        local prize = math.floor(netPot * share)
        prizeMap[pData.charId] = prize

        if prize > 0 and isElement(pData.player) then
            MtaRaceIntegrations.creditMoney(pData.player, prize, payoutCurrency, "Prêmio corrida #" .. run.id)
            MtaRaceIntegrations.notify(
                pData.player,
                string.format("Você terminou em %dº lugar e ganhou R$ %d!", idx, prize),
                "success"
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
        SET status = 'finished', total_pot = ?, house_fee = ?, police_alerted = ?, ended_at = NOW()
        WHERE id = ?
    ]], run.totalPot, houseFee, run.policeAlerted and 1 or 0, run.id)

    local winnerText = finishers[1]
        and string.format("%s (%s)", finishers[1].name, MtaRaceUtils.formatDurationMs(finishers[1].finishTimeMs))
        or "Sem vencedores (todos DNF)"

    MtaRaceIntegrations.sendDiscordLog(string.format(
        "[CORRIDA #%d] Circuito: %s | Vencedor: %s | Pote: R$ %d (%s) | Pilotos: %d",
        run.id, run.circuit.name, winnerText, netPot, payoutCurrency, #run.participants
    ))

    activeRuns[runId] = nil
    emitSnapshotChanged()
end

local function validateParticipantEntry(player, circuit, skipMoneyCheck)
    local raceCfg = Config.Race
    local ticketCfg = Config.Ticket

    if not isElement(player) or not getElementData(player, "loggedin") then
        return false, "Jogador não autenticado."
    end
    if playerRunMap[player] then
        return false, "Você já está inscrito em uma corrida."
    end
    if raceCfg.blockPoliceFromJoining and MtaRaceIntegrations.isPoliceOnDuty(player) then
        return false, "Policiais em serviço não podem participar de corridas ilegais."
    end

    local vehicle = getPedOccupiedVehicle(player)
    local eligible, reason = MtaRaceUtils.isVehicleEligible(vehicle)
    if not eligible then
        return false, reason
    end
    if raceCfg.requireDriverSeat and getPedOccupiedVehicleSeat(player) ~= 0 then
        return false, "Você precisa estar no banco do motorista."
    end
    if getElementHealth(vehicle) < raceCfg.minHealthToJoin then
        return false, "Motor muito danificado! Procure um mecânico antes de correr."
    end

    if raceCfg.requireIntactTiresToJoin then
        local fl, rl, fr, rr = getVehicleWheelStates(vehicle)
        if fl ~= 0 or rl ~= 0 or fr ~= 0 or rr ~= 0 then
            return false, "Seu veículo está com pneu furado."
        end
    end

    if ticketCfg.requiredAmount > 0 and MtaRaceIntegrations.getTicketCount(player) < ticketCfg.requiredAmount then
        return false, string.format(
            "Você precisa de %dx Chip de Racha Clandestino (item %d) para se inscrever.",
            ticketCfg.requiredAmount, ticketCfg.itemId
        )
    end

    if not skipMoneyCheck and MtaRaceIntegrations.getBalance(player, circuit.entryCurrency) < circuit.entryFee then
        local label = circuit.entryCurrency == "dirty" and "Blocos de dinheiro (sujo)" or "dinheiro limpo"
        return false, string.format("Você precisa de R$ %d em %s para pagar a inscrição.", circuit.entryFee, label)
    end

    return true, vehicle
end

local function findParticipant(run, player)
    for idx, pData in ipairs(run.participants) do
        if pData.player == player then
            return pData, idx
        end
    end
    return nil, nil
end

function MtaRaceManager.cancelLobby(runId, reason)
    local run = activeRuns[runId]
    if not run or run.status ~= "lobby" then
        return false
    end

    run.status = "cancelled"
    if isTimer(run.lobbyTimer) then killTimer(run.lobbyTimer) end

    for _, pData in ipairs(run.participants) do
        if isElement(pData.player) and run.entryFee > 0 then
            MtaRaceIntegrations.creditMoney(pData.player, run.entryFee, run.entryCurrency, "Estorno sala corrida #" .. run.id)
            MtaRaceIntegrations.notify(pData.player, reason or "Sala cancelada. Taxa estornada.", "info")
        end
        clearPlayerRaceState(pData.player)
    end

    MtaRaceBetting.refundAll(run.id)
    MtaRaceDB.exec("UPDATE mta_race_runs SET status = 'cancelled', ended_at = NOW() WHERE id = ?", run.id)
    activeRuns[runId] = nil
    emitSnapshotChanged()
    return true
end

function MtaRaceManager.createRun(player, circuitId, callback)
    local circuit = MtaRaceCircuits.getById(circuitId)
    if not circuit or not circuit.isActive then
        callback(false, "Circuito indisponível.")
        return
    end

    local ok, vehicleOrErr = validateParticipantEntry(player, circuit, false)
    if not ok then
        callback(false, vehicleOrErr)
        return
    end

    local charId = tonumber(getElementData(player, "char:id")) or 0
    local playerName = MtaRaceUtils.stripColorCodes(getPlayerName(player))
    local vehModel = getElementModel(vehicleOrErr)
    local vehName = MtaRaceIntegrations.getVehicleDisplayName(vehModel)

    if not MtaRaceIntegrations.debitMoney(player, circuit.entryFee, circuit.entryCurrency, "Inscrição corrida " .. circuit.name) then
        callback(false, "Não foi possível debitar a taxa de inscrição.")
        return
    end

    MtaRaceDB.insertAsync(function(inserted, runId)
        if not inserted or not runId then
            MtaRaceIntegrations.creditMoney(player, circuit.entryFee, circuit.entryCurrency, "Estorno erro criação corrida")
            callback(false, "Erro ao criar sala no banco de dados.")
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
        end, MtaRaceConfig.Race.lobbyAutoCancelSec * 1000, 1)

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

    local ok, vehicleOrErr = validateParticipantEntry(player, run.circuit, false)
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
            MtaRaceIntegrations.creditMoney(player, run.entryFee, run.entryCurrency, "Saída do lobby corrida #" .. run.id)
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

local function positionVehiclesOnGrid(run)
    local raceCfg = Config.Race
    local grid = run.circuit.startGrid
    local cp1 = run.circuit.checkpoints[1]
    local cp2 = run.circuit.checkpoints[2]

    local defaultRot = 0
    if cp1 and cp2 then
        defaultRot = (math.deg(math.atan2(-(cp2.x - cp1.x), cp2.y - cp1.y)) + 360) % 360
    end

    for index, pData in ipairs(run.participants) do
        local slot = grid[index]
        local x, y, z, rot
        if slot then
            x, y, z = slot.x, slot.y, slot.z
            rot = tonumber(slot.rot) or defaultRot
        else
            local base = grid[1] or cp1
            rot = (base and tonumber(base.rot)) or defaultRot
            local rad = math.rad(rot)
            local fwdX, fwdY = -math.sin(rad), math.cos(rad)
            local rightX, rightY = math.cos(rad), math.sin(rad)
            local row = math.floor((index - 1) / 2)
            local side = ((index % 2 == 0) and 1 or -1) * (raceCfg.gridSpacingSide * 0.45)
            local back = row * raceCfg.gridSpacingRow
            x = base.x + (rightX * side) - (fwdX * back)
            y = base.y + (rightY * side) - (fwdY * back)
            z = base.z
        end

        setElementPosition(pData.vehicle, x, y, z + raceCfg.gridSpawnHeightOffset)
        setElementRotation(pData.vehicle, 0, 0, rot)
        setElementVelocity(pData.vehicle, 0, 0, 0)
        setElementAngularVelocity(pData.vehicle, 0, 0, 0)
        if raceCfg.freezeOnCountdown then
            setElementFrozen(pData.vehicle, true)
        end
    end
end

local function sampleRunPositions(runId)
    local run = activeRuns[runId]
    if not run or run.status ~= "running" then
        return
    end

    local missingVehiclePlayers = {}
    for _, pData in ipairs(run.participants) do
        if pData.state == "racing" then
            if not isElement(pData.vehicle) or isVehicleBlown(pData.vehicle) then
                table.insert(missingVehiclePlayers, pData.player)
            else
                local vx, vy, vz = getElementPosition(pData.vehicle)
                pData.prevServerPos = pData.currServerPos or { x = vx, y = vy, z = vz }
                pData.currServerPos = { x = vx, y = vy, z = vz }

                local speed = getVehicleSpeedKmh(pData.vehicle)
                if speed > (pData.topSpeedKmh or 0) then
                    pData.topSpeedKmh = math.floor(speed * 10 + 0.5) / 10
                end

                if isPlayerInParticipantSeat(pData) then
                    if pData.outOfVehicle then
                        markParticipantReturnedToVehicle(run, pData)
                    end
                elseif not pData.outOfVehicle then
                    local beltOff = MtaRaceUtils.vehicleSupportsSeatbelt(pData.vehicle)
                        and not MtaRaceUtils.isSeatbeltFastened(pData.player, pData.vehicle)
                    markParticipantOutOfVehicle(run, pData, beltOff)
                end
            end
        end
    end

    for _, player in ipairs(missingVehiclePlayers) do
        if isElement(player) then
            MtaRaceManager.eliminateParticipant(player, "dnf_exploded")
        end
    end
end

local function beginActiveRace(run)
    if not activeRuns[run.id] then
        return
    end

    run.status = "running"
    run.startedTick = getTickCount()

    for _, pData in ipairs(run.participants) do
        if isElement(pData.player) and isElement(pData.vehicle) then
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
            if not isPlayerInParticipantSeat(pData) then
                markParticipantOutOfVehicle(run, pData, false)
            end
            MtaRaceIntegrations.logEvent(pData.player, "mta_race_start", {
                runId = run.id,
                circuitId = run.circuit.id,
                vehicleModel = pData.vehicleModel,
            })
        else
            pData.state = "dnf"
            pData.dnfReason = "dnf_abandoned"
        end
    end

    if countActiveRacers(run) == 0 then
        concludeRun(run.id)
        return
    end

    broadcastProgress(run)

    run.posTrackTimer = setTimer(sampleRunPositions, Config.Race.serverTrackIntervalMs or 150, 0, run.id)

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

    local raceCfg = Config.Race
    local ticketCfg = Config.Ticket
    local requiredPlayers = MtaRaceUtils.getEffectiveMinPlayers(run.circuit)

    local ready = {}
    for _, pData in ipairs(run.participants) do
        local p = pData.player
        local veh = isElement(p) and getPedOccupiedVehicle(p)
        local seatOk = not raceCfg.requireDriverSeat or getPedOccupiedVehicleSeat(p) == 0
        local okVeh = isElement(veh) and seatOk and MtaRaceUtils.isVehicleEligible(veh) and getElementHealth(veh) >= raceCfg.minHealthToJoin
        local hasTicket = isElement(p) and (ticketCfg.requiredAmount <= 0 or MtaRaceIntegrations.getTicketCount(p) >= ticketCfg.requiredAmount)
        local policeBlocked = raceCfg.blockPoliceFromJoining and isElement(p) and MtaRaceIntegrations.isPoliceOnDuty(p)

        if okVeh and hasTicket and not policeBlocked then
            pData.vehicle = veh
            pData.vehicleModel = getElementModel(veh)
            pData.vehicleName = MtaRaceIntegrations.getVehicleDisplayName(pData.vehicleModel)
            table.insert(ready, pData)
        else
            if isElement(p) and run.entryFee > 0 then
                MtaRaceIntegrations.creditMoney(p, run.entryFee, run.entryCurrency, "Estorno falha validação largada")
                MtaRaceIntegrations.notify(
                    p,
                    string.format("Você foi removido na largada por não atender aos requisitos (veículo ou item %d).", ticketCfg.itemId),
                    "error"
                )
            end
            run.totalPot = math.max(0, run.totalPot - run.entryFee)
            clearPlayerRaceState(p)
        end
    end

    run.participants = ready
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
    positionVehiclesOnGrid(run)

    MtaRaceDB.exec("UPDATE mta_race_runs SET status = 'running', total_pot = ?, started_at = NOW() WHERE id = ?", run.totalPot, run.id)

    local clientCircuitPayload = {
        runId = run.id,
        circuitId = run.circuit.id,
        name = run.circuit.name,
        mode = run.circuit.mode,
        laps = run.circuit.laps,
        timeLimitSec = run.circuit.timeLimitSec,
        countdownSec = MtaRaceConfig.Race.countdownSec,
        checkpoints = run.circuit.checkpoints,
        startGrid = run.circuit.startGrid,
    }

    for _, pData in ipairs(run.participants) do
        triggerClientEvent(pData.player, "mta_racing:startClientRace", pData.player, clientCircuitPayload)
    end

    run.countdownTimer = setTimer(function()
        beginActiveRace(run)
    end, MtaRaceConfig.Race.countdownSec * 1000, 1)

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

    if countActiveRacers(run) == 0 then
        concludeRun(run.id)
        return
    end
    broadcastProgress(run)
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

local function getMinServerPathDistance(pData, vx, vy, vz, cp)
    local bestDist, bestDz = MtaRaceUtils.getClosestDistanceToSegment2D(nil, nil, nil, vx, vy, vz, cp.x, cp.y, cp.z)

    local candidates = { pData.currServerPos, pData.prevServerPos }
    for _, origin in ipairs(candidates) do
        if origin then
            local d, dz = MtaRaceUtils.getClosestDistanceToSegment2D(origin.x, origin.y, origin.z, vx, vy, vz, cp.x, cp.y, cp.z)
            if d < bestDist then
                bestDist = d
                bestDz = dz
            end
        end
    end
    return bestDist, bestDz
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
    if getPedOccupiedVehicle(player) ~= pData.vehicle or (Config.Race.requireDriverSeat and getPedOccupiedVehicleSeat(player) ~= 0) then
        return
    end
    if tonumber(cpIndex) ~= pData.currentCp then
        return
    end

    local cp = run.circuit.checkpoints[cpIndex]
    if not cp then
        return
    end

    local raceCfg = Config.Race
    local vx, vy, vz = getElementPosition(pData.vehicle)
    local speed = getVehicleSpeedKmh(pData.vehicle)
    local speedMps = speed / 3.6
    local cpRadius = tonumber(cp.radius) or raceCfg.checkpointRadius
    local allowedDist = math.min(
        raceCfg.maxServerValidationRadius or 90.0,
        cpRadius + (raceCfg.checkpointHitPadding or 2.0) + (raceCfg.checkpointTolerance or 12.0) + (speedMps * (raceCfg.serverSyncWindowSec or 0.65))
    )
    local maxDz = (raceCfg.checkpointMaxHeightDiff or 14.0) * 1.5

    local bestDist, bestDz = getMinServerPathDistance(pData, vx, vy, vz, cp)
    if bestDist > allowedDist or bestDz > maxDz then
        return
    end

    pData.prevServerPos = pData.currServerPos or { x = vx, y = vy, z = vz }
    pData.currServerPos = { x = vx, y = vy, z = vz }

    if speed > (pData.topSpeedKmh or 0) then
        pData.topSpeedKmh = math.floor(speed * 10 + 0.5) / 10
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
                cleanupParticipantRuntime(run, pData)
            end
            MtaRaceBetting.refundAll(runId)
            MtaRaceDB.exec("UPDATE mta_race_runs SET status = 'cancelled', ended_at = NOW() WHERE id = ?", runId)
        end
    end
    activeRuns = {}
    playerRunMap = {}
    vehicleRunMap = {}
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

    markParticipantOutOfVehicle(run, pData, false)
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
    if not pData or pData.state ~= "racing" or isPlayerInParticipantSeat(pData) then
        return
    end

    markParticipantOutOfVehicle(run, pData, true)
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
        markParticipantReturnedToVehicle(run, pData)
    end
end)
