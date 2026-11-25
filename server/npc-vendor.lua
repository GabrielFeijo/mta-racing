MtaRaceVendor = {}

local vendorPed = nil
local vendorBlip = nil
local buyCooldowns = {}
local antiSpamGuard = {}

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
        vendorBlip = createBlipAttachedTo(vendorPed, cfg.blipIcon or 55, 2, mc[1], mc[2], mc[3], 255, 0, cfg.blipDistance or 250)
        if isElement(vendorBlip) then
            setElementData(vendorBlip, "blipName", cfg.title)
        end
    end
end

function MtaRaceVendor.destroy()
    if isElement(vendorBlip) then destroyElement(vendorBlip) end
    if isElement(vendorPed) then destroyElement(vendorPed) end
    vendorBlip = nil
    vendorPed = nil
    buyCooldowns = {}
    antiSpamGuard = {}
end

local function handleBuyTicket(player)
    if not Config.NpcVendor.enabled then
        return
    end
    if not isElement(player) or not getElementData(player, "loggedin") then
        return
    end

    local now = getTickCount()
    if antiSpamGuard[player] and (now - antiSpamGuard[player]) < 300 then
        return
    end
    antiSpamGuard[player] = now

    if isPedInVehicle(player) then
        MtaRaceIntegrations.notify(player, "Saia do veículo para negociar com o contato clandestino.", "error")
        return
    end
    if Config.Race.blockPoliceFromJoining and MtaRaceIntegrations.isPoliceOnDuty(player) then
        MtaRaceIntegrations.notify(player, "Policiais em serviço não negociam com contatos clandestinos.", "error")
        return
    end

    local cfg = Config.NpcVendor
    if getElementDimension(player) ~= cfg.dimension or getElementInterior(player) ~= cfg.interior then
        MtaRaceIntegrations.notify(player, "Aproxime-se do contato clandestino para comprar o chip.", "error")
        return
    end

    local px, py, pz = getElementPosition(player)
    if getDistanceBetweenPoints3D(px, py, pz, cfg.x, cfg.y, cfg.z) > (cfg.interactRadius + 2.0) then
        MtaRaceIntegrations.notify(player, "Aproxime-se do contato clandestino para comprar o chip.", "error")
        return
    end

    if buyCooldowns[player] and (now - buyCooldowns[player]) < Config.Ticket.npcBuyCooldownMs then
        return
    end

    local price = Config.Ticket.priceClean
    if MtaRaceIntegrations.getBalance(player, "clean") < price then
        MtaRaceIntegrations.notify(player, string.format("Você precisa de R$ %d em dinheiro limpo.", price), "error")
        return
    end

    buyCooldowns[player] = now

    local reason = string.format("Compra Chip de Racha Clandestino (Item %d)", Config.Ticket.itemId)
    if not MtaRaceIntegrations.debitMoney(player, price, "clean", reason) then
        MtaRaceIntegrations.notify(player, "Não foi possível debitar o valor do chip.", "error")
        return
    end

    local giveCount = Config.Ticket.giveAmount or 1
    if not MtaRaceIntegrations.giveTicket(player, giveCount) then
        MtaRaceIntegrations.creditMoney(player, price, "clean", "Estorno mochila cheia (Chip #" .. Config.Ticket.itemId .. ")", true)
        MtaRaceIntegrations.notify(player, "Mochila cheia! Libere espaço antes de comprar o Chip de Racha.", "error")
        return
    end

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
    antiSpamGuard[source] = nil
end)
