MtaRaceGrid = {}

local function getAbandonNoticeMessage(ejectionMode, grace)
    if ejectionMode == "seatbelt" then
        return string.format("Você foi ejetado por estar sem cinto! Volte ao veículo em %ds ou será desclassificado!", grace)
    end
    if ejectionMode == "moto" then
        return string.format("Você foi arremessado do veículo! Volte em %ds ou será desclassificado!", grace)
    end
    return string.format("Volte para o veículo em %ds ou será desclassificado!", grace)
end

function MtaRaceGrid.clearAbandonState(pData, skipClientReset)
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

function MtaRaceGrid.markOutOfVehicle(run, pData, wasEjected, onTimeoutCallback)
    if not run or run.status ~= "running" or not pData or pData.state ~= "racing" then
        return
    end
    if pData.outOfVehicle or not isElement(pData.player) then
        return
    end

    local raceCfg = Config.Race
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
            if onTimeoutCallback then
                onTimeoutCallback(player, "dnf_abandoned")
            end
        end
    end, grace * 1000, 1)
end

function MtaRaceGrid.markReturnedToVehicle(run, pData)
    if not run or not pData or not pData.outOfVehicle then
        return
    end

    MtaRaceGrid.clearAbandonState(pData, false)
    if isElement(pData.vehicle) then
        local vx, vy, vz = getElementPosition(pData.vehicle)
        pData.prevServerPos = { x = vx, y = vy, z = vz }
        pData.currServerPos = { x = vx, y = vy, z = vz }
    end
    if isElement(pData.player) then
        MtaRaceIntegrations.notify(pData.player, "Você retornou ao veículo! Continue a corrida.", "info")
    end
end

function MtaRaceGrid.positionVehiclesOnGrid(run)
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

        setElementDimension(pData.vehicle, 0)
        setElementInterior(pData.vehicle, 0)
        if isElement(pData.player) then
            setElementDimension(pData.player, 0)
            setElementInterior(pData.player, 0)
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

function MtaRaceGrid.sampleRunPositions(run, onEliminateCallback)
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

                local speed = MtaRaceValidation.getVehicleSpeedKmh(pData.vehicle)
                if speed > (pData.topSpeedKmh or 0) then
                    pData.topSpeedKmh = math.floor(speed * 10 + 0.5) / 10
                end

                if MtaRaceValidation.isPlayerInParticipantSeat(pData) then
                    if pData.outOfVehicle then
                        MtaRaceGrid.markReturnedToVehicle(run, pData)
                    end
                elseif not pData.outOfVehicle then
                    local beltOff = MtaRaceUtils.vehicleSupportsSeatbelt(pData.vehicle)
                        and not MtaRaceUtils.isSeatbeltFastened(pData.player, pData.vehicle)
                    MtaRaceGrid.markOutOfVehicle(run, pData, beltOff, onEliminateCallback)
                end
            end
        end
    end

    for _, player in ipairs(missingVehiclePlayers) do
        if isElement(player) and onEliminateCallback then
            onEliminateCallback(player, "dnf_exploded")
        end
    end
end
