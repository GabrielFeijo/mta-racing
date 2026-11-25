MtaRaceHud = {}

local hudState = nil
local radarPingUntil = 0
local radarPingStart = 0
local isHudHooked = false
local goUntilTick = 0
local GO_SHOW_MS = 900
local rowFonts = { sm = "default", mono = "default" }

local function fadeMs()
    return MtaRaceTheme.hud.fadeMs or 160
end

local function formatClockSec(ms)
    local totalSec = math.max(0, math.ceil((tonumber(ms) or 0) / 1000))
    local m = math.floor(totalSec / 60)
    local s = totalSec % 60
    return string.format("%02d:%02d", m, s)
end

local function getStatBarColorName(percent)
    if percent <= 25 then
        return "signal"
    end
    if percent <= 55 then
        return "warn"
    end
    return "ok"
end

local function getAbandonText(abandonMode, remainSec)
    if abandonMode == "seatbelt" then
        return string.format("Ejetado sem cinto — volte em %ds", remainSec)
    end
    if abandonMode == "moto" then
        return string.format("Arremessado — volte à moto em %ds", remainSec)
    end
    return string.format("Fora do veículo — volte em %ds", remainSec)
end

local function drawMeterRow(cx, y, w, label, valueText, ratio, fillName, valueColorName, fonts, mult, scale)
    local rowH = MtaRaceUi.px(18, scale)
    local x = cx - math.floor(w / 2)
    MtaRaceUi.label(label, x, y, math.floor(w / 2), rowH - 4, "inkDim", 255 * mult, fonts.sm, "left", "center")
    MtaRaceUi.label(valueText, x + math.floor(w / 2), y, math.floor(w / 2), rowH - 4, valueColorName or "ink", 255 * mult, fonts.mono, "right", "center")
    MtaRaceUi.meter(x, y + rowH - 3, w, ratio, fillName, mult, 2)
end

local function renderGo(now, screenW, screenH, scale)
    local t = (goUntilTick - now) / GO_SHOW_MS
    local a = math.min(1, MtaRaceUi.fadeAlpha(goUntilTick - GO_SHOW_MS, now, fadeMs()), math.min(1, t * 3))
    local font = MtaRaceFonts.get("displayHuge")
    local y = math.floor(screenH * MtaRaceTheme.hud.topOffsetRatio)
    MtaRaceUi.label("GO", 0, y, screenW, MtaRaceUi.px(84, scale), "signal", 255 * a, font, "center", "center", 1.0, true)
end

local function renderCountdown(now, screenW, screenH, scale)
    local fHuge = MtaRaceFonts.get("displayHuge")
    local fReg = MtaRaceFonts.get("uiReg")
    local fSm = MtaRaceFonts.get("uiSm")
    local P = function(n) return MtaRaceUi.px(n, scale) end

    local totalSec = math.max(1, hudState.countdownSec or 5)
    local remainMs = math.max(0, hudState.countdownEndTick - now)
    local remainSec = math.max(1, math.ceil(remainMs / 1000))
    local elapsedSec = math.min(totalSec, totalSec - remainSec + 1)
    local isLast = remainSec == 1
    local colorName = isLast and "signal" or "ink"

    local masterA = MtaRaceUi.fadeAlpha(hudState.shownTick, now, fadeMs())

    local intoSecMs = 1000 - (remainMs - (remainSec - 1) * 1000)
    local e = MtaRaceUi.easeOutCubic(intoSecMs / fadeMs())
    local numScale = 1.0 + 0.14 * (1 - e)
    local numA = masterA * (0.35 + 0.65 * e)

    local topY = math.floor(screenH * MtaRaceTheme.hud.topOffsetRatio)
    local numH = P(84)
    MtaRaceUi.label(tostring(remainSec), 0, topY, screenW, numH, colorName, 255 * numA, fHuge, "center", "center", numScale, true)

    local dots = MtaRaceUtils.clamp(totalSec, 3, 5)
    local lit = math.ceil(elapsedSec / totalSec * dots)
    local dotS = P(6)
    local gap = P(14)
    local rowW = dots * dotS + (dots - 1) * gap
    local dx = math.floor((screenW - rowW) / 2)
    local dy = topY + numH + P(6)
    for i = 1, dots do
        local x = dx + (i - 1) * (dotS + gap)
        dxDrawRectangle(x - 1, dy - 1, dotS + 2, dotS + 2, MtaRaceUi.color("bg0", 160, masterA))
        if i <= lit then
            local name = (isLast and i == lit) and "signal" or "ink"
            dxDrawRectangle(x, dy, dotS, dotS, MtaRaceUi.color(name, 255, masterA))
        else
            dxDrawRectangle(x, dy, dotS, dotS, MtaRaceUi.color("lineStrong", 255, masterA))
        end
    end

    local textY = dy + dotS + P(12)
    MtaRaceUi.label("Prepare-se para a largada", 0, textY, screenW, P(20), "ink", 255 * masterA, fReg, "center", "center", 1.0, true)

    local vehicle = getPedOccupiedVehicle(localPlayer)
    if Config.UI.hudShowSeatbelt and isElement(vehicle) and MtaRaceUtils.vehicleSupportsSeatbelt(vehicle) and not MtaRaceUtils.isSeatbeltFastened(localPlayer, vehicle) then
        local beltKey = Config.Race.seatbeltKeyLabel or "X"
        MtaRaceUi.label("Aperte [" .. beltKey .. "] para travar o cinto", 0, textY + P(20), screenW, P(18), "inkDim", 255 * masterA, fSm, "center", "center", 1.0, true)
    end
end

local function renderRunning(now, screenW, screenH, scale)
    local fPos = MtaRaceFonts.get("displayLg")
    local fBold = MtaRaceFonts.get("uiBold")
    local fSm = MtaRaceFonts.get("uiSm")
    local fMono = MtaRaceFonts.get("monoMd")
    local fMonoSm = MtaRaceFonts.get("monoSm")
    local P = function(n) return MtaRaceUi.px(n, scale) end

    local mult = MtaRaceUi.fadeAlpha(hudState.phaseTick, now, fadeMs())

    local vehicle = getPedOccupiedVehicle(localPlayer)
    local inVehicle = isElement(vehicle)
    local showEngine = inVehicle and Config.UI.hudShowEngineHealth
    local showSeatbelt = inVehicle and Config.UI.hudShowSeatbelt and MtaRaceUtils.vehicleSupportsSeatbelt(vehicle)
    local rows = (showEngine and 1 or 0) + (showSeatbelt and 1 or 0)

    local padX, padY = P(16), P(10)
    local posH, timeH, infoH, rowH, hintH, gap = P(38), P(24), P(18), P(18), P(16), P(6)
    local meterW = P(220)
    local panelW = meterW + padX * 2
    local hasHint = hudState.phase == "running"
    local contentH = posH + timeH + infoH + rows * rowH + (hasHint and hintH or 0) + gap
    local panelH = contentH + padY * 2
    local cx = math.floor(screenW / 2)
    local panelX = cx - math.floor(panelW / 2)
    local bottomY = screenH - P(MtaRaceTheme.hud.bottomOffset)
    local blockTop = bottomY - panelH

    MtaRaceUi.panel(panelX, blockTop, panelW, panelH, "bg0", 190, "line", mult, 175)

    local y = blockTop + padY

    local posText = string.format("%d/%d", hudState.position or 1, hudState.totalRacers or 1)
    MtaRaceUi.label(posText, panelX, y, panelW, posH, "brass", 255 * mult, fPos, "center", "center")
    y = y + posH

    local remainingMs
    if hudState.serverRemainingMs and hudState.serverSyncTick then
        remainingMs = math.max(0, hudState.serverRemainingMs - (now - hudState.serverSyncTick))
    else
        local elapsed = now - (hudState.raceStartTick or now)
        remainingMs = math.max(0, (hudState.timeLimitSec * 1000) - elapsed)
    end
    local criticalMs = (Config.UI.hudCriticalTimeSec or 20) * 1000
    local timeName = remainingMs <= criticalMs and "signal" or "ink"
    MtaRaceUi.label(formatClockSec(remainingMs), panelX, y, panelW, timeH, timeName, 255 * mult, fMono, "center", "center")
    y = y + timeH

    local totalLaps = math.max(1, hudState.totalLaps or 1)
    local currentLap = MtaRaceUtils.clamp(hudState.lap or 1, 1, totalLaps)
    local totalCps = math.max(1, hudState.totalCps or 1)
    local currentCp = MtaRaceUtils.clamp(hudState.cp or 1, 1, totalCps)
    local infoText = string.format("CP %d/%d", currentCp, totalCps)
    if totalLaps > 1 then
        infoText = string.format("Volta %d/%d  ·  %s", currentLap, totalLaps, infoText)
    end
    MtaRaceUi.label(infoText, panelX, y, panelW, infoH, "inkDim", 255 * mult, fBold, "center", "center")
    y = y + infoH + gap

    rowFonts.sm = fSm
    rowFonts.mono = fMonoSm
    if showEngine then
        local pct = MtaRaceUtils.getVehicleEnginePercent(vehicle)
        local name = getStatBarColorName(pct)
        drawMeterRow(cx, y, meterW, "Motor", string.format("%d%%", math.floor(pct + 0.5)), pct / 100, name, "ink", rowFonts, mult, scale)
        y = y + rowH
    end
    if showSeatbelt then
        local fastened = MtaRaceUtils.isSeatbeltFastened(localPlayer, vehicle)
        if fastened then
            drawMeterRow(cx, y, meterW, "Cinto", "TRAVADO", 1, "ok", "ok", rowFonts, mult, scale)
        else
            local beltKey = Config.Race.seatbeltKeyLabel or "X"
            drawMeterRow(cx, y, meterW, "Cinto", "APERTE [" .. beltKey .. "]", 0, "signal", "signal", rowFonts, mult, scale)
        end
        y = y + rowH
    end

    if hasHint then
        MtaRaceUi.label("Explosão ou perda total elimina", panelX, y, panelW, hintH, "inkDim", 190 * mult, fSm, "center", "center")
    end

    local alertY = blockTop - P(8)
    local alertH = P(18)
    if hudState.abandonEndTick and now < hudState.abandonEndTick then
        local abandonRemainMs = hudState.abandonEndTick - now
        local remainSec = math.max(1, math.ceil(abandonRemainMs / 1000))
        local total = math.max(1, hudState.abandonTotalMs or abandonRemainMs)
        local a = MtaRaceUi.fadeAlpha(hudState.abandonStartTick, now, fadeMs())
        local barY = alertY - 2
        MtaRaceUi.meter(cx - math.floor(meterW / 2), barY, meterW, abandonRemainMs / total, "signal", a, 2)
        MtaRaceUi.label(getAbandonText(hudState.abandonMode, remainSec), 0, barY - alertH - P(2), screenW, alertH, "signal", 255 * a, fBold, "center", "center", 1.0, true)
        alertY = barY - alertH - P(10)
    end

    if now < radarPingUntil then
        local a = MtaRaceUi.fadeAlpha(radarPingStart, now, fadeMs())
        MtaRaceUi.label("Sinal de radar policial detectado", 0, alertY - alertH, screenW, alertH, "signal", 255 * a, fBold, "center", "center", 1.0, true)
    end
end

local function renderHud()
    if not hudState or not hudState.active then
        return
    end

    local now = getTickCount()
    local screenW, screenH = guiGetScreenSize()
    local scale = MtaRaceUi.scale(screenH)

    if hudState.phase == "countdown" then
        renderCountdown(now, screenW, screenH, scale)
        return
    end

    if now < goUntilTick then
        renderGo(now, screenW, screenH, scale)
    end
    renderRunning(now, screenW, screenH, scale)
end

function MtaRaceHud.startCountdown(countdownSec, totalLaps, totalCps, timeLimitSec, initialTotalRacers)
    local now = getTickCount()
    goUntilTick = 0
    hudState = {
        active = true,
        phase = "countdown",
        countdownSec = countdownSec,
        countdownEndTick = now + (countdownSec * 1000),
        raceStartTick = now + (countdownSec * 1000),
        timeLimitSec = timeLimitSec,
        serverRemainingMs = nil,
        serverSyncTick = nil,
        lap = 1,
        totalLaps = totalLaps,
        cp = 1,
        totalCps = totalCps,
        position = 1,
        totalRacers = initialTotalRacers or 1,
        abandonEndTick = nil,
        abandonStartTick = nil,
        abandonTotalMs = nil,
        abandonMode = false,
        shownTick = now,
        phaseTick = now,
    }
    if not isHudHooked then
        addEventHandler("onClientRender", root, renderHud)
        isHudHooked = true
    end
end

function MtaRaceHud.setRunning()
    if not hudState then
        return
    end
    local now = getTickCount()
    hudState.phase = "running"
    hudState.raceStartTick = now
    hudState.phaseTick = now
    hudState.abandonEndTick = nil
    hudState.abandonStartTick = nil
    hudState.abandonTotalMs = nil
    hudState.abandonMode = false
    goUntilTick = now + GO_SHOW_MS
end

function MtaRaceHud.updateProgress(lap, cp, position, totalRacers, remainingMs)
    if not hudState then
        return
    end
    hudState.lap = lap or hudState.lap
    hudState.cp = cp or hudState.cp
    hudState.position = position or hudState.position
    hudState.totalRacers = totalRacers or hudState.totalRacers
    if remainingMs ~= nil then
        hudState.serverRemainingMs = remainingMs
        hudState.serverSyncTick = getTickCount()
    end
end

function MtaRaceHud.stop()
    hudState = nil
    radarPingUntil = 0
    radarPingStart = 0
    goUntilTick = 0
    if isHudHooked then
        removeEventHandler("onClientRender", root, renderHud)
        isHudHooked = false
    end
end

addEvent("mta_racing:radarPulsePing", true)
addEventHandler("mta_racing:radarPulsePing", root, function()
    local now = getTickCount()
    radarPingStart = now
    radarPingUntil = now + (Config.Police.radarPingDisplayMs or 1800)
end)

addEvent("mta_racing:abandonCountdown", true)
addEventHandler("mta_racing:abandonCountdown", root, function(graceSec, ejectMode)
    if not hudState then
        return
    end
    local sec = tonumber(graceSec) or 0
    if sec > 0 then
        local now = getTickCount()
        hudState.abandonEndTick = now + (sec * 1000)
        hudState.abandonStartTick = now
        hudState.abandonTotalMs = sec * 1000
        hudState.abandonMode = ejectMode or false
        return
    end
    hudState.abandonEndTick = nil
    hudState.abandonStartTick = nil
    hudState.abandonTotalMs = nil
    hudState.abandonMode = false
end)
