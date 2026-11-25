MtaRaceCircuits = {}

local circuitsCache = {}

local function hydrateCircuitRow(row)
    local checkpoints = fromJSON(row.checkpoints_json or "[]") or {}
    local startGrid = fromJSON(row.start_grid_json or "[]") or {}
    local raceCfg = Config.Race
    local currencyCfg = Config.Currency

    local circuit = {
        id = tonumber(row.id),
        name = tostring(row.name),
        description = tostring(row.description or ""),
        mode = row.mode == "circuit" and "circuit" or "sprint",
        laps = tonumber(row.laps) or raceCfg.defaultLaps,
        timeLimitSec = tonumber(row.time_limit_sec) or raceCfg.defaultTimeLimitSec,
        minPlayers = tonumber(row.min_players) or raceCfg.defaultMinPlayers,
        maxPlayers = tonumber(row.max_players) or raceCfg.defaultMaxPlayers,
        entryFee = tonumber(row.entry_fee) or currencyCfg.defaultEntryFee,
        entryCurrency = row.entry_currency == "dirty" and "dirty" or (row.entry_currency == "clean" and "clean" or currencyCfg.defaultEntryCurrency),
        payoutCurrency = row.payout_currency == "clean" and "clean" or (row.payout_currency == "dirty" and "dirty" or currencyCfg.defaultPayoutCurrency),
        checkpoints = checkpoints,
        startGrid = startGrid,
        distanceKm = tonumber(row.distance_km) or 0,
        creatorCharId = tonumber(row.creator_char_id) or 0,
        creatorName = tostring(row.creator_name or "Sistema"),
        isActive = tonumber(row.is_active) == 1,
    }
    circuit.effectiveMinPlayers = MtaRaceUtils.getEffectiveMinPlayers(circuit)
    return circuit
end

local function sanitizePointsList(rawPoints, isGrid, maxPoints)
    if type(rawPoints) ~= "table" then
        return {}, false
    end

    if maxPoints and #rawPoints > maxPoints then
        return nil, true
    end

    local clean = {}
    for _, pt in ipairs(rawPoints) do
        if type(pt) == "table" then
            local x, y, z = tonumber(pt.x), tonumber(pt.y), tonumber(pt.z)
            if MtaRaceUtils.isFiniteNumber(x) and MtaRaceUtils.isFiniteNumber(y) and MtaRaceUtils.isFiniteNumber(z)
                and x >= -4000 and x <= 4000 and y >= -4000 and y <= 4000 and z >= -200 and z <= 1500 then
                if isGrid then
                    local rot = tonumber(pt.rot)
                    table.insert(clean, {
                        x = math.floor(x * 1000 + 0.5) / 1000,
                        y = math.floor(y * 1000 + 0.5) / 1000,
                        z = math.floor(z * 1000 + 0.5) / 1000,
                        rot = MtaRaceUtils.isFiniteNumber(rot) and ((rot % 360 + 360) % 360) or 0,
                    })
                else
                    table.insert(clean, {
                        x = math.floor(x * 1000 + 0.5) / 1000,
                        y = math.floor(y * 1000 + 0.5) / 1000,
                        z = math.floor(z * 1000 + 0.5) / 1000,
                        radius = MtaRaceUtils.sanitizeNumber(pt.radius, Config.Race.minCheckpointRadius, Config.Race.maxCheckpointRadius, Config.Race.checkpointRadius),
                    })
                end
            end
        end
    end
    return clean, false
end

local function buildStarterCircuitTable(id, starter, distKm)
    local circuit = {
        id = id,
        name = starter.name,
        description = starter.description,
        mode = starter.mode,
        laps = starter.laps or 1,
        timeLimitSec = starter.timeLimitSec,
        minPlayers = starter.minPlayers or Config.Race.defaultMinPlayers,
        maxPlayers = starter.maxPlayers or Config.Race.defaultMaxPlayers,
        entryFee = starter.entryFee,
        entryCurrency = starter.entryCurrency,
        payoutCurrency = starter.payoutCurrency,
        checkpoints = starter.checkpoints,
        startGrid = starter.startGrid,
        distanceKm = distKm,
        creatorCharId = 0,
        creatorName = "Sistema",
        isActive = true,
    }
    circuit.effectiveMinPlayers = MtaRaceUtils.getEffectiveMinPlayers(circuit)
    return circuit
end

local function buildAutoAlignedGrid(checkpoints, maxSlots)
    local first = checkpoints[1]
    if not first then
        return {}
    end

    local second = checkpoints[2]
    local rot = 0
    if second then
        rot = (math.deg(math.atan2(-(second.x - first.x), second.y - first.y)) + 360) % 360
    end

    local rad = math.rad(rot)
    local fwdX, fwdY = -math.sin(rad), math.cos(rad)
    local rightX, rightY = math.cos(rad), math.sin(rad)
    local sideOffset = 1.55
    local rowSpacing = Config.Race.gridSpacingRow or 6.5
    local leadBack = 14.0
    local count = tonumber(maxSlots) or Config.Race.defaultMaxPlayers or 8
    local grid = {}

    for idx = 1, count do
        local row = math.floor((idx - 1) / 2)
        local colSign = (idx % 2 == 1) and -1 or 1
        local back = leadBack + (row * rowSpacing)
        local gx = math.floor((first.x - fwdX * back + rightX * (colSign * sideOffset)) * 100 + 0.5) / 100
        local gy = math.floor((first.y - fwdY * back + rightY * (colSign * sideOffset)) * 100 + 0.5) / 100
        local gz = math.floor(first.z * 100 + 0.5) / 100
        table.insert(grid, {
            x = gx,
            y = gy,
            z = gz,
            rot = math.floor(rot * 10 + 0.5) / 10,
        })
    end
    return grid
end

local function collectSystemTracks(rows)
    local list = {}
    local byName = {}
    if not rows or #rows == 0 then
        return list, byName, false
    end

    for _, row in ipairs(rows) do
        local hydrated = hydrateCircuitRow(row)
        circuitsCache[hydrated.id] = hydrated
        if hydrated.creatorCharId == 0 then
            table.insert(list, hydrated)
            byName[hydrated.name] = hydrated
        end
    end

    table.sort(list, function(a, b) return a.id < b.id end)
    return list, byName, true
end

local function assignStarterSlots(systemTracksList, systemTracksByName)
    local usedSystemIds = {}
    local assignments = {}

    for idx, starter in ipairs(Config.StarterCircuits) do
        local match = systemTracksByName[starter.name]
        if match and not usedSystemIds[match.id] then
            assignments[idx] = match
            usedSystemIds[match.id] = true
        end
    end

    return assignments, usedSystemIds
end

local function deactivateOrphanSystemTracks(systemTracksList, usedSystemIds)
    for _, sysTrack in ipairs(systemTracksList) do
        if not usedSystemIds[sysTrack.id] and sysTrack.isActive then
            sysTrack.isActive = false
            MtaRaceDB.exec("UPDATE mta_race_circuits SET is_active = 0 WHERE id = ?", sysTrack.id)
        end
    end
end

local function upsertStarterCircuit(starter, existing, onAsyncInsertDone)
    local laps = starter.laps or 1
    local distKm = MtaRaceUtils.calculatePathDistanceKm(starter.checkpoints, starter.mode == "circuit") * laps
    local minPlayers = starter.minPlayers or Config.Race.defaultMinPlayers
    local maxPlayers = starter.maxPlayers or Config.Race.defaultMaxPlayers
    local cpJson = toJSON(starter.checkpoints)
    local gridJson = toJSON(starter.startGrid)

    if existing then
        MtaRaceDB.exec([[
            UPDATE mta_race_circuits
            SET name = ?, description = ?, mode = ?, laps = ?, time_limit_sec = ?, min_players = ?, max_players = ?,
                entry_fee = ?, entry_currency = ?, payout_currency = ?, checkpoints_json = ?, start_grid_json = ?,
                distance_km = ?, is_active = 1
            WHERE id = ?
        ]], starter.name, starter.description, starter.mode, laps, starter.timeLimitSec,
            minPlayers, maxPlayers, starter.entryFee, starter.entryCurrency, starter.payoutCurrency,
            cpJson, gridJson, distKm, existing.id)
        circuitsCache[existing.id] = buildStarterCircuitTable(existing.id, starter, distKm)
        return false
    end

    MtaRaceDB.insertAsync(function(ok, insertId)
        if ok and insertId then
            circuitsCache[insertId] = buildStarterCircuitTable(insertId, starter, distKm)
        end
        onAsyncInsertDone()
    end, [[
        INSERT INTO mta_race_circuits
        (name, description, mode, laps, time_limit_sec, min_players, max_players, entry_fee, entry_currency, payout_currency, checkpoints_json, start_grid_json, distance_km, creator_char_id, creator_name, is_active)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, 'Sistema', 1)
    ]], starter.name, starter.description, starter.mode, laps, starter.timeLimitSec,
        minPlayers, maxPlayers, starter.entryFee, starter.entryCurrency, starter.payoutCurrency,
        cpJson, gridJson, distKm)
    return true
end

local function seedStarterCircuitsIfEmpty(onReady)
    MtaRaceDB.query(function(rows)
        if not rows then
            if onReady then onReady() end
            return
        end

        local systemTracksList, systemTracksByName, hasAnyRow = collectSystemTracks(rows)
        local shouldSync = (not hasAnyRow) or Config.Race.syncStarterCircuitsOnStart
        if not shouldSync then
            if onReady then onReady() end
            return
        end

        local assignments, usedSystemIds = assignStarterSlots(systemTracksList, systemTracksByName)
        deactivateOrphanSystemTracks(systemTracksList, usedSystemIds)

        local pendingInserts = 0
        local function checkDone()
            if pendingInserts == 0 and onReady then
                onReady()
            end
        end

        for idx, starter in ipairs(Config.StarterCircuits) do
            local queuedInsert = upsertStarterCircuit(starter, assignments[idx], function()
                pendingInserts = pendingInserts - 1
                checkDone()
            end)
            if queuedInsert then
                pendingInserts = pendingInserts + 1
            end
        end

        checkDone()
    end, "SELECT * FROM mta_race_circuits ORDER BY id ASC")
end

local function normalizeCircuitPayload(payload)
    if type(payload) ~= "table" then
        return nil, "Dados do circuito inválidos."
    end

    local raceCfg = Config.Race
    local currencyCfg = Config.Currency
    local cleanedName = MtaRaceUtils.trim(MtaRaceUtils.stripColorCodes(tostring(payload.name or "")))
    local name = MtaRaceUtils.utf8Sub(cleanedName, raceCfg.maxCircuitNameLength)
    if #name < raceCfg.minCircuitNameLength then
        return nil, string.format("O nome do circuito deve ter pelo menos %d caracteres.", raceCfg.minCircuitNameLength)
    end

    local mode = payload.mode == "circuit" and "circuit" or "sprint"
    local maxCps = raceCfg.maxCheckpointsPerCircuit or 80
    local checkpoints, tooManyCps = sanitizePointsList(payload.checkpoints, false, maxCps)
    if tooManyCps then
        return nil, string.format("Máximo de %d checkpoints permitidos por circuito.", maxCps)
    end
    local minCps = mode == "circuit" and raceCfg.minCheckpointsCircuit or raceCfg.minCheckpointsSprint
    if #checkpoints < minCps then
        return nil, string.format("Modo %s exige pelo menos %d checkpoints.", mode, minCps)
    end

    local maxGrid = raceCfg.maxGridSlotsPerCircuit or 16
    local startGrid, tooManyGrid = sanitizePointsList(payload.startGrid, true, maxGrid)
    if tooManyGrid then
        return nil, string.format("Máximo de %d vagas no grid de largada.", maxGrid)
    end

    local laps = mode == "circuit"
        and math.floor(MtaRaceUtils.sanitizeNumber(payload.laps, raceCfg.minLaps, raceCfg.maxLaps, raceCfg.defaultLaps))
        or 1
    local timeLimitSec = math.floor(MtaRaceUtils.sanitizeNumber(payload.timeLimitSec, raceCfg.minTimeLimitSec, raceCfg.maxTimeLimitSec, raceCfg.defaultTimeLimitSec))
    local minPlayers = math.floor(MtaRaceUtils.sanitizeNumber(payload.minPlayers, raceCfg.minCircuitPlayers, raceCfg.maxCircuitPlayers, raceCfg.defaultMinPlayers))
    local maxPlayers = math.floor(MtaRaceUtils.sanitizeNumber(payload.maxPlayers, minPlayers, raceCfg.maxCircuitPlayers, math.max(minPlayers, raceCfg.defaultMaxPlayers)))
    if #startGrid == 0 then
        startGrid = buildAutoAlignedGrid(checkpoints, maxPlayers)
    end

    local entryFee = math.floor(MtaRaceUtils.sanitizeNumber(payload.entryFee, currencyCfg.minEntryFee, currencyCfg.maxEntryFee, currencyCfg.defaultEntryFee))
    local entryCurrency = payload.entryCurrency == "dirty" and "dirty" or (payload.entryCurrency == "clean" and "clean" or currencyCfg.defaultEntryCurrency)
    local payoutCurrency = payload.payoutCurrency == "clean" and "clean" or (payload.payoutCurrency == "dirty" and "dirty" or currencyCfg.defaultPayoutCurrency)
    local cleanedDesc = MtaRaceUtils.trim(MtaRaceUtils.stripColorCodes(tostring(payload.description or "")))
    local description = MtaRaceUtils.utf8Sub(cleanedDesc, raceCfg.maxDescriptionLength)
    local distanceKm = MtaRaceUtils.calculatePathDistanceKm(checkpoints, mode == "circuit") * laps

    return {
        name = name,
        description = description,
        mode = mode,
        laps = laps,
        timeLimitSec = timeLimitSec,
        minPlayers = minPlayers,
        maxPlayers = maxPlayers,
        entryFee = entryFee,
        entryCurrency = entryCurrency,
        payoutCurrency = payoutCurrency,
        checkpoints = checkpoints,
        startGrid = startGrid,
        distanceKm = distanceKm,
    }
end

function MtaRaceCircuits.loadAll(onReady)
    circuitsCache = {}
    seedStarterCircuitsIfEmpty(onReady)
end

function MtaRaceCircuits.getById(circuitId)
    return circuitsCache[tonumber(circuitId)]
end

function MtaRaceCircuits.listPublic()
    local list = {}
    for _, circuit in pairs(circuitsCache) do
        if circuit.isActive then
            table.insert(list, circuit)
        end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

function MtaRaceCircuits.listAllForAdmin()
    local list = {}
    for _, circuit in pairs(circuitsCache) do
        table.insert(list, circuit)
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

function MtaRaceCircuits.createCircuit(player, payload, callback)
    if not MtaRaceIntegrations.isAuthorizedBuilder(player) then
        callback(false, "Você não tem permissão para criar circuitos.")
        return
    end

    local data, err = normalizeCircuitPayload(payload)
    if not data then
        callback(false, err)
        return
    end

    local charId = tonumber(getElementData(player, "char:id")) or 0
    local creatorName = MtaRaceUtils.stripColorCodes(getPlayerName(player))

    MtaRaceDB.insertAsync(function(ok, insertId)
        if not ok or not insertId then
            callback(false, "Erro ao salvar circuito no banco de dados.")
            return
        end

        local created = {
            id = insertId,
            name = data.name,
            description = data.description,
            mode = data.mode,
            laps = data.laps,
            timeLimitSec = data.timeLimitSec,
            minPlayers = data.minPlayers,
            effectiveMinPlayers = MtaRaceUtils.getEffectiveMinPlayers({ minPlayers = data.minPlayers }),
            maxPlayers = data.maxPlayers,
            entryFee = data.entryFee,
            entryCurrency = data.entryCurrency,
            payoutCurrency = data.payoutCurrency,
            checkpoints = data.checkpoints,
            startGrid = data.startGrid,
            distanceKm = data.distanceKm,
            creatorCharId = charId,
            creatorName = creatorName,
            isActive = true,
        }
        circuitsCache[insertId] = created
        callback(true, created)
    end, [[
        INSERT INTO mta_race_circuits
        (name, description, mode, laps, time_limit_sec, min_players, max_players, entry_fee, entry_currency, payout_currency, checkpoints_json, start_grid_json, distance_km, creator_char_id, creator_name, is_active)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1)
    ]], data.name, data.description, data.mode, data.laps, data.timeLimitSec, data.minPlayers, data.maxPlayers,
        data.entryFee, data.entryCurrency, data.payoutCurrency, toJSON(data.checkpoints), toJSON(data.startGrid),
        data.distanceKm, charId, creatorName)
end

function MtaRaceCircuits.toggleActive(player, circuitId, isActive)
    if not MtaRaceIntegrations.isAuthorizedBuilder(player) then
        return false, "Sem permissão para alterar circuitos."
    end

    local circuit = circuitsCache[tonumber(circuitId)]
    if not circuit then
        return false, "Circuito não encontrado."
    end

    local nextState = isActive and true or false
    circuit.isActive = nextState
    MtaRaceDB.exec("UPDATE mta_race_circuits SET is_active = ? WHERE id = ?", nextState and 1 or 0, circuit.id)
    return true, circuit
end
