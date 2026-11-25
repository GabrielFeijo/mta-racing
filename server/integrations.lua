MtaRaceIntegrations = {}

local function getResourceNameByKey(key, fallback)
    local resCfg = Config.Integrations and Config.Integrations.resources
    return (resCfg and resCfg[key]) or fallback
end

local function isResourceRunning(name)
    local res = getResourceFromName(name)
    return res ~= false and getResourceState(res) == "running"
end

function MtaRaceIntegrations.getPlayerCharId(player)
    if not isElement(player) then
        return 0
    end
    local raw = tonumber(getElementData(player, "char:id"))
    if not MtaRaceUtils.isFiniteNumber(raw) then
        return 0
    end
    local charId = math.floor(raw)
    return charId > 0 and charId or 0
end

local function isPlayerInAclGroups(player, groupList)
    if type(groupList) ~= "table" then
        return false
    end

    local account = getPlayerAccount(player)
    if not account or isGuestAccount(account) then
        return false
    end

    local accountName = getAccountName(account)
    for _, groupName in ipairs(groupList) do
        local aclGroup = aclGetGroup(groupName)
        if aclGroup and isObjectInACLGroup("user." .. accountName, aclGroup) then
            return true
        end
    end
    return false
end

function MtaRaceIntegrations.notify(player, message, msgType)
    if not isElement(player) then
        return
    end

    local cleanText = MtaRaceUtils.stripColorCodes(message)
    local infoboxRes = getResourceNameByKey("infobox", "spc_infobox")
    if Config.Integrations.useInfobox and isResourceRunning(infoboxRes) then
        local mappedType = msgType == "error" and "error" or (msgType == "success" and "success" or "info")
        exports[infoboxRes]:addNotification(player, cleanText, mappedType)
        return
    end

    outputChatBox(Config.General.chatTag .. cleanText, player, 255, 255, 255, true)
end

function MtaRaceIntegrations.isAuthorizedBuilder(player)
    if not isElement(player) then
        return false
    end

    local adminLevel = tonumber(getElementData(player, "acc:admin")) or 0
    if MtaRaceUtils.isFiniteNumber(adminLevel) and adminLevel >= Config.Builder.minAdminLevel then
        return true
    end

    return isPlayerInAclGroups(player, Config.Builder.aclGroups)
end

function MtaRaceIntegrations.isPoliceOnDuty(player)
    if not isElement(player) or getElementType(player) ~= "player" then
        return false
    end

    local adminRes = getResourceNameByKey("admin", "spc_admin")
    if Config.Police.checkAdminDuty and isResourceRunning(adminRes) and exports[adminRes]:isPlayerDuty(player) then
        return true
    end

    local dutyFaction = tonumber(getElementData(player, "char:dutyfaction"))
    if MtaRaceUtils.isFiniteNumber(dutyFaction) and Config.Police.extraPoliceFactions[dutyFaction] then
        return true
    end

    return isPlayerInAclGroups(player, Config.Police.policeAclGroups)
end

function MtaRaceIntegrations.getVehicleDisplayName(model)
    local modelId = tonumber(model)
    if not MtaRaceUtils.isFiniteNumber(modelId) then
        return "Desconhecido"
    end

    local carshopRes = getResourceNameByKey("carshop", "spc_carshop")
    if Config.Integrations.useCarshopNames and isResourceRunning(carshopRes) then
        local customName = exports[carshopRes]:getVehicleRealName(modelId)
        if customName and customName ~= "" and customName ~= "Desconhecido" then
            return customName
        end
    end

    return getVehicleNameFromModel(modelId) or ("Modelo " .. tostring(modelId))
end

function MtaRaceIntegrations.getTicketCount(player)
    local itemsRes = getResourceNameByKey("items", "spc_items")
    if not isElement(player) or not isResourceRunning(itemsRes) then
        return 0
    end
    local count = tonumber(exports[itemsRes]:getPlayerItemCount(player, Config.Ticket.itemId))
    return MtaRaceUtils.isFiniteNumber(count) and math.max(0, math.floor(count)) or 0
end

function MtaRaceIntegrations.consumeTicket(player, amount)
    local itemsRes = getResourceNameByKey("items", "spc_items")
    if not isElement(player) or not isResourceRunning(itemsRes) then
        return false
    end
    local num = tonumber(amount)
    local rawCount = MtaRaceUtils.isFiniteNumber(num) and num or Config.Ticket.requiredAmount
    local count = math.max(1, math.floor(rawCount))
    return exports[itemsRes]:takePlayerItemAmount(player, Config.Ticket.itemId, count) == true
end

function MtaRaceIntegrations.giveTicket(player, amount)
    local itemsRes = getResourceNameByKey("items", "spc_items")
    if not isElement(player) or not isResourceRunning(itemsRes) then
        return false
    end
    local num = tonumber(amount)
    local rawCount = MtaRaceUtils.isFiniteNumber(num) and num or Config.Ticket.giveAmount
    local count = math.max(1, math.floor(rawCount))
    return exports[itemsRes]:giveItem(player, Config.Ticket.itemId, 1, count, 0, true) == true
end

function MtaRaceIntegrations.getBalance(player, currency)
    if not isElement(player) then
        return 0
    end

    if currency == "dirty" then
        local itemsRes = getResourceNameByKey("items", "spc_items")
        if not isResourceRunning(itemsRes) then
            return 0
        end
        local dirty = tonumber(exports[itemsRes]:getPlayerItemCount(player, Config.Currency.dirtyItemId))
        return MtaRaceUtils.isFiniteNumber(dirty) and math.max(0, math.floor(dirty)) or 0
    end

    local clean = tonumber(getElementData(player, "char:money"))
    return MtaRaceUtils.isFiniteNumber(clean) and clean or 0
end

function MtaRaceIntegrations.debitMoney(player, amount, currency, reason)
    local num = tonumber(amount)
    if not MtaRaceUtils.isFiniteNumber(num) then
        return false
    end
    local value = math.floor(num)
    if value < 0 then
        return false
    end
    if value == 0 then
        return true
    end
    if not isElement(player) then
        return false
    end

    if currency == "dirty" then
        local itemsRes = getResourceNameByKey("items", "spc_items")
        if not isResourceRunning(itemsRes) then
            return false
        end
        local removed = exports[itemsRes]:takePlayerItemAmount(player, Config.Currency.dirtyItemId, value) == true
        if removed then
            MtaRaceIntegrations.logTransaction(player, "race_dirty_spend", value, reason)
        end
        return removed
    end

    local rawCurrent = tonumber(getElementData(player, "char:money"))
    local current = MtaRaceUtils.isFiniteNumber(rawCurrent) and rawCurrent or 0
    if current < value then
        return false
    end

    setElementData(player, "char:money", current - value)
    MtaRaceIntegrations.logTransaction(player, "race_clean_spend", value, reason)
    return true
end

function MtaRaceIntegrations.creditMoney(player, amount, currency, reason, skipAnalytics)
    local num = tonumber(amount)
    if not MtaRaceUtils.isFiniteNumber(num) then
        return false
    end
    local value = math.floor(num)
    if value <= 0 or not isElement(player) then
        return false
    end

    if currency == "dirty" then
        local itemsRes = getResourceNameByKey("items", "spc_items")
        if not isResourceRunning(itemsRes) then
            return false
        end
        local given = exports[itemsRes]:giveItem(player, Config.Currency.dirtyItemId, 1, value, 0, true) == true
        if given and not skipAnalytics then
            MtaRaceIntegrations.logTransaction(player, "race_dirty_earn", value, reason)
        end
        return given
    end

    local rawCurrent = tonumber(getElementData(player, "char:money"))
    local current = MtaRaceUtils.isFiniteNumber(rawCurrent) and rawCurrent or 0
    setElementData(player, "char:money", current + value)
    if not skipAnalytics then
        MtaRaceIntegrations.logTransaction(player, "race_clean_earn", value, reason)
    end
    return true
end

function MtaRaceIntegrations.logTransaction(player, transType, amount, description)
    if not Config.Integrations.useAnalytics or not isElement(player) or not isResourceRunning("mta_analytics_resource") then
        return
    end
    exports["mta_analytics_resource"]:logTransaction(player, transType, amount, description or "")
end

function MtaRaceIntegrations.logEvent(player, eventType, data)
    if not Config.Integrations.useAnalytics or not isElement(player) or not isResourceRunning("mta_analytics_resource") then
        return
    end
    exports["mta_analytics_resource"]:logEvent(player, eventType, data or {})
end

function MtaRaceIntegrations.sendDiscordLog(message)
    local discordRes = getResourceNameByKey("discordLogs", "spc_discordlogs")
    if not Config.Integrations.useDiscordLogs or not isResourceRunning(discordRes) then
        return
    end
    exports[discordRes]:sendDiscordMessage(Config.Integrations.discordChannelId, false, message)
end

function MtaRaceIntegrations.alertPoliceUnit(policePlayer, sampleRacer, circuitName, racerCount, zoneName, cityName)
    if not isElement(policePlayer) then
        return
    end

    local notifyResName = getResourceNameByKey("notifyPm", "notify_pm")
    if Config.Police.triggerNotifyPm and isResourceRunning(notifyResName) and isElement(sampleRacer) then
        local notifyRes = getResourceFromName(notifyResName)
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
    outputChatBox("#D9482F[CENTRAL 190]#ECE8DC " .. msg, policePlayer, 255, 255, 255, true)
end
