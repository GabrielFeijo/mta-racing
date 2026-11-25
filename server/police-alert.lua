MtaRacePolice = {}

local trackedRuns = {}

local function getOnlinePoliceSet()
    local officers = {}
    local officerSet = {}
    for _, player in ipairs(getElementsByType("player")) do
        if MtaRaceIntegrations.isPoliceOnDuty(player) then
            table.insert(officers, player)
            officerSet[player] = true
        end
    end
    return officers, officerSet
end

local function syncBlipVisibilityForPolice(tracking, officerSet)
    local toAdd = {}
    local toRemove = {}

    for officer in pairs(officerSet) do
        if not tracking.visibleOfficers[officer] then
            table.insert(toAdd, officer)
        end
    end

    for oldOfficer in pairs(tracking.visibleOfficers) do
        if not officerSet[oldOfficer] then
            table.insert(toRemove, oldOfficer)
        end
    end

    if #toAdd == 0 and #toRemove == 0 then
        return
    end

    for _, blip in pairs(tracking.racerBlips) do
        if isElement(blip) then
            for _, officer in ipairs(toAdd) do
                setElementVisibleTo(blip, officer, true)
            end
            for _, oldOfficer in ipairs(toRemove) do
                if isElement(oldOfficer) then
                    setElementVisibleTo(blip, oldOfficer, false)
                end
            end
        end
    end

    tracking.visibleOfficers = officerSet
end

local function pulseRunRadars(runId)
    local tracking = trackedRuns[runId]
    if not tracking then
        return
    end

    local officers, officerSet = getOnlinePoliceSet()
    local hasOfficers = #officers > 0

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
            if hasOfficers then
                triggerClientEvent(player, "mta_racing:radarPulsePing", player)
            end
        end
    end

    if next(tracking.racerBlips) == nil then
        MtaRacePolice.stopTrackingRun(runId)
        return
    end

    syncBlipVisibilityForPolice(tracking, officerSet)
end

local function createRacerBlip(player)
    local x, y, z = getElementPosition(player)
    local vehicle = getPedOccupiedVehicle(player)
    local vehLabel = isElement(vehicle) and MtaRaceIntegrations.getVehicleDisplayName(getElementModel(vehicle)) or "Veículo Suspeito"
    local cfg = Config.Police

    local blip = createBlip(
        x, y, z,
        cfg.blipIcon,
        cfg.blipSize or 2,
        cfg.blipColor[1], cfg.blipColor[2], cfg.blipColor[3], cfg.blipColor[4],
        10,
        cfg.blipVisibleDistance or 6000
    )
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
        visibleOfficers = {},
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
            if isElement(racer) and tonumber(getElementData(racer, "mta_race:activeRunId")) == runId then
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
        local officers = getOnlinePoliceSet()

        for _, officer in ipairs(officers) do
            MtaRaceIntegrations.alertPoliceUnit(officer, leadRacer, circuitName, #activePlayers, zoneName, cityName)
        end

        pulseRunRadars(runId)
        current.pulseTimer = setTimer(pulseRunRadars, Config.Police.radarPulseIntervalMs, 0, runId)

        if onAlertedCallback then
            onAlertedCallback()
        end
    end, Config.Police.alertDelayMs, 1)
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
