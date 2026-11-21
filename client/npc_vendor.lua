local function isNearVendor()
    local cfg = MtaRaceConfig.NpcVendor
    local px, py, pz = getElementPosition(localPlayer)
    if getElementDimension(localPlayer) ~= cfg.dimension or getElementInterior(localPlayer) ~= cfg.interior then
        return false, 999
    end
    local dist = getDistanceBetweenPoints3D(px, py, pz, cfg.x, cfg.y, cfg.z)
    return dist <= cfg.interactRadius, dist
end

addEventHandler("onClientPedDamage", root, function()
    if getElementData(source, "mta_race:vendorPed") then
        cancelEvent()
    end
end)

addEventHandler("onClientRender", root, function()
    local cfg = Config.NpcVendor
    if not cfg.enabled or not getElementData(localPlayer, "loggedin") then
        return
    end
    if getElementDimension(localPlayer) ~= cfg.dimension or getElementInterior(localPlayer) ~= cfg.interior then
        return
    end

    local px, py, pz = getElementPosition(localPlayer)
    local drawDist = getDistanceBetweenPoints3D(px, py, pz, cfg.x, cfg.y, cfg.z)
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

    local titleFont = MtaRaceFonts.get("uiBold")
    local keyFont = MtaRaceFonts.get("displayMd")
    local label = near
        and string.format("COMPRAR CHIP OBD #372  •  R$ %d", Config.Ticket.priceClean)
        or string.upper(cfg.title)
    local keyLabel = string.upper(Config.Keys.npcInteract)
    local textW = dxGetTextWidth(label, 1.0, titleFont)
    local badgeW = near and 28 or 0
    local boxW = textW + badgeW + (near and 36 or 28)
    local boxH = 30
    local x0 = math.floor(sx - boxW / 2)
    local y0 = math.floor(sy - boxH / 2)

    dxDrawRectangle(x0, y0, boxW, boxH, MtaRaceTheme.rgba("bg1", 235))
    dxDrawRectangle(x0, y0, boxW, 2, MtaRaceTheme.rgba("signal", 255))

    if near then
        dxDrawRectangle(x0 + 8, y0 + 5, 22, 20, MtaRaceTheme.rgba("signal", 255))
        dxDrawText(keyLabel, x0 + 8, y0 + 5, x0 + 30, y0 + 25, MtaRaceTheme.rgba("bg0", 255), 0.9, keyFont, "center", "center")
        dxDrawText(label, x0 + 36, y0 + 2, x0 + boxW - 10, y0 + boxH, MtaRaceTheme.rgba("ink", 245), 1.0, titleFont, "left", "center")
    else
        dxDrawText(label, x0, y0 + 2, x0 + boxW, y0 + boxH, MtaRaceTheme.rgba("inkDim", 235), 1.0, titleFont, "center", "center")
    end
end)

local function tryBuyTicketFromVendor()
    if not Config.NpcVendor.enabled or isCursorShowing() or isPedInVehicle(localPlayer) then
        return
    end
    if isNearVendor() then
        triggerServerEvent("mta_racing:buyTicket", localPlayer)
    end
end

bindKey(MtaRaceConfig.Keys.npcInteract, "down", tryBuyTicketFromVendor)
