local function handlePanelKeyToggle(target)
    if isElement(target) and getElementData(target, "loggedin") then
        triggerClientEvent(target, "mta_racing:togglePanel", target)
    end
end

local function bindPlayerPanelKey(player)
    if isElement(player) then
        bindKey(player, Config.Keys.panel, "down", handlePanelKeyToggle)
    end
end

local function sendActionFeedback(player, ok, message, actionName)
    if not isElement(player) then
        return
    end
    triggerClientEvent(player, "mta_racing:actionFeedback", player, {
        ok = ok,
        message = message,
        action = actionName,
    })
end

addEventHandler("onResourceStart", resourceRoot, function()
    if not MtaRaceDB.init() then
        outputDebugString("[mta_racing] Abortando inicialização por falha de banco de dados.", 1)
        return
    end

    MtaRaceDB.exec("UPDATE mta_race_runs SET status = 'cancelled', ended_at = NOW() WHERE status IN ('lobby', 'countdown', 'running')")

    MtaRaceCircuits.loadAll(function()
        outputDebugString("[mta_racing] Circuitos carregados com sucesso.")
    end)

    MtaRaceVendor.init()
    MtaRaceManager.onStateChanged(MtaRaceSnapshot.broadcastToOpenPanels)

    for _, player in ipairs(getElementsByType("player")) do
        bindPlayerPanelKey(player)
        if getElementData(player, "loggedin") then
            MtaRacePayoutQueue.claimPendingForPlayer(player, false)
        end
    end
end)

addEventHandler("onResourceStop", resourceRoot, function()
    for _, player in ipairs(getElementsByType("player")) do
        unbindKey(player, Config.Keys.panel, "down", handlePanelKeyToggle)
    end
    MtaRaceManager.shutdownAll()
    MtaRaceVendor.destroy()
end)

addEventHandler("onPlayerJoin", root, function()
    bindPlayerPanelKey(source)
end)

addEventHandler("onPlayerQuit", root, function()
    MtaRaceSnapshot.unregisterOpenPanel(source)
end)

addEventHandler("onElementDataChange", root, function(key, _, newValue)
    if key == "loggedin" and newValue == true and isElement(source) and getElementType(source) == "player" then
        MtaRacePayoutQueue.claimPendingForPlayer(source, false)
    end
end)

addCommandHandler(Config.Commands.panel, function(player)
    if not getElementData(player, "loggedin") then
        return
    end
    triggerClientEvent(player, "mta_racing:togglePanel", player)
end)

addCommandHandler(Config.Commands.builder, function(player)
    if not MtaRaceIntegrations.isAuthorizedBuilder(player) then
        MtaRaceIntegrations.notify(player, "Apenas Staff ou pessoas autorizadas podem criar circuitos.", "error")
        return
    end
    triggerClientEvent(player, "mta_racing:startBuilderMode", player)
end)

addCommandHandler(Config.Commands.claimPayout or "resgatarcorrida", function(player)
    if not getElementData(player, "loggedin") then
        return
    end
    MtaRacePayoutQueue.claimPendingForPlayer(player, true)
end)

addEvent("mta_racing:requestSnapshot", true)
addEventHandler("mta_racing:requestSnapshot", root, function()
    if isElement(client) then
        MtaRaceSnapshot.registerOpenPanel(client)
        MtaRacePayoutQueue.claimPendingForPlayer(client, false)
        MtaRaceSnapshot.sendToPlayer(client)
    end
end)

addEvent("mta_racing:panelClosed", true)
addEventHandler("mta_racing:panelClosed", root, function()
    if isElement(client) then
        MtaRaceSnapshot.unregisterOpenPanel(client)
    end
end)

addEvent("mta_racing:requestRunDetails", true)
addEventHandler("mta_racing:requestRunDetails", root, function(runId)
    local requester = client
    if not isElement(requester) then
        return
    end
    MtaRaceDB.fetchRunDetails(runId, function(details)
        if isElement(requester) then
            triggerClientEvent(requester, "mta_racing:receiveRunDetails", requester, details)
        end
    end)
end)

addEvent("mta_racing:createRun", true)
addEventHandler("mta_racing:createRun", root, function(circuitId)
    local requester = client
    if not isElement(requester) then
        return
    end
    MtaRaceManager.createRun(requester, circuitId, function(ok, res)
        if not isElement(requester) then
            return
        end
        local msg = ok and ("Sala #" .. res.id .. " criada! Aguarde pilotos ou dê a largada.") or tostring(res)
        MtaRaceIntegrations.notify(requester, msg, ok and "success" or "error")
        sendActionFeedback(requester, ok, msg, "createRun")
    end)
end)

addEvent("mta_racing:joinRun", true)
addEventHandler("mta_racing:joinRun", root, function(runId)
    if not isElement(client) then
        return
    end
    local ok, res = MtaRaceManager.joinRun(client, runId)
    local msg = ok and ("Você entrou na sala #" .. res.id .. "!") or tostring(res)
    MtaRaceIntegrations.notify(client, msg, ok and "success" or "error")
    sendActionFeedback(client, ok, msg, "joinRun")
end)

addEvent("mta_racing:leaveRun", true)
addEventHandler("mta_racing:leaveRun", root, function()
    if not isElement(client) then
        return
    end
    local ok, err = MtaRaceManager.leaveRun(client)
    local msg = ok and "Você saiu da corrida." or tostring(err)
    MtaRaceIntegrations.notify(client, msg, ok and "info" or "error")
    sendActionFeedback(client, ok, msg, "leaveRun")
end)

addEvent("mta_racing:startRun", true)
addEventHandler("mta_racing:startRun", root, function(runId)
    if not isElement(client) then
        return
    end
    local ok, err = MtaRaceManager.startRun(client, runId)
    local msg = ok and "Largada autorizada! Contagem regressiva iniciada." or tostring(err)
    MtaRaceIntegrations.notify(client, msg, ok and "success" or "error")
    sendActionFeedback(client, ok, msg, "startRun")
end)

addEvent("mta_racing:placeBet", true)
addEventHandler("mta_racing:placeBet", root, function(runId, targetCharId, amount)
    if not isElement(client) then
        return
    end
    local ok, res = MtaRaceManager.placeSideBet(client, runId, targetCharId, amount)
    local msg = ok and ("Aposta registrada em " .. res.targetName .. "!") or tostring(res)
    MtaRaceIntegrations.notify(client, msg, ok and "success" or "error")
    sendActionFeedback(client, ok, msg, "placeBet")
end)

addEvent("mta_racing:saveCircuit", true)
addEventHandler("mta_racing:saveCircuit", root, function(payload)
    local requester = client
    if not isElement(requester) then
        return
    end
    MtaRaceCircuits.createCircuit(requester, payload, function(ok, res)
        if not isElement(requester) then
            return
        end
        local msg = ok and ("Circuito '" .. res.name .. "' salvo com sucesso!") or tostring(res)
        MtaRaceIntegrations.notify(requester, msg, ok and "success" or "error")
        sendActionFeedback(requester, ok, msg, "saveCircuit")
        if ok then
            MtaRaceSnapshot.invalidateHistoryCache()
            MtaRaceSnapshot.broadcastToOpenPanels()
        end
    end)
end)

addEvent("mta_racing:toggleCircuit", true)
addEventHandler("mta_racing:toggleCircuit", root, function(circuitId, isActive)
    if not isElement(client) then
        return
    end
    local ok, res = MtaRaceCircuits.toggleActive(client, circuitId, isActive)
    local msg = ok and "Status do circuito atualizado." or tostring(res)
    MtaRaceIntegrations.notify(client, msg, ok and "success" or "error")
    sendActionFeedback(client, ok, msg, "toggleCircuit")
    if ok then
        MtaRaceSnapshot.invalidateHistoryCache()
        MtaRaceSnapshot.broadcastToOpenPanels()
    end
end)

function getPublicRaceSnapshot()
    local lobbies, liveRuns = MtaRaceManager.getPublicActiveState()
    return {
        circuits = MtaRaceCircuits.listPublic(),
        lobbies = lobbies,
        liveRuns = liveRuns,
    }
end
