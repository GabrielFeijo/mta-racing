MtaRacePolice = {}

local trackedRuns = {}

local function getOnlinePoliceOfficers()
    local officers = {}
    for _, player in ipairs(getElementsByType("player")) do
        if MtaRaceIntegrations.isPoliceOnDuty(player) then
            table.insert(officers, player)
        end
    end
    return officers
end

local function refreshBlipVisibilityForPolice(blip, officers)
    if not isElement(blip) then
        return
    end
    setElementVisibleTo(blip, root, false)
    for _, officer in ipairs(officers) do
        setElementVisibleTo(blip, officer, true)
    end
end

local function pulseRunRadars(runId)
    local tracking = trackedRuns[runId]
    if not tracking then
        return
    end

    local officers = getOnlinePoliceOfficers()
    for player, blip in pairs(tracking.racerBlips) do
        if not isElement(player) or not isElement(blip) then
            if isElement(blip) then
                destroyElement(blip)
            end
            tracking.racerBlips[player] = nil
        else
            local x, y, z = getElementPosition(player)
            setElementPosition(blip, x, y, z)
            setElementDimension(blip, getElementDimension(player))
            setElementInterior(blip, getElementInterior(player))
            refreshBlipVisibilityForPolice(blip, officers)
            triggerClientEvent(player, "mta_racing:radarPulsePing", player)
        end
    end
end

local function createRacerBlip(player)
    local x, y, z = getElementPosition(player)
    local vehicle = getPedOccupiedVehicle(player)
    local vehLabel = isElement(vehicle) and MtaRaceIntegrations.getVehicleDisplayName(getElementModel(vehicle)) or "Veículo Suspeito"
    local cfg = Config.Police

    local blip = createBlip(x, y, z, cfg.blipIcon, cfg.blipSize or 2, cfg.blipColor[1], cfg.blipColor[2], cfg.blipColor[3], cfg.blipColor[4], 10, cfg.blipVisibleDistance or 6000)
    setElementVisibleTo(blip, root, false)
    setElementData(blip, "blipName", "Racha Ilegal (" .. vehLabel .. ")")
    setElementData(blip, "blip:maxVisible", true)
    return blip
end

function MtaRacePolice.startTrackingRun(runId, circuitName, participants, onAlertedCallback)
    if not Config.Police.enabled then
        return
    end
    MtaRacePolice.stopTrackingRun(runId)

    local tracking = {
        circuitName = circuitName,
        racerBlips = {},
        alertTimer = nil,
        pulseTimer = nil,
    }
    trackedRuns[runId] = tracking

    tracking.alertTimer = setTimer(function()
        local current = trackedRuns[runId]
        if not current then
            return
        end

        local activePlayers = {}
        for _, pData in ipairs(participants) do
            local racer = pData.player
            if isElement(racer) and MtaRaceUtils.isPlayerInIllegalRace(racer) then
                current.racerBlips[racer] = createRacerBlip(racer)
                table.insert(activePlayers, racer)
            end
        end

        if #activePlayers == 0 then
            MtaRacePolice.stopTrackingRun(runId)
            return
        end

        local leadRacer = activePlayers[1]
        local lx, ly, lz = getElementPosition(leadRacer)
        local zoneName = getZoneName(lx, ly, lz)
        local cityName = getZoneName(lx, ly, lz, true)
        local officers = getOnlinePoliceOfficers()

        for _, officer in ipairs(officers) do
            MtaRaceIntegrations.alertPoliceUnit(officer, leadRacer, circuitName, #activePlayers, zoneName, cityName)
        end

        pulseRunRadars(runId)
        current.pulseTimer = setTimer(pulseRunRadars, MtaRaceConfig.Police.radarPulseIntervalMs, 0, runId)

        if onAlertedCallback then
            onAlertedCallback()
        end
    end, MtaRaceConfig.Police.alertDelayMs, 1)
end

function MtaRacePolice.removeRacerFromRun(runId, player)
    local tracking = trackedRuns[runId]
    if not tracking then
        return
    end

    local blip = tracking.racerBlips[player]
    if isElement(blip) then
        destroyElement(blip)
    end
    tracking.racerBlips[player] = nil
end

function MtaRacePolice.stopTrackingRun(runId)
    local tracking = trackedRuns[runId]
    if not tracking then
        return
    end

    if isTimer(tracking.alertTimer) then
        killTimer(tracking.alertTimer)
    end
    if isTimer(tracking.pulseTimer) then
        killTimer(tracking.pulseTimer)
    end

    for _, blip in pairs(tracking.racerBlips) do
        if isElement(blip) then
            destroyElement(blip)
        end
    end

    trackedRuns[runId] = nil
end

function MtaRacePolice.stopAll()
    for runId in pairs(trackedRuns) do
        MtaRacePolice.stopTrackingRun(runId)
    end
end
