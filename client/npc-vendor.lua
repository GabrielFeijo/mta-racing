local vendorColSphere = nil
local isRenderHooked = false

local function isNearVendor()
    local cfg = Config.NpcVendor
    local px, py, pz = getElementPosition(localPlayer)
    if getElementDimension(localPlayer) ~= cfg.dimension or getElementInterior(localPlayer) ~= cfg.interior then
        return false, 999
    end
    local dist = getDistanceBetweenPoints3D(px, py, pz, cfg.x, cfg.y, cfg.z)
    return dist <= cfg.interactRadius, dist
end

local function onVendorRender()
    local cfg = Config.NpcVendor
    if not cfg.enabled or not getElementData(localPlayer, "loggedin") then
        return
    end
    if getElementDimension(localPlayer) ~= cfg.dimension or getElementInterior(localPlayer) ~= cfg.interior then
        return
    end

    local px, py, pz = getElementPosition(localPlayer)
    local drawDist = getDistanceBetweenPoints3D(px, py, pz, cfg.x, cfg.y, cfg.z)
    if drawDist > 70 then
        return
    end

    local near = drawDist <= cfg.interactRadius
    if drawDist <= 65 then
        MtaRaceMarkers.drawVendorBeacon(cfg, getTickCount(), near)
    end

    if drawDist > (cfg.labelDrawDistance or 14) then
        return
    end

    local sx, sy = getScreenFromWorldPosition(cfg.x, cfg.y, cfg.z + 1.18)
    if not sx or not sy then
        return
    end

    local _, screenH = guiGetScreenSize()
    local scale = MtaRaceUi.scale(screenH)
    local P = function(n) return MtaRaceUi.px(n, scale) end
    local titleFont = MtaRaceFonts.get("uiBold")
    local keyFont = MtaRaceFonts.get("displayMd")
    local label = near
        and string.format("Comprar Chip OBD #%d · R$ %d", Config.Ticket.itemId, Config.Ticket.priceClean)
        or cfg.title
    local keyLabel = string.upper(Config.Keys.npcInteract)
    local textW = math.ceil(dxGetTextWidth(label, 1.0, titleFont))
    local badgeW = near and P(22) or 0
    local boxW = textW + badgeW + (near and P(30) or P(24))
    local boxH = P(30)
    local x0 = math.floor(sx - boxW / 2)
    local y0 = math.floor(sy - boxH / 2)

    MtaRaceUi.panel(x0, y0, boxW, boxH, "bg1", 235, "line", 1.0, 255)
    dxDrawRectangle(x0, y0, boxW, 2, MtaRaceTheme.rgba("signal", 255))

    if near then
        local keyX = x0 + P(8)
        local keyY = y0 + P(5)
        local keyH = boxH - P(10)
        dxDrawRectangle(keyX, keyY, badgeW, keyH, MtaRaceTheme.rgba("signal", 255))
        MtaRaceUi.label(keyLabel, keyX, keyY, badgeW, keyH, "bg0", 255, keyFont, "center", "center")
        MtaRaceUi.label(label, keyX + badgeW + P(8), y0 + 1, textW, boxH - 1, "ink", 245, titleFont, "left", "center")
    else
        MtaRaceUi.label(label, x0, y0 + 1, boxW, boxH - 1, "inkDim", 235, titleFont, "center", "center")
    end
end

local function hookVendorRender()
    if not isRenderHooked then
        addEventHandler("onClientRender", root, onVendorRender)
        isRenderHooked = true
    end
end

local function unhookVendorRender()
    if isRenderHooked then
        removeEventHandler("onClientRender", root, onVendorRender)
        isRenderHooked = false
    end
end

addEventHandler("onClientPedDamage", root, function()
    if getElementData(source, "mta_race:vendorPed") then
        cancelEvent()
    end
end)

local function tryBuyTicketFromVendor()
    if not Config.NpcVendor.enabled or not getElementData(localPlayer, "loggedin") then
        return
    end
    if isChatBoxInputActive() or isConsoleActive() or isCursorShowing() or isPedInVehicle(localPlayer) then
        return
    end
    if MtaRaceBuilder and MtaRaceBuilder.isActive() then
        return
    end
    if isNearVendor() then
        triggerServerEvent("mta_racing:buyTicket", localPlayer)
    end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
    local cfg = Config.NpcVendor
    if not cfg.enabled then
        return
    end

    vendorColSphere = createColSphere(cfg.x, cfg.y, cfg.z, 70)
    if isElement(vendorColSphere) then
        setElementDimension(vendorColSphere, cfg.dimension)
        setElementInterior(vendorColSphere, cfg.interior)
        addEventHandler("onClientColShapeHit", vendorColSphere, function(el)
            if el == localPlayer then
                hookVendorRender()
            end
        end)
        addEventHandler("onClientColShapeLeave", vendorColSphere, function(el)
            if el == localPlayer then
                unhookVendorRender()
            end
        end)
        if isElementWithinColShape(localPlayer, vendorColSphere) then
            hookVendorRender()
        end
    end

    bindKey(Config.Keys.npcInteract, "down", tryBuyTicketFromVendor)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    unhookVendorRender()
    if Config.NpcVendor.enabled then
        unbindKey(Config.Keys.npcInteract, "down", tryBuyTicketFromVendor)
    end
    if isElement(vendorColSphere) then
        destroyElement(vendorColSphere)
    end
    vendorColSphere = nil
end)
