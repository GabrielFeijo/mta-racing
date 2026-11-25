MtaRaceDB = {}

local connection = nil

local function getMysqlResourceName()
    local resCfg = Config.Integrations and Config.Integrations.resources
    return (resCfg and resCfg.mysql) or "spc_mysql"
end

local function ensureConnection()
    if isElement(connection) then
        return connection
    end
    local mysqlName = getMysqlResourceName()
    local mysqlRes = getResourceFromName(mysqlName)
    if not mysqlRes or getResourceState(mysqlRes) ~= "running" then
        connection = nil
        return nil
    end
    connection = exports[mysqlName]:getConnection()
    if not isElement(connection) then
        connection = nil
        return nil
    end
    return connection
end

local SCHEMA_QUERIES = {
    [[
        CREATE TABLE IF NOT EXISTS mta_race_circuits (
            id INT AUTO_INCREMENT PRIMARY KEY,
            name VARCHAR(80) NOT NULL,
            description VARCHAR(255) DEFAULT '',
            mode ENUM('circuit', 'sprint') NOT NULL DEFAULT 'sprint',
            laps TINYINT UNSIGNED NOT NULL DEFAULT 1,
            time_limit_sec INT UNSIGNED NOT NULL DEFAULT 180,
            min_players TINYINT UNSIGNED NOT NULL DEFAULT 2,
            max_players TINYINT UNSIGNED NOT NULL DEFAULT 8,
            entry_fee INT UNSIGNED NOT NULL DEFAULT 5000,
            entry_currency ENUM('clean', 'dirty') NOT NULL DEFAULT 'clean',
            payout_currency ENUM('clean', 'dirty') NOT NULL DEFAULT 'dirty',
            checkpoints_json LONGTEXT NOT NULL,
            start_grid_json LONGTEXT NOT NULL,
            distance_km DECIMAL(6,2) NOT NULL DEFAULT 0.00,
            creator_char_id INT NOT NULL DEFAULT 0,
            creator_name VARCHAR(64) NOT NULL DEFAULT 'Sistema',
            is_active TINYINT(1) NOT NULL DEFAULT 1,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_mta_circuits_active (is_active)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
        CREATE TABLE IF NOT EXISTS mta_race_runs (
            id INT AUTO_INCREMENT PRIMARY KEY,
            circuit_id INT NOT NULL,
            host_char_id INT NOT NULL,
            host_name VARCHAR(64) NOT NULL,
            status ENUM('lobby', 'countdown', 'running', 'finished', 'cancelled') NOT NULL DEFAULT 'lobby',
            entry_fee INT UNSIGNED NOT NULL DEFAULT 0,
            entry_currency ENUM('clean', 'dirty') NOT NULL DEFAULT 'clean',
            payout_currency ENUM('clean', 'dirty') NOT NULL DEFAULT 'dirty',
            total_pot INT UNSIGNED NOT NULL DEFAULT 0,
            house_fee INT UNSIGNED NOT NULL DEFAULT 0,
            police_alerted TINYINT(1) NOT NULL DEFAULT 0,
            started_at DATETIME NULL,
            ended_at DATETIME NULL,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_mta_runs_circuit (circuit_id),
            INDEX idx_mta_runs_status (status, created_at)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
        CREATE TABLE IF NOT EXISTS mta_race_results (
            id INT AUTO_INCREMENT PRIMARY KEY,
            run_id INT NOT NULL,
            circuit_id INT NOT NULL,
            char_id INT NOT NULL,
            player_name VARCHAR(64) NOT NULL,
            vehicle_model INT NOT NULL DEFAULT 0,
            vehicle_name VARCHAR(64) NOT NULL DEFAULT 'Desconhecido',
            position TINYINT UNSIGNED NOT NULL DEFAULT 0,
            status ENUM('finished', 'dnf_timeout', 'dnf_exploded', 'dnf_abandoned', 'dnf_arrested') NOT NULL DEFAULT 'finished',
            finish_time_ms INT UNSIGNED NOT NULL DEFAULT 0,
            best_lap_ms INT UNSIGNED NOT NULL DEFAULT 0,
            top_speed_kmh DECIMAL(6,1) NOT NULL DEFAULT 0.0,
            wear_engine DECIMAL(5,1) NOT NULL DEFAULT 0.0,
            wear_brakes DECIMAL(5,1) NOT NULL DEFAULT 0.0,
            wear_tires DECIMAL(5,1) NOT NULL DEFAULT 0.0,
            prize_won INT UNSIGNED NOT NULL DEFAULT 0,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_mta_results_run (run_id),
            INDEX idx_mta_results_run_pos (run_id, status, position),
            INDEX idx_mta_results_circuit_time (circuit_id, status, finish_time_ms),
            INDEX idx_mta_results_char (char_id, status)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
        CREATE TABLE IF NOT EXISTS mta_race_bets (
            id INT AUTO_INCREMENT PRIMARY KEY,
            run_id INT NOT NULL,
            bettor_char_id INT NOT NULL,
            bettor_name VARCHAR(64) NOT NULL,
            target_char_id INT NOT NULL,
            target_name VARCHAR(64) NOT NULL,
            amount INT UNSIGNED NOT NULL DEFAULT 0,
            currency ENUM('clean', 'dirty') NOT NULL DEFAULT 'clean',
            payout INT UNSIGNED NOT NULL DEFAULT 0,
            status ENUM('pending', 'won', 'lost', 'refunded') NOT NULL DEFAULT 'pending',
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_mta_bets_run (run_id),
            INDEX idx_mta_bets_bettor (bettor_char_id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
        CREATE TABLE IF NOT EXISTS mta_race_pending_payouts (
            id INT AUTO_INCREMENT PRIMARY KEY,
            char_id INT NOT NULL,
            amount INT UNSIGNED NOT NULL,
            currency ENUM('clean', 'dirty') NOT NULL DEFAULT 'clean',
            reason VARCHAR(128) NOT NULL DEFAULT '',
            claimed TINYINT(1) NOT NULL DEFAULT 0,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            claimed_at DATETIME NULL,
            INDEX idx_mta_payouts_pending (char_id, claimed)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]]
}

function MtaRaceDB.init()
    local mysqlName = getMysqlResourceName()
    local mysqlRes = getResourceFromName(mysqlName)
    if not mysqlRes or getResourceState(mysqlRes) ~= "running" then
        outputDebugString("[mta_racing] Resource " .. mysqlName .. " não está ativo.", 1)
        return false
    end

    connection = exports[mysqlName]:getConnection()
    if not isElement(connection) then
        connection = nil
        outputDebugString("[mta_racing] Falha ao obter conexão MySQL de " .. mysqlName .. ".", 1)
        return false
    end

    for _, sql in ipairs(SCHEMA_QUERIES) do
        dbExec(connection, sql)
    end

    MtaRaceDB.query(function(rows)
        local count = rows and rows[1] and tonumber(rows[1].cnt) or 0
        if count == 0 then
            MtaRaceDB.exec("ALTER TABLE mta_race_results ADD INDEX idx_mta_results_run_pos (run_id, status, position)")
        end
    end, [[
        SELECT COUNT(*) AS cnt
        FROM INFORMATION_SCHEMA.STATISTICS
        WHERE TABLE_SCHEMA = DATABASE()
          AND TABLE_NAME = 'mta_race_results'
          AND INDEX_NAME = 'idx_mta_results_run_pos'
    ]])

    return true
end

function MtaRaceDB.query(callback, sql, ...)
    local conn = ensureConnection()
    if not conn then
        if callback then
            callback(nil)
        end
        return false
    end

    local qh = dbQuery(function(handle)
        local rows, numRows, lastInsertId = dbPoll(handle, 0)
        if callback then
            callback(rows, numRows, lastInsertId)
        end
    end, conn, sql, ...)

    if not qh then
        if callback then
            callback(nil)
        end
        return false
    end
    return qh
end

function MtaRaceDB.queryAll(specs, callback)
    if type(specs) ~= "table" then
        if callback then
            callback({})
        end
        return
    end

    local keys = {}
    for key in pairs(specs) do
        table.insert(keys, key)
    end

    if #keys == 0 then
        if callback then
            callback({})
        end
        return
    end

    if not ensureConnection() then
        local empty = {}
        for _, key in ipairs(keys) do
            empty[key] = {}
        end
        if callback then
            callback(empty)
        end
        return
    end

    local results = {}
    local pending = #keys
    local unpackFn = unpack or table.unpack

    for _, key in ipairs(keys) do
        local spec = specs[key]
        local args = spec.args or {}
        MtaRaceDB.query(function(rows)
            results[key] = rows or {}
            pending = pending - 1
            if pending == 0 and callback then
                callback(results)
            end
        end, spec.sql, unpackFn(args, 1, #args))
    end
end

function MtaRaceDB.exec(sql, ...)
    local conn = ensureConnection()
    if not conn then
        return false
    end
    return dbExec(conn, sql, ...)
end

function MtaRaceDB.execAsync(callback, sql, ...)
    local conn = ensureConnection()
    if not conn then
        if callback then
            callback(false, 0, nil)
        end
        return false
    end

    local qh = dbQuery(function(handle)
        local rows, numRows, lastInsertId = dbPoll(handle, 0)
        local ok = rows ~= false and rows ~= nil
        if callback then
            callback(ok, tonumber(numRows) or 0, lastInsertId)
        end
    end, conn, sql, ...)

    if not qh then
        if callback then
            callback(false, 0, nil)
        end
        return false
    end
    return qh
end

function MtaRaceDB.insertAsync(callback, sql, ...)
    local conn = ensureConnection()
    if not conn then
        if callback then
            callback(false, nil)
        end
        return false
    end

    local qh = dbQuery(function(handle)
        local rows, _, insertId = dbPoll(handle, 0)
        local ok = rows ~= false and insertId ~= nil
        if callback then
            callback(ok, insertId)
        end
    end, conn, sql, ...)

    if not qh then
        if callback then
            callback(false, nil)
        end
        return false
    end
    return qh
end

function MtaRaceDB.fetchRecentRuns(limitCount, callback)
    local safeLimit = MtaRaceUtils.sanitizeNumber(limitCount, 1, 50, 20)
    local sql = [[
        SELECT
            r.id,
            r.circuit_id,
            c.name AS circuit_name,
            c.mode AS circuit_mode,
            r.host_name,
            r.status,
            r.entry_fee,
            r.entry_currency,
            r.payout_currency,
            r.total_pot,
            r.house_fee,
            r.police_alerted,
            DATE_FORMAT(r.started_at, '%Y-%m-%d %H:%i:%s') AS started_at,
            DATE_FORMAT(r.ended_at, '%Y-%m-%d %H:%i:%s') AS ended_at,
            win.player_name AS winner_name,
            win.finish_time_ms AS winner_time_ms,
            COALESCE(cnt.participant_count, 0) AS participant_count
        FROM mta_race_runs r
        INNER JOIN mta_race_circuits c ON c.id = r.circuit_id
        LEFT JOIN (
            SELECT run_id, COUNT(*) AS participant_count
            FROM mta_race_results
            GROUP BY run_id
        ) cnt ON cnt.run_id = r.id
        LEFT JOIN (
            SELECT r1.run_id, r1.player_name, r1.finish_time_ms
            FROM mta_race_results r1
            INNER JOIN (
                SELECT res.run_id, MIN(res.id) AS winner_id
                FROM mta_race_results res
                INNER JOIN (
                    SELECT run_id, MIN(position) AS best_pos
                    FROM mta_race_results
                    WHERE status = 'finished' AND position > 0
                    GROUP BY run_id
                ) bp ON bp.run_id = res.run_id AND bp.best_pos = res.position
                WHERE res.status = 'finished'
                GROUP BY res.run_id
            ) pick ON pick.winner_id = r1.id
        ) win ON win.run_id = r.id
        WHERE r.status IN ('finished', 'cancelled')
        ORDER BY r.id DESC
        LIMIT ?
    ]]

    MtaRaceDB.query(function(rows)
        callback(rows or {})
    end, sql, safeLimit)
end

function MtaRaceDB.fetchRecentPlacements(limitCount, callback)
    local safeLimit = MtaRaceUtils.sanitizeNumber(limitCount, 1, 50, 25)
    local sql = [[
        SELECT
            res.id,
            res.run_id,
            res.circuit_id,
            c.name AS circuit_name,
            res.char_id,
            res.player_name,
            res.vehicle_model,
            res.vehicle_name,
            res.position,
            res.status,
            res.finish_time_ms,
            res.best_lap_ms,
            res.top_speed_kmh,
            res.wear_engine,
            res.wear_brakes,
            res.wear_tires,
            res.prize_won,
            DATE_FORMAT(res.created_at, '%Y-%m-%d %H:%i:%s') AS created_at
        FROM mta_race_results res
        INNER JOIN mta_race_circuits c ON c.id = res.circuit_id
        ORDER BY res.id DESC
        LIMIT ?
    ]]

    MtaRaceDB.query(function(rows)
        callback(rows or {})
    end, sql, safeLimit)
end

function MtaRaceDB.fetchTopRacers(limitCount, callback)
    local safeLimit = MtaRaceUtils.sanitizeNumber(limitCount, 1, 50, 15)
    local sql = [[
        SELECT
            char_id,
            SUBSTRING_INDEX(GROUP_CONCAT(player_name ORDER BY id DESC SEPARATOR '\n'), '\n', 1) AS player_name,
            COUNT(*) AS total_races,
            SUM(CASE WHEN status = 'finished' AND position = 1 THEN 1 ELSE 0 END) AS wins,
            SUM(CASE WHEN status = 'finished' AND position <= 3 THEN 1 ELSE 0 END) AS podiums,
            SUM(CASE WHEN status IN ('dnf_exploded', 'dnf_timeout', 'dnf_abandoned', 'dnf_arrested') THEN 1 ELSE 0 END) AS dnfs,
            COALESCE(MAX(top_speed_kmh), 0) AS max_speed_kmh,
            COALESCE(SUM(prize_won), 0) AS total_prize
        FROM mta_race_results
        GROUP BY char_id
        ORDER BY wins DESC, podiums DESC, total_prize DESC
        LIMIT ?
    ]]

    MtaRaceDB.query(function(rows)
        callback(rows or {})
    end, sql, safeLimit)
end

function MtaRaceDB.fetchTrackRecords(limitCount, callback)
    local safeLimit = MtaRaceUtils.sanitizeNumber(limitCount, 1, 100, 20)
    local sql = [[
        SELECT
            res.circuit_id,
            c.name AS circuit_name,
            c.mode AS circuit_mode,
            res.char_id,
            res.player_name,
            res.vehicle_name,
            res.finish_time_ms,
            res.top_speed_kmh,
            DATE_FORMAT(res.created_at, '%Y-%m-%d %H:%i:%s') AS achieved_at
        FROM mta_race_results res
        INNER JOIN (
            SELECT r1.circuit_id, MIN(r1.id) AS record_id
            FROM mta_race_results r1
            INNER JOIN (
                SELECT circuit_id, MIN(finish_time_ms) AS best_ms
                FROM mta_race_results
                WHERE status = 'finished' AND finish_time_ms > 0
                GROUP BY circuit_id
            ) best ON best.circuit_id = r1.circuit_id AND best.best_ms = r1.finish_time_ms
            WHERE r1.status = 'finished'
            GROUP BY r1.circuit_id
        ) picked ON picked.record_id = res.id
        INNER JOIN mta_race_circuits c ON c.id = res.circuit_id
        WHERE c.is_active = 1
        ORDER BY c.id ASC
        LIMIT ?
    ]]

    MtaRaceDB.query(function(rows)
        callback(rows or {})
    end, sql, safeLimit)
end

function MtaRaceDB.fetchRunDetails(runId, callback)
    local targetRunId = tonumber(runId)
    if not targetRunId then
        callback(nil)
        return
    end

    local runSql = [[
        SELECT
            r.id,
            r.circuit_id,
            c.name AS circuit_name,
            c.mode AS circuit_mode,
            c.laps,
            c.time_limit_sec,
            c.distance_km,
            r.host_name,
            r.status,
            r.entry_fee,
            r.entry_currency,
            r.payout_currency,
            r.total_pot,
            r.house_fee,
            r.police_alerted,
            DATE_FORMAT(r.started_at, '%Y-%m-%d %H:%i:%s') AS started_at,
            DATE_FORMAT(r.ended_at, '%Y-%m-%d %H:%i:%s') AS ended_at
        FROM mta_race_runs r
        INNER JOIN mta_race_circuits c ON c.id = r.circuit_id
        WHERE r.id = ?
        LIMIT 1
    ]]

    MtaRaceDB.query(function(runRows)
        if not runRows or #runRows == 0 then
            callback(nil)
            return
        end

        local runInfo = runRows[1]
        MtaRaceDB.queryAll({
            results = {
                sql = [[
                    SELECT
                        char_id, player_name, vehicle_model, vehicle_name,
                        position, status, finish_time_ms, best_lap_ms, top_speed_kmh,
                        wear_engine, wear_brakes, wear_tires, prize_won
                    FROM mta_race_results
                    WHERE run_id = ?
                    ORDER BY (position = 0) ASC, position ASC, finish_time_ms ASC
                ]],
                args = { targetRunId },
            },
            bets = {
                sql = [[
                    SELECT bettor_name, target_name, amount, currency, payout, status
                    FROM mta_race_bets
                    WHERE run_id = ?
                    ORDER BY amount DESC
                ]],
                args = { targetRunId },
            },
        }, function(payload)
            callback({
                run = runInfo,
                results = payload.results or {},
                bets = payload.bets or {},
            })
        end)
    end, runSql, targetRunId)
end
