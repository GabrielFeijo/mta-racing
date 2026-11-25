MtaRaceBuilder = {}

local active = false
local draft = nil
local previewBlips = {}
local undoStack = {}
local cachedDistKm = 0
local cachedItems = nil
local cachedItemsScreenH = 0

local function isInputBlocked()
    return isChatBoxInputActive() or isConsoleActive() or isCursorShowing()
end

local function refreshBuilderMetrics()
    if not draft then
        cachedDistKm = 0
        return
    end
    cachedDistKm = MtaRaceUtils.calculatePathDistanceKm(draft.checkpoints, draft.mode == "circuit")
end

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
        if isElement(b) then
            setElementData(b, "blipName", "CP #" .. idx, false)
            table.insert(previewBlips, b)
        end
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

local function getKeycapItems(scale, keyFont, descFont, screenH)
    if cachedItems and cachedItemsScreenH == screenH then
        return cachedItems.list, cachedItems.totalW
    end

    local k = Config.Keys
    local specs = {
        { string.upper(k.builderAddCp), "+CP" },
        { string.upper(k.builderAddGrid), "+Grid" },
        { string.upper(k.builderUndo), "Desfazer" },
        { string.upper(k.builderToggleMode), "Modo" },
        { string.upper(k.builderFinish), "Concluir" },
        { string.upper(k.builderCancel == "backspace" and "Back" or k.builderCancel), "Cancelar" },
    }

    local list = {}
    local totalW = 0
    local gapItem = MtaRaceUi.px(18, scale)
    local padKey = MtaRaceUi.px(12, scale)
    local minKeyW = MtaRaceUi.px(24, scale)
    local keyDescGap = MtaRaceUi.px(6, scale)

    for idx, spec in ipairs(specs) do
        local keyW = math.max(minKeyW, math.ceil(dxGetTextWidth(spec[1], 1.0, keyFont)) + padKey)
        local descW = math.ceil(dxGetTextWidth(spec[2], 1.0, descFont))
        local itemW = keyW + keyDescGap + descW
        list[idx] = { key = spec[1], desc = spec[2], keyW = keyW, descW = descW, itemW = itemW }
        totalW = totalW + itemW + (idx < #specs and gapItem or 0)
    end

    cachedItems = { list = list, totalW = totalW, gapItem = gapItem, keyDescGap = keyDescGap }
    cachedItemsScreenH = screenH
    return list, totalW
end

local function renderBuilderHud(cps, screenW, screenH)
    local scale = MtaRaceUi.scale(screenH)
    local P = function(n) return MtaRaceUi.px(n, scale) end
    local headFont = MtaRaceFonts.get("displayMd")
    local keyFont = MtaRaceFonts.get("uiBold")
    local descFont = MtaRaceFonts.get("uiReg")

    local barW = math.min(P(780), screenW - P(32))
    local barH = P(74)
    local barX = math.floor((screenW - barW) / 2)
    local barY = screenH - barH - P(26)

    MtaRaceUi.panel(barX, barY, barW, barH, "bg1", 235, "line", 1.0, 255)
    dxDrawRectangle(barX, barY, barW, 2, MtaRaceTheme.rgba("signal", 255))

    local modeLabel = draft.mode == "circuit" and "Circuito" or "Arrancada"
    local header = string.format(
        "Track Studio · %s · CPs %02d · Grid %02d · %.2f km",
        modeLabel, #cps, #draft.startGrid, cachedDistKm
    )
    MtaRaceUi.label(header, barX + P(16), barY + P(8), barW - P(32), P(26), "ink", 255, headFont, "center", "center")

    local items, totalW = getKeycapItems(scale, keyFont, descFont, screenH)
    local cursorX = barX + math.floor((barW - totalW) / 2)
    local keyY = barY + P(42)
    local keyH = P(20)

    for _, item in ipairs(items) do
        MtaRaceUi.panel(cursorX, keyY, item.keyW, keyH, "bg2", 240, "lineStrong", 1.0, 255)
        dxDrawRectangle(cursorX, keyY, item.keyW, 2, MtaRaceTheme.rgba("signal", 220))
        MtaRaceUi.label(item.key, cursorX, keyY, item.keyW, keyH, "ink", 255, keyFont, "center", "center")
        MtaRaceUi.label(item.desc, cursorX + item.keyW + cachedItems.keyDescGap, keyY, item.descW, keyH, "inkDim", 235, descFont, "left", "center")
        cursorX = cursorX + item.itemW + cachedItems.gapItem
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
        MtaRaceMarkers.drawGridBox(slot, idx, d, true, nowMs)
    end

    local screenW, screenH = guiGetScreenSize()
    renderBuilderHud(cps, screenW, screenH)
end

local function handleAddCheckpoint()
    if not active or not draft or isInputBlocked() then
        return
    end
    local pose = getCurrentPose()
    table.insert(draft.checkpoints, {
        x = pose.x,
        y = pose.y,
        z = pose.z,
        radius = Config.Race.checkpointRadius,
    })
    table.insert(undoStack, "cp")
    refreshBuilderMetrics()
    playSoundFrontEnd(Config.Builder.addCpSound or 43)
    rebuildPreviewElements()
end

local function handleAddGrid()
    if not active or not draft or isInputBlocked() then
        return
    end
    local pose = getCurrentPose()
    table.insert(draft.startGrid, pose)
    table.insert(undoStack, "grid")
    playSoundFrontEnd(Config.Builder.addGridSound or 42)
    rebuildPreviewElements()
end

local function handleUndo()
    if not active or not draft or isInputBlocked() then
        return
    end
    local lastKind = table.remove(undoStack)
    if lastKind == "grid" and #draft.startGrid > 0 then
        table.remove(draft.startGrid)
    elseif lastKind == "cp" and #draft.checkpoints > 0 then
        table.remove(draft.checkpoints)
    elseif #draft.checkpoints > 0 then
        table.remove(draft.checkpoints)
    elseif #draft.startGrid > 0 then
        table.remove(draft.startGrid)
    end
    refreshBuilderMetrics()
    playSoundFrontEnd(Config.Builder.undoSound or 41)
    rebuildPreviewElements()
end

local function handleToggleMode()
    if not active or not draft or isInputBlocked() then
        return
    end
    draft.mode = draft.mode == "circuit" and "sprint" or "circuit"
    refreshBuilderMetrics()
    playSoundFrontEnd(Config.Builder.addGridSound or 42)
end

local function handleFinishKey()
    if isInputBlocked() then
        return
    end
    MtaRaceBuilder.finish()
end

local function handleCancelKey()
    if isInputBlocked() then
        return
    end
    MtaRaceBuilder.cancel()
end

local function unbindBuilderKeys()
    local k = Config.Keys
    unbindKey(k.builderAddCp, "down", handleAddCheckpoint)
    unbindKey(k.builderAddGrid, "down", handleAddGrid)
    unbindKey(k.builderUndo, "down", handleUndo)
    unbindKey(k.builderToggleMode, "down", handleToggleMode)
    unbindKey(k.builderFinish, "down", handleFinishKey)
    unbindKey(k.builderCancel, "down", handleCancelKey)
end

local function bindBuilderKeys()
    local k = Config.Keys
    bindKey(k.builderAddCp, "down", handleAddCheckpoint)
    bindKey(k.builderAddGrid, "down", handleAddGrid)
    bindKey(k.builderUndo, "down", handleUndo)
    bindKey(k.builderToggleMode, "down", handleToggleMode)
    bindKey(k.builderFinish, "down", handleFinishKey)
    bindKey(k.builderCancel, "down", handleCancelKey)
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
    local rawEntry = initialDraft and initialDraft.entryCurrency
    local rawPayout = initialDraft and initialDraft.payoutCurrency

    draft = {
        name = initialDraft and initialDraft.name or "",
        description = initialDraft and initialDraft.description or "",
        mode = (initialDraft and initialDraft.mode == "circuit") and "circuit" or "sprint",
        laps = initialDraft and tonumber(initialDraft.laps) or raceCfg.defaultLaps,
        timeLimitSec = initialDraft and tonumber(initialDraft.timeLimitSec) or raceCfg.defaultTimeLimitSec,
        minPlayers = initialDraft and tonumber(initialDraft.minPlayers) or raceCfg.defaultMinPlayers,
        maxPlayers = initialDraft and tonumber(initialDraft.maxPlayers) or raceCfg.defaultMaxPlayers,
        entryFee = initialDraft and tonumber(initialDraft.entryFee) or curCfg.defaultEntryFee,
        entryCurrency = (rawEntry == "clean" or rawEntry == "dirty") and rawEntry or curCfg.defaultEntryCurrency,
        payoutCurrency = (rawPayout == "clean" or rawPayout == "dirty") and rawPayout or curCfg.defaultPayoutCurrency,
        checkpoints = initialDraft and initialDraft.checkpoints or {},
        startGrid = initialDraft and initialDraft.startGrid or {},
    }

    undoStack = {}
    cachedItems = nil
    refreshBuilderMetrics()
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
    undoStack = {}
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
    undoStack = {}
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
