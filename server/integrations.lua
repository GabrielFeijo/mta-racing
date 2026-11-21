MtaRaceIntegrations = {}

local function isResourceRunning(name)
    local res = getResourceFromName(name)
    return res ~= false and getResourceState(res) == "running"
end

function MtaRaceIntegrations.notify(player, message, msgType)
    if not isElement(player) then
        return
    end

    local cleanText = MtaRaceUtils.stripColorCodes(message)
    if Config.Integrations.useInfobox and isResourceRunning("spc_infobox") then
        local mappedType = msgType == "error" and "error" or (msgType == "success" and "success" or "info")
        exports.spc_infobox:addNotification(player, cleanText, mappedType)
        return
    end

    outputChatBox(MtaRaceConfig.ChatTag .. cleanText, player, 255, 255, 255, true)
end

function MtaRaceIntegrations.isAuthorizedBuilder(player)
    if not isElement(player) then
        return false
    end

    local adminLevel = tonumber(getElementData(player, "acc:admin")) or 0
    if adminLevel >= MtaRaceConfig.BuilderAuth.minAdminLevel then
        return true
    end

    local account = getPlayerAccount(player)
    if not account or isGuestAccount(account) then
        return false
    end

    local accountName = getAccountName(account)
    for _, groupName in ipairs(MtaRaceConfig.BuilderAuth.aclGroups) do
        local aclGroup = aclGetGroup(groupName)
        if aclGroup and isObjectInACLGroup("user." .. accountName, aclGroup) then
            return true
        end
    end
    return false
end

function MtaRaceIntegrations.isPoliceOnDuty(player)
    if not isElement(player) or getElementType(player) ~= "player" then
        return false
    end

    if Config.Police.checkAdminDuty and isResourceRunning("spc_admin") and exports.spc_admin:isPlayerDuty(player) then
        return true
    end

    local dutyFaction = tonumber(getElementData(player, "char:dutyfaction"))
    if dutyFaction and MtaRaceConfig.Police.extraPoliceFactions[dutyFaction] then
        return true
    end

    local account = getPlayerAccount(player)
    if not account or isGuestAccount(account) then
        return false
    end

    local accountName = getAccountName(account)
    for _, groupName in ipairs(MtaRaceConfig.Police.policeAclGroups) do
        local aclGroup = aclGetGroup(groupName)
        if aclGroup and isObjectInACLGroup("user." .. accountName, aclGroup) then
            return true
        end
    end
    return false
end

function MtaRaceIntegrations.getVehicleDisplayName(model)
    local modelId = tonumber(model)
    if not modelId then
        return "Desconhecido"
    end

    if Config.Integrations.useCarshopNames and isResourceRunning("spc_carshop") then
        local customName = exports.spc_carshop:getVehicleRealName(modelId)
        if customName and customName ~= "" and customName ~= "Desconhecido" then
            return customName
        end
    end

    return getVehicleNameFromModel(modelId) or ("Modelo " .. tostring(modelId))
end

function MtaRaceIntegrations.getTicketCount(player)
    if not isElement(player) or not isResourceRunning("spc_items") then
        return 0
    end
    return tonumber(exports.spc_items:getPlayerItemCount(player, Config.Ticket.itemId)) or 0
end

function MtaRaceIntegrations.consumeTicket(player, amount)
    if not isElement(player) or not isResourceRunning("spc_items") then
        return false
    end
    local count = math.max(1, math.floor(tonumber(amount) or Config.Ticket.requiredAmount))
    return exports.spc_items:takePlayerItemAmount(player, Config.Ticket.itemId, count)
end

function MtaRaceIntegrations.giveTicket(player, amount)
    if not isElement(player) or not isResourceRunning("spc_items") then
        return false
    end
    local count = math.max(1, math.floor(tonumber(amount) or Config.Ticket.giveAmount))
    return exports.spc_items:giveItem(player, Config.Ticket.itemId, 1, count, 0, true)
end

function MtaRaceIntegrations.getBalance(player, currency)
    if not isElement(player) then
        return 0
    end

    if currency == "dirty" then
        if not isResourceRunning("spc_items") then
            return 0
        end
        return tonumber(exports.spc_items:getPlayerItemCount(player, MtaRaceConfig.Currency.dirtyItemId)) or 0
    end

    return tonumber(getElementData(player, "char:money")) or 0
end

function MtaRaceIntegrations.debitMoney(player, amount, currency, reason)
    local value = math.floor(tonumber(amount) or 0)
    if value <= 0 then
        return true
    end
    if not isElement(player) then
        return false
    end

    if currency == "dirty" then
        if not isResourceRunning("spc_items") then
            return false
        end
        local removed = exports.spc_items:takePlayerItemAmount(player, MtaRaceConfig.Currency.dirtyItemId, value)
        if removed then
            MtaRaceIntegrations.logTransaction(player, "race_dirty_spend", value, reason)
        end
        return removed
    end

    local current = tonumber(getElementData(player, "char:money")) or 0
    if current < value then
        return false
    end

    setElementData(player, "char:money", current - value)
    MtaRaceIntegrations.logTransaction(player, "race_clean_spend", value, reason)
    return true
end

function MtaRaceIntegrations.creditMoney(player, amount, currency, reason)
    local value = math.floor(tonumber(amount) or 0)
    if value <= 0 or not isElement(player) then
        return false
    end

    if currency == "dirty" then
        if not isResourceRunning("spc_items") then
            return false
        end
        local given = exports.spc_items:giveItem(player, MtaRaceConfig.Currency.dirtyItemId, 1, value, 0, true)
        if given then
            MtaRaceIntegrations.logTransaction(player, "race_dirty_earn", value, reason)
        end
        return given
    end

    local current = tonumber(getElementData(player, "char:money")) or 0
    setElementData(player, "char:money", current + value)
    MtaRaceIntegrations.logTransaction(player, "race_clean_earn", value, reason)
    return true
end

function MtaRaceIntegrations.logTransaction(player, transType, amount, description)
    if not Config.Integrations.useAnalytics or not isElement(player) or not isResourceRunning("mta-analytics-resource") then
        return
    end
    exports["mta-analytics-resource"]:logTransaction(player, transType, amount, description or "")
end

function MtaRaceIntegrations.logEvent(player, eventType, data)
    if not Config.Integrations.useAnalytics or not isElement(player) or not isResourceRunning("mta-analytics-resource") then
        return
    end
    exports["mta-analytics-resource"]:logEvent(player, eventType, data or {})
end

function MtaRaceIntegrations.sendDiscordLog(message)
    if not Config.Integrations.useDiscordLogs or not isResourceRunning("spc_discordlogs") then
        return
    end
    exports.spc_discordlogs:sendDiscordMessage(Config.Integrations.discordChannelId, false, message)
end

function MtaRaceIntegrations.alertPoliceUnit(policePlayer, sampleRacer, circuitName, racerCount, zoneName, cityName)
    if not isElement(policePlayer) then
        return
    end

    if Config.Police.triggerNotifyPm and isResourceRunning("notify_pm") and isElement(sampleRacer) then
        local notifyRes = getResourceFromName("notify_pm")
        local notifyRoot = notifyRes and getResourceRootElement(notifyRes) or nil
        if notifyRoot then
            triggerClientEvent(policePlayer, "NotificacaoPm", notifyRoot, "tiro", sampleRacer)
        end
    end

    local msg = string.format(
        "[190 / RADAR] Racha ilegal detectado em %s (%s) — %s (%d veículos). Sinais ativos no GPS.",
        zoneName, cityName, circuitName, racerCount
    )
    MtaRaceIntegrations.notify(policePlayer, msg, "warning")
    outputChatBox("#FF4123[CENTRAL 190]#FFFFFF " .. msg, policePlayer, 255, 255, 255, true)
end
