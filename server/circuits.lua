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

local function sanitizePointsList(rawPoints, isGrid)
    if type(rawPoints) ~= "table" then
        return {}
    end

    local clean = {}
    for _, pt in ipairs(rawPoints) do
        local x, y, z = tonumber(pt.x), tonumber(pt.y), tonumber(pt.z)
        if x and y and z then
            if isGrid then
                table.insert(clean, {
                    x = x,
                    y = y,
                    z = z,
                    rot = tonumber(pt.rot) or 0,
                })
            else
                table.insert(clean, {
                    x = x,
                    y = y,
                    z = z,
                    radius = MtaRaceUtils.sanitizeNumber(pt.radius, Config.Race.minCheckpointRadius, Config.Race.maxCheckpointRadius, Config.Race.checkpointRadius),
                })
            end
        end
    end
    return clean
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

local function seedStarterCircuitsIfEmpty(onReady)
    MtaRaceDB.query(function(rows)
        local systemTracksByName = {}
        local hasAnyRow = rows and #rows > 0

        if hasAnyRow then
            for _, row in ipairs(rows) do
                local hydrated = hydrateCircuitRow(row)
                circuitsCache[hydrated.id] = hydrated
                if hydrated.creatorCharId == 0 then
                    systemTracksByName[hydrated.name] = hydrated
                end
            end
        end

        local shouldSync = (not hasAnyRow) or Config.Race.syncStarterCircuitsOnStart
        if not shouldSync then
            if onReady then onReady() end
            return
        end

        local starterSet = {}
        for _, starter in ipairs(Config.StarterCircuits) do
            starterSet[starter.name] = true
        end

        for id, circuit in pairs(circuitsCache) do
            if circuit.creatorCharId == 0 and not starterSet[circuit.name] and circuit.isActive then
                circuit.isActive = false
                MtaRaceDB.exec("UPDATE mta_race_circuits SET is_active = 0 WHERE id = ?", id)
            end
        end

        local pendingInserts = 0
        local function checkDone()
            if pendingInserts == 0 and onReady then
                onReady()
            end
        end

        for _, starter in ipairs(Config.StarterCircuits) do
            local laps = starter.laps or 1
            local distKm = MtaRaceUtils.calculatePathDistanceKm(starter.checkpoints, starter.mode == "circuit") * laps
            local existing = systemTracksByName[starter.name]

            if existing then
                MtaRaceDB.exec([[
                    UPDATE mta_race_circuits
                    SET description = ?, mode = ?, laps = ?, time_limit_sec = ?, min_players = ?, max_players = ?,
                        entry_fee = ?, entry_currency = ?, payout_currency = ?, checkpoints_json = ?, start_grid_json = ?,
                        distance_km = ?, is_active = 1
                    WHERE id = ?
                ]], starter.description, starter.mode, laps, starter.timeLimitSec,
                    starter.minPlayers or Config.Race.defaultMinPlayers,
                    starter.maxPlayers or Config.Race.defaultMaxPlayers,
                    starter.entryFee, starter.entryCurrency, starter.payoutCurrency,
                    toJSON(starter.checkpoints), toJSON(starter.startGrid), distKm, existing.id)
                circuitsCache[existing.id] = buildStarterCircuitTable(existing.id, starter, distKm)
            else
                pendingInserts = pendingInserts + 1
                MtaRaceDB.insertAsync(function(ok, insertId)
                    if ok and insertId then
                        circuitsCache[insertId] = buildStarterCircuitTable(insertId, starter, distKm)
                    end
                    pendingInserts = pendingInserts - 1
                    checkDone()
                end, [[
                    INSERT INTO mta_race_circuits
                    (name, description, mode, laps, time_limit_sec, min_players, max_players, entry_fee, entry_currency, payout_currency, checkpoints_json, start_grid_json, distance_km, creator_char_id, creator_name, is_active)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, 'Sistema', 1)
                ]], starter.name, starter.description, starter.mode, laps, starter.timeLimitSec,
                    starter.minPlayers or Config.Race.defaultMinPlayers,
                    starter.maxPlayers or Config.Race.defaultMaxPlayers,
                    starter.entryFee, starter.entryCurrency, starter.payoutCurrency,
                    toJSON(starter.checkpoints), toJSON(starter.startGrid), distKm)
            end
        end

        checkDone()
    end, "SELECT * FROM mta_race_circuits ORDER BY id ASC")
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
    if type(payload) ~= "table" then
        callback(false, "Dados do circuito inválidos.")
        return
    end

    local raceCfg = Config.Race
    local currencyCfg = Config.Currency
    local name = MtaRaceUtils.stripColorCodes(tostring(payload.name or "")):sub(1, raceCfg.maxCircuitNameLength)
    if #name < raceCfg.minCircuitNameLength then
        callback(false, string.format("O nome do circuito deve ter pelo menos %d caracteres.", raceCfg.minCircuitNameLength))
        return
    end

    local mode = payload.mode == "circuit" and "circuit" or "sprint"
    local checkpoints = sanitizePointsList(payload.checkpoints, false)
    local minCps = mode == "circuit" and raceCfg.minCheckpointsCircuit or raceCfg.minCheckpointsSprint
    if #checkpoints < minCps then
        callback(false, string.format("Modo %s exige pelo menos %d checkpoints.", mode, minCps))
        return
    end

    local startGrid = sanitizePointsList(payload.startGrid, true)
    if #startGrid == 0 then
        local first = checkpoints[1]
        startGrid = { { x = first.x, y = first.y, z = first.z, rot = 0 } }
    end

    local laps = mode == "circuit"
        and MtaRaceUtils.sanitizeNumber(payload.laps, raceCfg.minLaps, raceCfg.maxLaps, raceCfg.defaultLaps)
        or 1
    local timeLimitSec = MtaRaceUtils.sanitizeNumber(payload.timeLimitSec, raceCfg.minTimeLimitSec, raceCfg.maxTimeLimitSec, raceCfg.defaultTimeLimitSec)
    local minPlayers = MtaRaceUtils.sanitizeNumber(payload.minPlayers, raceCfg.minCircuitPlayers, raceCfg.maxCircuitPlayers, raceCfg.defaultMinPlayers)
    local maxPlayers = MtaRaceUtils.sanitizeNumber(payload.maxPlayers, minPlayers, raceCfg.maxCircuitPlayers, raceCfg.defaultMaxPlayers)
    local entryFee = MtaRaceUtils.sanitizeNumber(payload.entryFee, currencyCfg.minEntryFee, currencyCfg.maxEntryFee, currencyCfg.defaultEntryFee)
    local entryCurrency = payload.entryCurrency == "dirty" and "dirty" or (payload.entryCurrency == "clean" and "clean" or currencyCfg.defaultEntryCurrency)
    local payoutCurrency = payload.payoutCurrency == "clean" and "clean" or (payload.payoutCurrency == "dirty" and "dirty" or currencyCfg.defaultPayoutCurrency)
    local description = MtaRaceUtils.stripColorCodes(tostring(payload.description or "")):sub(1, raceCfg.maxDescriptionLength)
    local distanceKm = MtaRaceUtils.calculatePathDistanceKm(checkpoints, mode == "circuit") * laps

    local charId = tonumber(getElementData(player, "char:id")) or 0
    local creatorName = MtaRaceUtils.stripColorCodes(getPlayerName(player))

    MtaRaceDB.insertAsync(function(ok, insertId)
        if not ok or not insertId then
            callback(false, "Erro ao salvar circuito no banco de dados.")
            return
        end

        local created = {
            id = insertId,
            name = name,
            description = description,
            mode = mode,
            laps = laps,
            timeLimitSec = timeLimitSec,
            minPlayers = minPlayers,
            effectiveMinPlayers = MtaRaceUtils.getEffectiveMinPlayers({ minPlayers = minPlayers }),
            maxPlayers = maxPlayers,
            entryFee = entryFee,
            entryCurrency = entryCurrency,
            payoutCurrency = payoutCurrency,
            checkpoints = checkpoints,
            startGrid = startGrid,
            distanceKm = distanceKm,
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
    ]], name, description, mode, laps, timeLimitSec, minPlayers, maxPlayers, entryFee, entryCurrency, payoutCurrency,
        toJSON(checkpoints), toJSON(startGrid), distanceKm, charId, creatorName)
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
