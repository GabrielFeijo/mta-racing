MtaRaceUtils = {}

function MtaRaceUtils.isFiniteNumber(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function MtaRaceUtils.sanitizeNumber(value, minVal, maxVal, fallback)
    local num = tonumber(value)
    if not MtaRaceUtils.isFiniteNumber(num) then
        return fallback
    end
    if minVal and num < minVal then
        return minVal
    end
    if maxVal and num > maxVal then
        return maxVal
    end
    return num
end

function MtaRaceUtils.clamp(value, minVal, maxVal)
    local num = tonumber(value)
    if not MtaRaceUtils.isFiniteNumber(num) then
        return minVal
    end
    if num < minVal then
        return minVal
    end
    if num > maxVal then
        return maxVal
    end
    return num
end

function MtaRaceUtils.trim(text)
    if type(text) ~= "string" then
        return ""
    end
    return (text:match("^%s*(.-)%s*$")) or ""
end

function MtaRaceUtils.utf8Sub(text, maxBytes)
    if type(text) ~= "string" then
        return ""
    end
    if not maxBytes or maxBytes <= 0 then
        return ""
    end
    if #text <= maxBytes then
        return text
    end
    local cut = maxBytes
    while cut > 0 do
        local b = string.byte(text, cut + 1)
        if not b or b < 0x80 or b >= 0xC0 then
            break
        end
        cut = cut - 1
    end
    return text:sub(1, cut)
end

function MtaRaceUtils.stripColorCodes(text)
    if type(text) ~= "string" then
        return ""
    end
    return (text:gsub("#%x%x%x%x%x%x", ""))
end

function MtaRaceUtils.formatDurationMs(ms)
    local totalMs = math.max(0, math.floor(tonumber(ms) or 0))
    local minutes = math.floor(totalMs / 60000)
    local seconds = math.floor((totalMs % 60000) / 1000)
    local millis = totalMs % 1000
    return string.format("%02d:%02d.%03d", minutes, seconds, millis)
end

function MtaRaceUtils.getDistance2D(x1, y1, x2, y2)
    local dx = (tonumber(x2) or 0) - (tonumber(x1) or 0)
    local dy = (tonumber(y2) or 0) - (tonumber(y1) or 0)
    return math.sqrt(dx * dx + dy * dy)
end

function MtaRaceUtils.calculatePathDistanceKm(points, isLoop)
    if type(points) ~= "table" or #points < 2 then
        return 0
    end

    local meters = 0
    for i = 1, #points - 1 do
        local a = points[i]
        local b = points[i + 1]
        meters = meters + getDistanceBetweenPoints3D(a.x, a.y, a.z, b.x, b.y, b.z)
    end

    if isLoop then
        local first = points[1]
        local last = points[#points]
        meters = meters + getDistanceBetweenPoints3D(last.x, last.y, last.z, first.x, first.y, first.z)
    end

    return math.floor((meters / 1000) * 100 + 0.5) / 100
end

function MtaRaceUtils.isVehicleEligible(vehicle)
    if not isElement(vehicle) or getElementType(vehicle) ~= "vehicle" then
        return false, "Você precisa estar dentro de um veículo."
    end
    if isVehicleBlown(vehicle) then
        return false, "Este veículo está destruído."
    end

    local vType = getVehicleType(vehicle)
    if not Config.AllowedVehicleTypes[vType] then
        return false, "Apenas carros e motos podem competir."
    end

    local model = getElementModel(vehicle)
    if Config.BlockedVehicleModels[model] then
        return false, "Este modelo de veículo não é permitido em rachas."
    end

    return true
end

function MtaRaceUtils.getVehicleEnginePercent(vehicle)
    if not isElement(vehicle) or getElementType(vehicle) ~= "vehicle" then
        return 100, 1000
    end
    local rawHealth = MtaRaceUtils.clamp(tonumber(getElementHealth(vehicle)) or 1000, 250, 1000)
    local enginePct = math.floor(MtaRaceUtils.clamp((rawHealth - 250) / 7.5, 0, 100) + 0.5)
    return enginePct, math.floor(rawHealth)
end

function MtaRaceUtils.getVehicleRealStats(vehicle)
    if not isElement(vehicle) or getElementType(vehicle) ~= "vehicle" then
        return { engine = 100, tires = 100, fuel = 100, health = 1000 }
    end

    local enginePct, rawHealth = MtaRaceUtils.getVehicleEnginePercent(vehicle)

    local fl, rl, fr, rr = getVehicleWheelStates(vehicle)
    local tiresPct
    if getVehicleType(vehicle) == "Bike" then
        local intactWheels = 0
        if fl == 0 then intactWheels = intactWheels + 1 end
        if rl == 0 then intactWheels = intactWheels + 1 end
        tiresPct = intactWheels * 50
    else
        local intactWheels = 0
        if fl == 0 then intactWheels = intactWheels + 1 end
        if rl == 0 then intactWheels = intactWheels + 1 end
        if fr == 0 then intactWheels = intactWheels + 1 end
        if rr == 0 then intactWheels = intactWheels + 1 end
        tiresPct = intactWheels * 25
    end

    local rawFuel = tonumber(getElementData(vehicle, "veh:fuel"))
    local fuelPct = MtaRaceUtils.isFiniteNumber(rawFuel) and math.floor(MtaRaceUtils.clamp(rawFuel, 0, 100) + 0.5) or 100

    return {
        engine = enginePct,
        tires = tiresPct,
        fuel = fuelPct,
        health = rawHealth,
    }
end

function MtaRaceUtils.vehicleSupportsSeatbelt(vehicle)
    if not isElement(vehicle) or getElementType(vehicle) ~= "vehicle" then
        return false
    end
    local beltTypes = Config.Race.seatbeltVehicleTypes
    return type(beltTypes) == "table" and beltTypes[getVehicleType(vehicle)] == true
end

function MtaRaceUtils.isSeatbeltFastened(player, vehicle)
    if not isElement(player) or not MtaRaceUtils.vehicleSupportsSeatbelt(vehicle) then
        return false
    end
    local key = Config.Race.seatbeltElementData or "veh:seatbelt"
    return getElementData(player, key) == true
end

function MtaRaceUtils.isPlayerInIllegalRace(player)
    if not isElement(player) then
        return false
    end
    local activeRunId = getElementData(player, "mta_race:activeRunId")
    return activeRunId ~= false and activeRunId ~= nil
end

function MtaRaceUtils.getClosestDistanceToSegment2D(ax, ay, az, bx, by, bz, px, py, pz)
    if not ax or not ay or not az then
        return MtaRaceUtils.getDistance2D(px, py, bx, by), math.abs(pz - bz)
    end

    local abx = bx - ax
    local aby = by - ay
    local abz = bz - az
    local lenSq = (abx * abx) + (aby * aby)

    local t = 0
    if lenSq > 0.0001 then
        t = ((px - ax) * abx + (py - ay) * aby) / lenSq
        t = MtaRaceUtils.clamp(t, 0, 1)
    end

    local cx = ax + t * abx
    local cy = ay + t * aby
    local cz = az + t * abz

    return MtaRaceUtils.getDistance2D(px, py, cx, cy), math.abs(pz - cz)
end

function MtaRaceUtils.getEffectiveMinPlayers(circuit)
    local raceCfg = Config.Race
    if raceCfg.useGlobalMinPlayers then
        return MtaRaceUtils.sanitizeNumber(raceCfg.minPlayers, raceCfg.minCircuitPlayers, raceCfg.maxCircuitPlayers, 1)
    end
    local raw = circuit and circuit.minPlayers or raceCfg.defaultMinPlayers
    return MtaRaceUtils.sanitizeNumber(raw, raceCfg.minCircuitPlayers, raceCfg.maxCircuitPlayers, raceCfg.defaultMinPlayers)
end

function MtaRaceUtils.getVehicleChassisReach(vehicle)
    if not isElement(vehicle) or type(getElementBoundingBox) ~= "function" then
        return 1.5
    end
    local minX, minY, _, maxX, maxY = getElementBoundingBox(vehicle)
    if not minX or not maxX or not minY or not maxY then
        return 1.5
    end
    local halfWidth = math.max(math.abs(minX), math.abs(maxX))
    local halfLength = math.max(math.abs(minY), math.abs(maxY))
    return MtaRaceUtils.clamp((halfWidth + halfLength) * 0.45, 1.0, 3.8)
end

function getVehicleRealStats(vehicle)
    return MtaRaceUtils.getVehicleRealStats(vehicle)
end

function isPlayerInIllegalRace(player)
    return MtaRaceUtils.isPlayerInIllegalRace(player)
end
