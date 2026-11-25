MtaRaceValidation = {}

local function getClosestServerPathDistance(pData, vx, vy, vz, cp)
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

local function getParticipantCpDistance(run, pData)
    local cp = run.circuit.checkpoints[pData.currentCp]
    if not cp then
        return 0
    end

    if pData.currServerPos then
        return MtaRaceUtils.getDistance2D(pData.currServerPos.x, pData.currServerPos.y, cp.x, cp.y)
    end
    if isElement(pData.vehicle) then
        local vx, vy = getElementPosition(pData.vehicle)
        return MtaRaceUtils.getDistance2D(vx, vy, cp.x, cp.y)
    end
    return 999999
end

function MtaRaceValidation.getVehicleSpeedKmh(vehicle)
    if not isElement(vehicle) then
        return 0
    end
    local vx, vy, vz = getElementVelocity(vehicle)
    return math.sqrt(vx * vx + vy * vy + vz * vz) * (Config.Race.speedUnitFactor or 187.5)
end

function MtaRaceValidation.isPlayerInParticipantSeat(pData)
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

function MtaRaceValidation.hasIntactTires(vehicle)
    if not isElement(vehicle) then
        return false
    end
    local fl, rl, fr, rr = getVehicleWheelStates(vehicle)
    if getVehicleType(vehicle) == "Bike" then
        return fl == 0 and rl == 0
    end
    return fl == 0 and rl == 0 and fr == 0 and rr == 0
end

function MtaRaceValidation.validateEntry(player, circuit, activePlayerRunMap, pendingCreations, skipMoneyCheck)
    local raceCfg = Config.Race
    local ticketCfg = Config.Ticket

    if not isElement(player) or not getElementData(player, "loggedin") then
        return false, "Jogador não autenticado."
    end
    if MtaRaceIntegrations.getPlayerCharId(player) <= 0 then
        return false, "Personagem inválido."
    end
    if activePlayerRunMap[player] or (pendingCreations and pendingCreations[player]) then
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
    if raceCfg.requireIntactTiresToJoin and not MtaRaceValidation.hasIntactTires(vehicle) then
        return false, "Seu veículo está com pneu furado."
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

function MtaRaceValidation.validateForStart(pData, circuit)
    local raceCfg = Config.Race
    local ticketCfg = Config.Ticket
    local player = pData and pData.player

    if not isElement(player) or not getElementData(player, "loggedin") then
        return false
    end
    if MtaRaceIntegrations.getPlayerCharId(player) <= 0 then
        return false
    end
    if raceCfg.blockPoliceFromJoining and MtaRaceIntegrations.isPoliceOnDuty(player) then
        return false
    end

    local vehicle = getPedOccupiedVehicle(player)
    if not isElement(vehicle) or not MtaRaceUtils.isVehicleEligible(vehicle) then
        return false
    end
    if raceCfg.requireDriverSeat and getPedOccupiedVehicleSeat(player) ~= 0 then
        return false
    end
    if getElementHealth(vehicle) < raceCfg.minHealthToJoin then
        return false
    end
    if raceCfg.requireIntactTiresToJoin and not MtaRaceValidation.hasIntactTires(vehicle) then
        return false
    end
    if ticketCfg.requiredAmount > 0 and MtaRaceIntegrations.getTicketCount(player) < ticketCfg.requiredAmount then
        return false
    end

    return true, vehicle
end

function MtaRaceValidation.computeParticipantRankings(run)
    local sorted = {}
    local distToNextCp = {}

    for _, pData in ipairs(run.participants) do
        table.insert(sorted, pData)
        distToNextCp[pData] = getParticipantCpDistance(run, pData)
    end

    local stateRank = { finished = 1, racing = 2, countdown = 3, lobby = 4, dnf = 5 }

    table.sort(sorted, function(a, b)
        local ra = stateRank[a.state] or 5
        local rb = stateRank[b.state] or 5
        if ra ~= rb then
            return ra < rb
        end

        if a.state == "finished" then
            if a.finishTimeMs ~= b.finishTimeMs then
                return a.finishTimeMs < b.finishTimeMs
            end
            return (a.charId or 0) < (b.charId or 0)
        end

        if a.currentLap ~= b.currentLap then
            return a.currentLap > b.currentLap
        end
        if a.currentCp ~= b.currentCp then
            return a.currentCp > b.currentCp
        end

        local da = distToNextCp[a] or 0
        local db = distToNextCp[b] or 0
        if da ~= db then
            return da < db
        end
        return (a.charId or 0) < (b.charId or 0)
    end)

    return sorted
end

function MtaRaceValidation.validateCheckpointHit(run, pData, cpIndex)
    if not isElement(pData.vehicle) or getPedOccupiedVehicle(pData.player) ~= pData.vehicle then
        return false
    end
    if getElementDimension(pData.vehicle) ~= 0 or getElementInterior(pData.vehicle) ~= 0 then
        return false
    end
    if Config.Race.requireDriverSeat and getPedOccupiedVehicleSeat(pData.player) ~= 0 then
        return false
    end

    local targetCp = tonumber(cpIndex)
    if not MtaRaceUtils.isFiniteNumber(targetCp) or targetCp ~= pData.currentCp then
        return false
    end

    local raceCfg = Config.Race
    local nowTick = getTickCount()
    local minIntervalMs = raceCfg.minCheckpointIntervalMs or 350
    if pData.lastCpTick and (nowTick - pData.lastCpTick) < minIntervalMs then
        return false
    end

    local cp = run.circuit.checkpoints[targetCp]
    if not cp then
        return false
    end

    local vx, vy, vz = getElementPosition(pData.vehicle)
    local speed = MtaRaceValidation.getVehicleSpeedKmh(pData.vehicle)
    local speedMps = speed / 3.6
    local cpRadius = tonumber(cp.radius) or raceCfg.checkpointRadius
    local allowedDist = math.min(
        raceCfg.maxServerValidationRadius or 55.0,
        cpRadius + (raceCfg.checkpointHitPadding or 2.0) + (raceCfg.checkpointTolerance or 8.0) + (speedMps * (raceCfg.serverSyncWindowSec or 0.45))
    )
    local maxDz = (raceCfg.checkpointMaxHeightDiff or 14.0) * 1.5

    local bestDist, bestDz = getClosestServerPathDistance(pData, vx, vy, vz, cp)
    if bestDist > allowedDist or bestDz > maxDz then
        return false
    end

    pData.lastCpTick = nowTick
    pData.prevServerPos = pData.currServerPos or { x = vx, y = vy, z = vz }
    pData.currServerPos = { x = vx, y = vy, z = vz }

    if speed > (pData.topSpeedKmh or 0) then
        pData.topSpeedKmh = math.floor(speed * 10 + 0.5) / 10
    end

    return true
end
