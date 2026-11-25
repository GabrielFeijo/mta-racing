MtaRaceWorld = {}

local raceData = nil
local racePhase = "idle"
local currentCp = 1
local currentLap = 1
local activeColShape = nil
local activeBlip = nil
local nextBlip = nil
local countdownTimer = nil
local isPreRenderHooked = false
local isRenderHooked = false

local prevVehiclePos = { x = 0, y = 0, z = 0 }
local hasPrevVehiclePos = false
local awaitingAckCp = nil
local awaitingAckLap = nil
local awaitingRetryCount = 0
local lastHitSendTick = 0

local function getControlledVehicle()
    local vehicle = getPedOccupiedVehicle(localPlayer)
    if not isElement(vehicle) then
        return nil
    end
    if Config.Race.requireDriverSeat and getPedOccupiedVehicleSeat(localPlayer) ~= 0 then
        return nil
    end
    return vehicle
end

local function clearMarkersAndBlips()
    if isElement(activeColShape) then destroyElement(activeColShape) end
    if isElement(activeBlip) then destroyElement(activeBlip) end
    if isElement(nextBlip) then destroyElement(nextBlip) end
    activeColShape = nil
    activeBlip = nil
    nextBlip = nil
end

local function syncPrevPositionToVehicle()
    local vehicle = getControlledVehicle()
    if not vehicle then
        hasPrevVehiclePos = false
        return
    end
    local vx, vy, vz = getElementPosition(vehicle)
    prevVehiclePos.x = vx
    prevVehiclePos.y = vy
    prevVehiclePos.z = vz
    hasPrevVehiclePos = true
end

local function computeClientHitRadius(cp, vehicle)
    local baseRadius = tonumber(cp.radius) or Config.Race.checkpointRadius
    local padding = Config.Race.checkpointHitPadding or 2.0
    local chassisReach = Config.Race.checkpointUseVehicleBounds and MtaRaceUtils.getVehicleChassisReach(vehicle) or 0
    return baseRadius + padding + chassisReach
end

local function getCheckpointAtStep(stepOffset)
    if not raceData or not raceData.checkpoints or #raceData.checkpoints == 0 then
        return nil, false
    end

    local cps = raceData.checkpoints
    local totalCps = #cps
    local targetCp = currentCp + stepOffset
    local targetLap = currentLap

    while targetCp > totalCps do
        if raceData.mode == "circuit" and targetLap < raceData.laps then
            targetLap = targetLap + 1
            targetCp = targetCp - totalCps
        else
            return nil, false
        end
    end

    if targetCp < 1 then
        if raceData.mode == "circuit" and currentLap > 1 then
            return cps[totalCps], false
        end
        return nil, false
    end

    local isFinal = (targetCp == totalCps) and (raceData.mode ~= "circuit" or targetLap == raceData.laps)
    return cps[targetCp], isFinal
end

local function updateOrCreateActiveBlip(cp, isFinal, vis, blipDist)
    local cpColor = isFinal and MtaRaceTheme.color.ok or MtaRaceTheme.color.signal
    local r, g, b = cpColor[1], cpColor[2], cpColor[3]
    local blipIcon = isFinal and vis.finishBlipIcon or vis.checkpointBlipIcon
    local label = isFinal and "Linha de Chegada" or ("Checkpoint " .. currentCp)

    if isElement(activeBlip) then
        setElementPosition(activeBlip, cp.x, cp.y, cp.z)
        setBlipIcon(activeBlip, blipIcon)
        setBlipColor(activeBlip, r, g, b, 255)
        setElementData(activeBlip, "blipName", label, false)
        return
    end
    activeBlip = createBlip(cp.x, cp.y, cp.z, blipIcon, 2, r, g, b, 255, 5, blipDist)
    if isElement(activeBlip) then
        setElementData(activeBlip, "blipName", label, false)
        setElementData(activeBlip, "blip:maxVisible", true, false)
    end
end

local function updateOrCreateNextBlip(nextCp, vis, blipDist)
    if not nextCp then
        if isElement(nextBlip) then
            destroyElement(nextBlip)
            nextBlip = nil
        end
        return
    end
    local nc = vis.nextCheckpointBlipColor
    if isElement(nextBlip) then
        setElementPosition(nextBlip, nextCp.x, nextCp.y, nextCp.z)
        setBlipIcon(nextBlip, vis.checkpointBlipIcon)
        setBlipColor(nextBlip, nc[1], nc[2], nc[3], nc[4])
        return
    end
    nextBlip = createBlip(nextCp.x, nextCp.y, nextCp.z, vis.checkpointBlipIcon, 1, nc[1], nc[2], nc[3], nc[4], 1, blipDist)
end

local function spawnActiveCheckpoint()
    if isElement(activeColShape) then
        destroyElement(activeColShape)
        activeColShape = nil
    end
    if not raceData then
        clearMarkersAndBlips()
        return
    end

    local cp, isFinal = getCheckpointAtStep(0)
    if not cp then
        clearMarkersAndBlips()
        return
    end

    local vis = Config.WorldVisuals
    local raceCfg = Config.Race
    local blipDist = vis.blipVisibleDistance or 6000

    updateOrCreateActiveBlip(cp, isFinal, vis, blipDist)

    local hitRadius = computeClientHitRadius(cp, getControlledVehicle())
    local tubeHeight = (raceCfg.checkpointMaxHeightDiff or 14.0) + 4.0
    activeColShape = createColTube(cp.x, cp.y, cp.z - 3.0, hitRadius, tubeHeight)

    local nextCp = getCheckpointAtStep(1)
    updateOrCreateNextBlip(nextCp, vis, blipDist)

    syncPrevPositionToVehicle()
end

local function dispatchCheckpointHit(isRetryOnly)
    if racePhase ~= "running" or not raceData then
        return
    end

    local now = getTickCount()
    local retryMs = Config.Race.checkpointRetryIntervalMs or 150
    local samePending = (awaitingAckLap == currentLap and awaitingAckCp == currentCp)
    if samePending and (now - lastHitSendTick) < retryMs then
        return
    end
    if isRetryOnly then
        if not samePending then
            return
        end
        if awaitingRetryCount >= 10 then
            awaitingAckCp = nil
            awaitingAckLap = nil
            awaitingRetryCount = 0
            return
        end
        awaitingRetryCount = awaitingRetryCount + 1
    else
        awaitingRetryCount = samePending and (awaitingRetryCount + 1) or 0
    end

    awaitingAckLap = currentLap
    awaitingAckCp = currentCp
    lastHitSendTick = now

    triggerServerEvent("mta_racing:checkpointHit", localPlayer, currentCp)
end

local function onRacePreRender()
    if racePhase ~= "running" or not raceData then
        return
    end

    local vehicle = getControlledVehicle()
    if not vehicle then
        hasPrevVehiclePos = false
        return
    end

    local vx, vy, vz = getElementPosition(vehicle)
    local cp = raceData.checkpoints[currentCp]
    if cp then
        local ax, ay, az = vx, vy, vz
        if hasPrevVehiclePos then
            ax, ay, az = prevVehiclePos.x, prevVehiclePos.y, prevVehiclePos.z
        end

        local dist2D, dz = MtaRaceUtils.getClosestDistanceToSegment2D(ax, ay, az, vx, vy, vz, cp.x, cp.y, cp.z)
        local hitRadius = computeClientHitRadius(cp, vehicle)
        local maxHeightDiff = Config.Race.checkpointMaxHeightDiff or 14.0

        if dist2D <= hitRadius and dz <= maxHeightDiff then
            dispatchCheckpointHit(false)
        elseif awaitingAckLap == currentLap and awaitingAckCp == currentCp then
            dispatchCheckpointHit(true)
        end
    end

    prevVehiclePos.x = vx
    prevVehiclePos.y = vy
    prevVehiclePos.z = vz
    hasPrevVehiclePos = true
end

local function onRaceRenderWorld()
    if racePhase == "idle" or not raceData then
        return
    end

    local nowMs = getTickCount()
    local cx, cy, cz = getCameraMatrix()
    local cp, isFinal = getCheckpointAtStep(0)
    local nextCp = getCheckpointAtStep(1)
    local prevCp = getCheckpointAtStep(-1)

    if racePhase == "countdown" and raceData.startGrid then
        for idx, slot in ipairs(raceData.startGrid) do
            local d = getDistanceBetweenPoints3D(cx, cy, cz, slot.x, slot.y, slot.z)
            MtaRaceMarkers.drawGridBox(slot, idx, d, true, nowMs)
        end
    end

    if cp then
        local distToCp = getDistanceBetweenPoints3D(cx, cy, cz, cp.x, cp.y, cp.z)
        local radius = tonumber(cp.radius) or Config.Race.checkpointRadius
        MtaRaceMarkers.drawRaceCheckpoint(cp, nextCp, prevCp, isFinal, radius, distToCp, nowMs)
    end

    if racePhase == "running" and nextCp then
        local followingCp = getCheckpointAtStep(2)
        local distToNext = getDistanceBetweenPoints3D(cx, cy, cz, nextCp.x, nextCp.y, nextCp.z)
        MtaRaceMarkers.drawNextPreview(nextCp, followingCp, cp, distToNext, nowMs)
    end
end

local function activateRunningPhase()
    if not raceData or racePhase == "running" then
        return
    end
    if isTimer(countdownTimer) then
        killTimer(countdownTimer)
        countdownTimer = nil
    end

    racePhase = "running"
    syncPrevPositionToVehicle()
    playSoundFrontEnd(Config.WorldVisuals.countdownGoSound or 45)
    MtaRaceHud.setRunning()
end

addEventHandler("onClientColShapeHit", root, function(hitElement, matchingDimension)
    if source ~= activeColShape or not matchingDimension or racePhase ~= "running" then
        return
    end
    local vehicle = getControlledVehicle()
    if not vehicle then
        return
    end
    if hitElement ~= localPlayer and hitElement ~= vehicle then
        return
    end
    dispatchCheckpointHit(false)
end)

addEvent("mta_racing:startClientRace", true)
addEventHandler("mta_racing:startClientRace", root, function(payload)
    if MtaRaceUI then
        MtaRaceUI.close()
    end
    if MtaRaceBuilder and MtaRaceBuilder.isActive() then
        MtaRaceBuilder.cancel()
    end

    raceData = payload
    racePhase = "countdown"
    currentCp = 1
    currentLap = 1
    awaitingAckCp = nil
    awaitingAckLap = nil
    awaitingRetryCount = 0
    lastHitSendTick = 0

    if isTimer(countdownTimer) then
        killTimer(countdownTimer)
        countdownTimer = nil
    end

    if not isPreRenderHooked then
        addEventHandler("onClientPreRender", root, onRacePreRender)
        isPreRenderHooked = true
    end
    if not isRenderHooked then
        addEventHandler("onClientRender", root, onRaceRenderWorld)
        isRenderHooked = true
    end

    MtaRaceHud.startCountdown(payload.countdownSec, payload.laps, #payload.checkpoints, payload.timeLimitSec, payload.totalRacers)
    spawnActiveCheckpoint()
    playSoundFrontEnd(Config.WorldVisuals.countdownTickSound or 44)

    countdownTimer = setTimer(activateRunningPhase, (payload.countdownSec * 1000) + 450, 1)
end)

addEvent("mta_racing:raceGo", true)
addEventHandler("mta_racing:raceGo", root, function()
    activateRunningPhase()
end)

addEvent("mta_racing:advanceCheckpoint", true)
addEventHandler("mta_racing:advanceCheckpoint", root, function(nextLap, nextCp)
    if racePhase == "countdown" then
        activateRunningPhase()
    end
    awaitingAckCp = nil
    awaitingAckLap = nil
    awaitingRetryCount = 0
    lastHitSendTick = 0
    currentLap = nextLap
    currentCp = nextCp
    playSoundFrontEnd(Config.WorldVisuals.checkpointHitSound or 43)
    spawnActiveCheckpoint()
    MtaRaceHud.updateProgress(currentLap, currentCp)
end)

addEvent("mta_racing:raceProgress", true)
addEventHandler("mta_racing:raceProgress", root, function(progress)
    if not raceData or not progress or progress.runId ~= raceData.runId or not progress.standings then
        return
    end
    local myCharId = tonumber(getElementData(localPlayer, "char:id")) or 0
    local myPos = 1
    for _, row in ipairs(progress.standings) do
        if row.charId == myCharId then
            myPos = row.position
            break
        end
    end
    MtaRaceHud.updateProgress(currentLap, currentCp, myPos, #progress.standings, progress.remainingMs)
end)

addEvent("mta_racing:stopClientRace", true)
addEventHandler("mta_racing:stopClientRace", root, function()
    if racePhase == "running" and raceData and raceData.checkpoints then
        local totalCps = #raceData.checkpoints
        local totalLaps = raceData.mode == "circuit" and (raceData.laps or 1) or 1
        if currentLap == totalLaps and currentCp == totalCps and awaitingAckCp == totalCps then
            playSoundFrontEnd(Config.WorldVisuals.checkpointHitSound or 43)
        end
    end

    if isTimer(countdownTimer) then
        killTimer(countdownTimer)
        countdownTimer = nil
    end
    if isPreRenderHooked then
        removeEventHandler("onClientPreRender", root, onRacePreRender)
        isPreRenderHooked = false
    end
    if isRenderHooked then
        removeEventHandler("onClientRender", root, onRaceRenderWorld)
        isRenderHooked = false
    end
    clearMarkersAndBlips()
    raceData = nil
    racePhase = "idle"
    hasPrevVehiclePos = false
    awaitingAckCp = nil
    awaitingAckLap = nil
    awaitingRetryCount = 0
    lastHitSendTick = 0
    MtaRaceHud.stop()
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if isPreRenderHooked then
        removeEventHandler("onClientPreRender", root, onRacePreRender)
        isPreRenderHooked = false
    end
    if isRenderHooked then
        removeEventHandler("onClientRender", root, onRaceRenderWorld)
        isRenderHooked = false
    end
    clearMarkersAndBlips()
end)
