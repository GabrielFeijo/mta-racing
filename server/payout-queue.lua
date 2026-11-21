MtaRacePayoutQueue = {}

local claimingChars = {}

function MtaRacePayoutQueue.findOnlinePlayerByCharId(charId)
    local targetId = tonumber(charId)
    if not targetId or targetId <= 0 then
        return nil
    end

    for _, player in ipairs(getElementsByType("player")) do
        if getElementData(player, "loggedin") and tonumber(getElementData(player, "char:id")) == targetId then
            return player
        end
    end
    return nil
end

function MtaRacePayoutQueue.enqueue(charId, amount, currency, reason)
    local targetId = tonumber(charId) or 0
    local value = math.floor(tonumber(amount) or 0)
    if targetId <= 0 or value <= 0 then
        return false
    end

    local safeCurrency = currency == "dirty" and "dirty" or "clean"
    local safeReason = tostring(reason or ""):sub(1, 128)
    return MtaRaceDB.exec([[
        INSERT INTO mta_race_pending_payouts (char_id, amount, currency, reason, claimed)
        VALUES (?, ?, ?, ?, 0)
    ]], targetId, value, safeCurrency, safeReason)
end

function MtaRacePayoutQueue.creditOrQueue(player, charId, amount, currency, reason, onlineNotifyMsg)
    local value = math.floor(tonumber(amount) or 0)
    if value <= 0 then
        return false
    end

    local safeCurrency = currency == "dirty" and "dirty" or "clean"
    local recipient = isElement(player) and player or MtaRacePayoutQueue.findOnlinePlayerByCharId(charId)

    if isElement(recipient) and getElementData(recipient, "loggedin") then
        if MtaRaceIntegrations.creditMoney(recipient, value, safeCurrency, reason) then
            if onlineNotifyMsg and onlineNotifyMsg ~= "" then
                MtaRaceIntegrations.notify(recipient, onlineNotifyMsg, "success")
            end
            return true
        end
    end

    MtaRacePayoutQueue.enqueue(charId, value, safeCurrency, reason)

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

    local charId = tonumber(getElementData(player, "char:id")) or 0
    if charId <= 0 or claimingChars[charId] then
        return
    end

    claimingChars[charId] = true

    MtaRaceDB.query(function(rows)
        claimingChars[charId] = nil

        if not isElement(player) or not getElementData(player, "loggedin") then
            return
        end

        if not rows or #rows == 0 then
            if notifyIfEmpty then
                MtaRaceIntegrations.notify(player, "Você não possui prêmios ou estornos pendentes para resgate.", "info")
            end
            return
        end

        local cleanTotal = 0
        local dirtyTotal = 0
        local failedCount = 0

        for _, row in ipairs(rows) do
            local payoutId = tonumber(row.id)
            local value = math.floor(tonumber(row.amount) or 0)
            local currency = row.currency == "dirty" and "dirty" or "clean"
            local reason = (row.reason and row.reason ~= "") and row.reason or ("Resgate corrida #" .. tostring(payoutId))

            if value > 0 and MtaRaceIntegrations.creditMoney(player, value, currency, reason) then
                MtaRaceDB.exec("UPDATE mta_race_pending_payouts SET claimed = 1, claimed_at = NOW() WHERE id = ?", payoutId)
                if currency == "dirty" then
                    dirtyTotal = dirtyTotal + value
                else
                    cleanTotal = cleanTotal + value
                end
            elseif value > 0 then
                failedCount = failedCount + 1
            end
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
    end, "SELECT id, amount, currency, reason FROM mta_race_pending_payouts WHERE char_id = ? AND claimed = 0 ORDER BY id ASC", charId)
end
