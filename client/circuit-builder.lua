MtaRaceBuilder = {}

local active = false
local draft = nil
local previewBlips = {}

local function clearPreviewElements()
    for _, el in ipairs(previewBlips) do
        if isElement(el) then destroyElement(el) end
    end
    previewBlips = {}
end

local function rebuildPreviewElements()
    clearPreviewElements()
    if not draft then
        return
    end

    local bCfg = Config.Builder
    local cpColor = bCfg.checkpointMarkerColor
    local blipDist = Config.WorldVisuals.blipVisibleDistance or 6000

    for idx, cp in ipairs(draft.checkpoints) do
        local b = createBlip(cp.x, cp.y, cp.z, Config.WorldVisuals.checkpointBlipIcon, 1, cpColor[1], cpColor[2], cpColor[3], 220, 1, blipDist)
        setElementData(b, "blipName", "CP #" .. idx)
        table.insert(previewBlips, b)
    end
end

local function getCurrentPose()
    local vehicle = getPedOccupiedVehicle(localPlayer)
    local target = isElement(vehicle) and vehicle or localPlayer
    local x, y, z = getElementPosition(target)
    local _, _, rz = getElementRotation(target)
    return {
        x = math.floor(x * 1000 + 0.5) / 1000,
        y = math.floor(y * 1000 + 0.5) / 1000,
        z = math.floor(z * 1000 + 0.5) / 1000,
        rot = math.floor(rz * 10 + 0.5) / 10,
    }
end

local function drawKeycapItem(x, y, keyStr, descStr, keyFont, descFont)
    local keyW = math.max(24, dxGetTextWidth(keyStr, 1.0, keyFont) + 12)
    local descW = dxGetTextWidth(descStr, 1.0, descFont)
    dxDrawRectangle(x, y, keyW, 20, MtaRaceTheme.rgba("signal", 38))
    dxDrawRectangle(x, y, keyW, 2, MtaRaceTheme.rgba("signal", 220))
    dxDrawText(keyStr, x, y, x + keyW, y + 20, MtaRaceTheme.rgba("ink", 255), 1.0, keyFont, "center", "center")
    dxDrawText(descStr, x + keyW + 6, y, x + keyW + 6 + descW, y + 20, MtaRaceTheme.rgba("inkDim", 235), 1.0, descFont, "left", "center")
    return keyW + descW + 22
end

local function renderBuilderHud(cps, isLoop, screenW, screenH)
    local headFont = MtaRaceFonts.get("displayMd")
    local keyFont = MtaRaceFonts.get("uiBold")
    local descFont = MtaRaceFonts.get("uiReg")

    local barW = math.min(790, screenW - 32)
    local barH = 74
    local barX = math.floor((screenW - barW) / 2)
    local barY = screenH - barH - 26

    dxDrawRectangle(barX, barY, barW, barH, MtaRaceTheme.rgba("bg1", 235))
    dxDrawRectangle(barX, barY, barW, 3, MtaRaceTheme.rgba("signal", 255))
    dxDrawRectangle(barX, barY + barH - 1, barW, 1, MtaRaceTheme.rgba("line", 255))

    local distKm = MtaRaceUtils.calculatePathDistanceKm(cps, isLoop)
    local header = string.format(
        "TRACK STUDIO 3D   •   MODO: %s   •   CPs: %02d   •   GRID: %02d   •   TRAÇADO: %.2f KM",
        string.upper(draft.mode), #cps, #draft.startGrid, distKm
    )
    dxDrawText(header, barX + 16, barY + 8, barX + barW - 16, barY + 34, MtaRaceTheme.rgba("ink", 255), 1.0, headFont, "center", "center")

    local k = Config.Keys
    local items = {
        { string.upper(k.builderAddCp), "+CP" },
        { string.upper(k.builderAddGrid), "+GRID" },
        { string.upper(k.builderUndo), "DESFAZER" },
        { string.upper(k.builderToggleMode), "MODO" },
        { string.upper(k.builderFinish), "CONCLUIR" },
        { string.upper(k.builderCancel), "CANCELAR" },
    }
    local totalW = 0
    for _, item in ipairs(items) do
        totalW = totalW + math.max(24, dxGetTextWidth(item[1], 1.0, keyFont) + 12) + dxGetTextWidth(item[2], 1.0, descFont) + 22
    end
    local cursorX = barX + math.floor((barW - (totalW - 16)) / 2)
    for _, item in ipairs(items) do
        cursorX = cursorX + drawKeycapItem(cursorX, barY + 42, item[1], item[2], keyFont, descFont)
    end
end

local function onBuilderRender()
    if not active or not draft then
        return
    end

    local bCfg = Config.Builder
    local lineSprint = tocolor(bCfg.lineColorSprint[1], bCfg.lineColorSprint[2], bCfg.lineColorSprint[3], bCfg.lineColorSprint[4])
    local lineLoop = tocolor(bCfg.lineColorLoop[1], bCfg.lineColorLoop[2], bCfg.lineColorLoop[3], bCfg.lineColorLoop[4])
    local lineW = bCfg.lineWidth or 4
    local nowMs = getTickCount()
    local cx, cy, cz = getCameraMatrix()

    local cps = draft.checkpoints
    local isLoop = draft.mode == "circuit"

    for i = 1, #cps - 1 do
        dxDrawLine3D(cps[i].x, cps[i].y, cps[i].z + 0.45, cps[i + 1].x, cps[i + 1].y, cps[i + 1].z + 0.45, lineSprint, lineW)
    end
    if isLoop and #cps >= 2 then
        dxDrawLine3D(cps[#cps].x, cps[#cps].y, cps[#cps].z + 0.45, cps[1].x, cps[1].y, cps[1].z + 0.45, lineLoop, lineW)
    end

    for idx, cp in ipairs(cps) do
        local nextCp = cps[idx + 1] or (isLoop and #cps >= 2 and cps[1] or nil)
        local prevCp = cps[idx - 1] or (isLoop and #cps >= 2 and cps[#cps] or nil)
        local d = getDistanceBetweenPoints3D(cx, cy, cz, cp.x, cp.y, cp.z)
        MtaRaceMarkers.drawBuilderCheckpoint(cp, nextCp, prevCp, idx, idx == #cps, isLoop, d, nowMs)
    end

    for idx, slot in ipairs(draft.startGrid) do
        local d = getDistanceBetweenPoints3D(cx, cy, cz, slot.x, slot.y, slot.z)
        MtaRaceMarkers.drawGridBox(slot, idx, d, true)
    end

    local screenW, screenH = guiGetScreenSize()
    renderBuilderHud(cps, isLoop, screenW, screenH)
end

local function handleAddCheckpoint()
    local pose = getCurrentPose()
    table.insert(draft.checkpoints, {
        x = pose.x,
        y = pose.y,
        z = pose.z,
        radius = Config.Race.checkpointRadius,
    })
    playSoundFrontEnd(Config.Builder.addCpSound or 43)
    rebuildPreviewElements()
end

local function handleAddGrid()
    local pose = getCurrentPose()
    table.insert(draft.startGrid, pose)
    playSoundFrontEnd(Config.Builder.addGridSound or 42)
    rebuildPreviewElements()
end

local function handleUndo()
    if #draft.checkpoints > 0 then
        table.remove(draft.checkpoints)
    elseif #draft.startGrid > 0 then
        table.remove(draft.startGrid)
    end
    playSoundFrontEnd(Config.Builder.undoSound or 41)
    rebuildPreviewElements()
end

local function handleToggleMode()
    draft.mode = draft.mode == "circuit" and "sprint" or "circuit"
    playSoundFrontEnd(Config.Builder.addGridSound or 42)
end

local function unbindBuilderKeys()
    local k = Config.Keys
    unbindKey(k.builderAddCp, "down", handleAddCheckpoint)
    unbindKey(k.builderAddGrid, "down", handleAddGrid)
    unbindKey(k.builderUndo, "down", handleUndo)
    unbindKey(k.builderToggleMode, "down", handleToggleMode)
    unbindKey(k.builderFinish, "down", MtaRaceBuilder.finish)
    unbindKey(k.builderCancel, "down", MtaRaceBuilder.cancel)
end

local function bindBuilderKeys()
    local k = Config.Keys
    bindKey(k.builderAddCp, "down", handleAddCheckpoint)
    bindKey(k.builderAddGrid, "down", handleAddGrid)
    bindKey(k.builderUndo, "down", handleUndo)
    bindKey(k.builderToggleMode, "down", handleToggleMode)
    bindKey(k.builderFinish, "down", MtaRaceBuilder.finish)
    bindKey(k.builderCancel, "down", MtaRaceBuilder.cancel)
end

function MtaRaceBuilder.isActive()
    return active
end

function MtaRaceBuilder.start(initialDraft)
    if active then
        return
    end
    local raceCfg = Config.Race
    local curCfg = Config.Currency
    draft = {
        name = initialDraft and initialDraft.name or "",
        description = initialDraft and initialDraft.description or "",
        mode = (initialDraft and initialDraft.mode == "circuit") and "circuit" or "sprint",
        laps = initialDraft and tonumber(initialDraft.laps) or raceCfg.defaultLaps,
        timeLimitSec = initialDraft and tonumber(initialDraft.timeLimitSec) or raceCfg.defaultTimeLimitSec,
        minPlayers = initialDraft and tonumber(initialDraft.minPlayers) or raceCfg.defaultMinPlayers,
        maxPlayers = initialDraft and tonumber(initialDraft.maxPlayers) or raceCfg.defaultMaxPlayers,
        entryFee = initialDraft and tonumber(initialDraft.entryFee) or curCfg.defaultEntryFee,
        entryCurrency = (initialDraft and initialDraft.entryCurrency == "dirty") and "dirty" or curCfg.defaultEntryCurrency,
        payoutCurrency = (initialDraft and initialDraft.payoutCurrency == "clean") and "clean" or curCfg.defaultPayoutCurrency,
        checkpoints = initialDraft and initialDraft.checkpoints or {},
        startGrid = initialDraft and initialDraft.startGrid or {},
    }

    active = true
    rebuildPreviewElements()
    bindBuilderKeys()
    addEventHandler("onClientRender", root, onBuilderRender)
end

function MtaRaceBuilder.finish()
    if not active then
        return
    end
    local finalized = draft
    active = false
    draft = nil
    unbindBuilderKeys()
    clearPreviewElements()
    removeEventHandler("onClientRender", root, onBuilderRender)
    if MtaRaceUI then
        MtaRaceUI.pushBuilderDraft(finalized)
    end
end

function MtaRaceBuilder.cancel()
    if not active then
        return
    end
    active = false
    draft = nil
    unbindBuilderKeys()
    clearPreviewElements()
    removeEventHandler("onClientRender", root, onBuilderRender)
end

addEvent("mta_racing:startBuilderMode", true)
addEventHandler("mta_racing:startBuilderMode", root, function()
    if MtaRaceUI then
        MtaRaceUI.close()
    end
    MtaRaceBuilder.start({})
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    MtaRaceBuilder.cancel()
end)
