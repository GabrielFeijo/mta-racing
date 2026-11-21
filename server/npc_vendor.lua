MtaRaceVendor = {}

local vendorPed = nil
local buyCooldowns = {}

function MtaRaceVendor.init()
    local cfg = Config.NpcVendor
    if not cfg.enabled then
        return
    end
    vendorPed = createPed(cfg.skinId, cfg.x, cfg.y, cfg.z, cfg.rot)
    if isElement(vendorPed) then
        setElementInterior(vendorPed, cfg.interior)
        setElementDimension(vendorPed, cfg.dimension)
        setElementFrozen(vendorPed, true)
        setElementData(vendorPed, "mta_race:vendorPed", true)
    end

    if cfg.showMapBlip and isElement(vendorPed) then
        local mc = cfg.markerColor or { 217, 72, 47, 255 }
        local blip = createBlipAttachedTo(vendorPed, cfg.blipIcon or 55, 2, mc[1], mc[2], mc[3], 255, 0, cfg.blipDistance or 250)
        setElementData(blip, "blipName", cfg.title)
    end
end

function MtaRaceVendor.destroy()
    if isElement(vendorPed) then destroyElement(vendorPed) end
    vendorPed = nil
    buyCooldowns = {}
end

local function handleBuyTicket(player)
    if not Config.NpcVendor.enabled then
        return
    end
    if not isElement(player) or not getElementData(player, "loggedin") then
        return
    end
    if Config.Race.blockPoliceFromJoining and MtaRaceIntegrations.isPoliceOnDuty(player) then
        MtaRaceIntegrations.notify(player, "Policiais em serviço não negociam com contatos clandestinos.", "error")
        return
    end

    local now = getTickCount()
    if buyCooldowns[player] and (now - buyCooldowns[player]) < MtaRaceConfig.Ticket.npcBuyCooldownMs then
        return
    end
    buyCooldowns[player] = now

    local cfg = MtaRaceConfig.NpcVendor
    local px, py, pz = getElementPosition(player)
    if getDistanceBetweenPoints3D(px, py, pz, cfg.x, cfg.y, cfg.z) > (cfg.interactRadius + 2.0) then
        MtaRaceIntegrations.notify(player, "Aproxime-se do contato clandestino para comprar o chip.", "error")
        return
    end

    local price = MtaRaceConfig.Ticket.priceClean
    if MtaRaceIntegrations.getBalance(player, "clean") < price then
        MtaRaceIntegrations.notify(player, string.format("Você precisa de R$ %d em dinheiro limpo.", price), "error")
        return
    end

    local giveCount = Config.Ticket.giveAmount or 1

    if not MtaRaceIntegrations.giveTicket(player, giveCount) then
        MtaRaceIntegrations.notify(player, "Mochila cheia! Libere espaço antes de comprar o Chip de Racha.", "error")
        return
    end

    MtaRaceIntegrations.debitMoney(player, price, "clean", string.format("Compra Chip de Racha Clandestino (Item %d)", Config.Ticket.itemId))
    MtaRaceIntegrations.notify(player, string.format("Você comprou %dx Chip de Racha Clandestino por R$ %d!", giveCount, price), "success")
    MtaRaceIntegrations.logEvent(player, "mta_race_ticket_buy", { price = price })
end

addEvent("mta_racing:buyTicket", true)
addEventHandler("mta_racing:buyTicket", root, function()
    if isElement(client) then
        handleBuyTicket(client)
    end
end)

addEventHandler("onPlayerQuit", root, function()
    buyCooldowns[source] = nil
end)
