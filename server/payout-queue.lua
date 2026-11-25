MtaRacePayoutQueue = {}

local claimingChars = {}

function MtaRacePayoutQueue.findOnlinePlayerByCharId(charId)
    local num = tonumber(charId)
    if not MtaRaceUtils.isFiniteNumber(num) then
        return nil
    end
    local targetId = math.floor(num)
    if targetId <= 0 then
        return nil
    end

    for _, player in ipairs(getElementsByType("player")) do
        if getElementData(player, "loggedin") and MtaRaceIntegrations.getPlayerCharId(player) == targetId then
            return player
        end
    end
    return nil
end

function MtaRacePayoutQueue.enqueue(charId, amount, currency, reason)
    local rawId = tonumber(charId)
    local rawAmount = tonumber(amount)
    if not MtaRaceUtils.isFiniteNumber(rawId) or not MtaRaceUtils.isFiniteNumber(rawAmount) then
        return false
    end

    local targetId = math.floor(rawId)
    local value = math.floor(rawAmount)
    if targetId <= 0 or value <= 0 then
        return false
    end

    local safeCurrency = currency == "dirty" and "dirty" or "clean"
    local safeReason = MtaRaceUtils.utf8Sub(tostring(reason or ""), 128)
    return MtaRaceDB.exec([[
        INSERT INTO mta_race_pending_payouts (char_id, amount, currency, reason, claimed)
        VALUES (?, ?, ?, ?, 0)
    ]], targetId, value, safeCurrency, safeReason)
end

function MtaRacePayoutQueue.creditOrQueue(player, charId, amount, currency, reason, onlineNotifyMsg)
    local rawAmount = tonumber(amount)
    local rawCharId = tonumber(charId)
    if not MtaRaceUtils.isFiniteNumber(rawAmount) then
        return false
    end
    local value = math.floor(rawAmount)
    local targetCharId = MtaRaceUtils.isFiniteNumber(rawCharId) and math.floor(rawCharId) or 0
    if value <= 0 then
        return false
    end

    local safeCurrency = currency == "dirty" and "dirty" or "clean"
    local recipient = nil
    if isElement(player) and getElementData(player, "loggedin") and MtaRaceIntegrations.getPlayerCharId(player) == targetCharId and targetCharId > 0 then
        recipient = player
    elseif targetCharId > 0 then
        recipient = MtaRacePayoutQueue.findOnlinePlayerByCharId(targetCharId)
    end

    if isElement(recipient) and getElementData(recipient, "loggedin") then
        if MtaRaceIntegrations.creditMoney(recipient, value, safeCurrency, reason) then
            if onlineNotifyMsg and onlineNotifyMsg ~= "" then
                MtaRaceIntegrations.notify(recipient, onlineNotifyMsg, "success")
            end
            return true
        end
    end

    if targetCharId <= 0 then
        return false
    end

    MtaRacePayoutQueue.enqueue(targetCharId, value, safeCurrency, reason)

    if isElement(recipient) and getElementData(recipient, "loggedin") then
        local cmd = Config.Commands.claimPayout or "resgatarcorrida"
        MtaRaceIntegrations.notify(
            recipient,
            string.format("Mochila cheia para receber R$ %d! Libere espaço e use /%s.", value, cmd),
            "warning"
        )
    end
    return false
end

function MtaRacePayoutQueue.claimPendingForPlayer(player, notifyIfEmpty)
    if not isElement(player) or not getElementData(player, "loggedin") then
        return
    end

    local charId = MtaRaceIntegrations.getPlayerCharId(player)
    if charId <= 0 or claimingChars[charId] then
        return
    end

    claimingChars[charId] = true

    MtaRaceDB.query(function(rows)
        if not isElement(player) or not getElementData(player, "loggedin") or MtaRaceIntegrations.getPlayerCharId(player) ~= charId then
            claimingChars[charId] = nil
            return
        end

        if not rows or #rows == 0 then
            claimingChars[charId] = nil
            if notifyIfEmpty then
                MtaRaceIntegrations.notify(player, "Você não possui prêmios ou estornos pendentes para resgate.", "info")
            end
            return
        end

        local cleanTotal = 0
        local dirtyTotal = 0
        local failedCount = 0

        local function finishClaiming()
            claimingChars[charId] = nil
            if not isElement(player) or not getElementData(player, "loggedin") or MtaRaceIntegrations.getPlayerCharId(player) ~= charId then
                return
            end

            if cleanTotal > 0 or dirtyTotal > 0 then
                local parts = {}
                if cleanTotal > 0 then
                    table.insert(parts, string.format("R$ %d limpo", cleanTotal))
                end
                if dirtyTotal > 0 then
                    table.insert(parts, string.format("R$ %d em blocos", dirtyTotal))
                end
                MtaRaceIntegrations.notify(
                    player,
                    "Valores pendentes de corrida resgatados: " .. table.concat(parts, " + ") .. ".",
                    "success"
                )
            end

            if failedCount > 0 then
                local cmd = Config.Commands.claimPayout or "resgatarcorrida"
                MtaRaceIntegrations.notify(
                    player,
                    string.format("Mochila cheia para %d pagamento(s) em blocos. Libere espaço e use /%s.", failedCount, cmd),
                    "warning"
                )
            end
        end

        local function processNext(idx)
            if idx > #rows then
                finishClaiming()
                return
            end

            if not isElement(player) or not getElementData(player, "loggedin") or MtaRaceIntegrations.getPlayerCharId(player) ~= charId then
                claimingChars[charId] = nil
                return
            end

            local row = rows[idx]
            local payoutId = tonumber(row.id)
            local rawAmount = tonumber(row.amount)
            local value = MtaRaceUtils.isFiniteNumber(rawAmount) and math.floor(rawAmount) or 0
            local currency = row.currency == "dirty" and "dirty" or "clean"
            local reason = (row.reason and row.reason ~= "") and row.reason or ("Resgate corrida #" .. tostring(payoutId))

            if not payoutId or value <= 0 then
                processNext(idx + 1)
                return
            end

            MtaRaceDB.execAsync(function(ok, affectedRows)
                if ok and affectedRows == 1 then
                    local stillSameChar = isElement(player) and getElementData(player, "loggedin") and MtaRaceIntegrations.getPlayerCharId(player) == charId
                    if stillSameChar and MtaRaceIntegrations.creditMoney(player, value, currency, reason) then
                        if currency == "dirty" then
                            dirtyTotal = dirtyTotal + value
                        else
                            cleanTotal = cleanTotal + value
                        end
                    else
                        MtaRaceDB.exec("UPDATE mta_race_pending_payouts SET claimed = 0, claimed_at = NULL WHERE id = ?", payoutId)
                        if stillSameChar then
                            failedCount = failedCount + 1
                        end
                    end
                end
                processNext(idx + 1)
            end, "UPDATE mta_race_pending_payouts SET claimed = 1, claimed_at = NOW() WHERE id = ? AND char_id = ? AND claimed = 0", payoutId, charId)
        end

        processNext(1)
    end, "SELECT id, amount, currency, reason FROM mta_race_pending_payouts WHERE char_id = ? AND claimed = 0 ORDER BY id ASC", charId)
end
