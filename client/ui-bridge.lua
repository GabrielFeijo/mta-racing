MtaRaceUI = {}

local browser = nil
local isOpen = false
local isReady = false
local canBuildCircuits = false
local pendingMessages = {}
local pendingInitialDraft = nil
local lastToggleTick = 0
local mouseDownInside = false
local lastScreenW = 0
local lastScreenH = 0
local panelRect = { x = 0, y = 0, w = 0, h = 0 }

local function computePanelRect(screenW, screenH)
    local uiCfg = Config.UI
    local w = math.min(uiCfg.maxPanelWidth, math.floor(screenW * uiCfg.widthRatio))
    local h = math.min(uiCfg.maxPanelHeight, math.floor(screenH * uiCfg.heightRatio))
    local x = math.floor((screenW - w) / 2)
    local y = math.floor((screenH - h) / 2)
    return { x = x, y = y, w = w, h = h }
end

local function pushToJS(msgType, payload)
    local serialized = toJSON({ type = msgType, data = payload }, true)
    if type(serialized) ~= "string" then
        return
    end

    if serialized:sub(1, 1) == "[" and serialized:sub(-1) == "]" then
        serialized = serialized:sub(2, -2)
    end

    if not browser or not isReady then
        table.insert(pendingMessages, serialized)
        return
    end

    executeBrowserJavascript(browser, "window.mtaReceiveData && window.mtaReceiveData(" .. serialized .. ");")
end

local function flushPendingMessages()
    if not browser or not isReady then
        return
    end
    for _, serialized in ipairs(pendingMessages) do
        executeBrowserJavascript(browser, "window.mtaReceiveData && window.mtaReceiveData(" .. serialized .. ");")
    end
    pendingMessages = {}
end

local function isPointInsidePanel(absX, absY)
    return absX >= panelRect.x
        and absX <= (panelRect.x + panelRect.w)
        and absY >= panelRect.y
        and absY <= (panelRect.y + panelRect.h)
end

local function onRenderPanel()
    if isOpen and isElement(browser) then
        local screenW, screenH = guiGetScreenSize()
        if screenW ~= lastScreenW or screenH ~= lastScreenH then
            lastScreenW = screenW
            lastScreenH = screenH
            panelRect = computePanelRect(screenW, screenH)
            if type(resizeBrowser) == "function" then
                resizeBrowser(browser, panelRect.w, panelRect.h)
            end
        end
        dxDrawImage(panelRect.x, panelRect.y, panelRect.w, panelRect.h, browser, 0, 0, 0, tocolor(255, 255, 255, 255), true)
    end
end

local function onClickPanel(button, state, absX, absY)
    if not isOpen or not isElement(browser) then
        return
    end
    if button ~= "left" and button ~= "right" then
        return
    end

    local inside = isPointInsidePanel(absX, absY)
    if state == "down" then
        if not inside then
            return
        end
        mouseDownInside = true
        injectBrowserMouseDown(browser, button)
        focusBrowser(browser)
        cancelEvent()
    else
        if inside or mouseDownInside then
            mouseDownInside = false
            injectBrowserMouseUp(browser, button)
            if inside then
                cancelEvent()
            end
        end
    end
end

local function onCursorMovePanel(_, _, absX, absY)
    if not isOpen or not isElement(browser) then
        return
    end
    if isPointInsidePanel(absX, absY) then
        injectBrowserMouseMove(browser, absX - panelRect.x, absY - panelRect.y)
    end
end

local function onKeyPanel(key, pressed)
    if not isOpen or not isElement(browser) then
        return
    end

    if key == "mouse_wheel_down" and pressed then
        injectBrowserMouseWheel(browser, -45, 0)
        cancelEvent()
        return
    end
    if key == "mouse_wheel_up" and pressed then
        injectBrowserMouseWheel(browser, 45, 0)
        cancelEvent()
        return
    end
    if key == "escape" and pressed then
        if isReady then
            pushToJS("escapePressed", {})
        else
            MtaRaceUI.close()
        end
        cancelEvent()
        return
    end
    if string.lower(key) == string.lower(Config.Keys.panel) and pressed then
        MtaRaceUI.close()
        cancelEvent()
    end
end

function MtaRaceUI.close()
    if not isOpen then
        return
    end

    lastToggleTick = getTickCount()
    isOpen = false
    isReady = false
    pendingMessages = {}
    pendingInitialDraft = nil
    mouseDownInside = false

    removeEventHandler("onClientRender", root, onRenderPanel)
    removeEventHandler("onClientClick", root, onClickPanel)
    removeEventHandler("onClientCursorMove", root, onCursorMovePanel)
    removeEventHandler("onClientKey", root, onKeyPanel)

    if isElement(browser) then
        destroyElement(browser)
    end
    browser = nil

    showCursor(false)
    guiSetInputMode("allow_binds")
    triggerServerEvent("mta_racing:panelClosed", localPlayer)
end

function MtaRaceUI.open(initialDraft)
    if isOpen then
        MtaRaceUI.close()
        return
    end
    if MtaRaceBuilder and MtaRaceBuilder.isActive() then
        return
    end

    local screenW, screenH = guiGetScreenSize()
    lastScreenW = screenW
    lastScreenH = screenH
    panelRect = computePanelRect(screenW, screenH)
    browser = createBrowser(panelRect.w, panelRect.h, true, true)
    if not browser then
        outputChatBox(Config.General.chatTag .. "Erro ao inicializar interface do painel.", 255, 80, 80, true)
        return
    end

    lastToggleTick = getTickCount()
    isOpen = true
    isReady = false
    mouseDownInside = false
    pendingInitialDraft = initialDraft
    showCursor(true)
    guiSetInputMode("no_binds")

    addEventHandler("onClientRender", root, onRenderPanel)
    addEventHandler("onClientClick", root, onClickPanel)
    addEventHandler("onClientCursorMove", root, onCursorMovePanel)
    addEventHandler("onClientKey", root, onKeyPanel)

    addEventHandler("onClientBrowserCreated", browser, function()
        loadBrowserURL(source, Config.UI.panelUrl)
        focusBrowser(source)
    end)

    addEventHandler("onClientBrowserDocumentReady", browser, function()
        focusBrowser(source)
    end)
end

function MtaRaceUI.pushBuilderDraft(draft)
    if not isOpen then
        MtaRaceUI.open(draft)
        return
    end
    if not isReady then
        pendingInitialDraft = draft
        return
    end
    pushToJS("builderDraft", draft)
end

local actionHandlers = {
    uiReady = function()
        isReady = true
        if isElement(browser) then
            focusBrowser(browser)
        end
        flushPendingMessages()
        if pendingInitialDraft then
            local draftToSend = pendingInitialDraft
            pendingInitialDraft = nil
            pushToJS("builderDraft", draftToSend)
        end
        triggerServerEvent("mta_racing:requestSnapshot", localPlayer)
    end,
    closePanel = function()
        MtaRaceUI.close()
    end,
    refresh = function()
        triggerServerEvent("mta_racing:requestSnapshot", localPlayer)
    end,
    createRun = function(data)
        triggerServerEvent("mta_racing:createRun", localPlayer, tonumber(data.circuitId))
    end,
    joinRun = function(data)
        triggerServerEvent("mta_racing:joinRun", localPlayer, tonumber(data.runId))
    end,
    leaveRun = function()
        triggerServerEvent("mta_racing:leaveRun", localPlayer)
    end,
    startRun = function(data)
        triggerServerEvent("mta_racing:startRun", localPlayer, tonumber(data.runId))
    end,
    placeBet = function(data)
        triggerServerEvent("mta_racing:placeBet", localPlayer, tonumber(data.runId), tonumber(data.targetCharId), tonumber(data.amount))
    end,
    requestRunDetails = function(data)
        triggerServerEvent("mta_racing:requestRunDetails", localPlayer, tonumber(data.runId))
    end,
    saveCircuit = function(data)
        triggerServerEvent("mta_racing:saveCircuit", localPlayer, data.circuit)
    end,
    toggleCircuit = function(data)
        triggerServerEvent("mta_racing:toggleCircuit", localPlayer, tonumber(data.circuitId), data.isActive)
    end,
    startTrackBuilder = function(data)
        if not canBuildCircuits then
            return
        end
        MtaRaceUI.close()
        if MtaRaceBuilder then
            MtaRaceBuilder.start(data.draft)
        end
    end,
}

local function handleRawBridgeJson(jsonText)
    if type(jsonText) ~= "string" or jsonText == "" then
        return
    end
    local parsed = fromJSON(jsonText)
    if type(parsed) ~= "table" or not parsed.action then
        return
    end
    local handler = actionHandlers[parsed.action]
    if handler then
        handler(parsed)
    end
end

addEvent("mta_racing:cefAction", true)
addEventHandler("mta_racing:cefAction", root, handleRawBridgeJson)

addEvent("mta_racing:togglePanel", true)
addEventHandler("mta_racing:togglePanel", root, function()
    local now = getTickCount()
    if (now - lastToggleTick) < 250 then
        return
    end
    lastToggleTick = now

    if isOpen then
        MtaRaceUI.close()
    else
        MtaRaceUI.open()
    end
end)

addEvent("mta_racing:closePanel", true)
addEventHandler("mta_racing:closePanel", root, MtaRaceUI.close)

addEvent("mta_racing:receiveSnapshot", true)
addEventHandler("mta_racing:receiveSnapshot", root, function(snapshot)
    if type(snapshot) == "table" and type(snapshot.profile) == "table" then
        canBuildCircuits = snapshot.profile.canBuildCircuits == true
    end
    pushToJS("snapshot", snapshot)
end)

addEvent("mta_racing:receiveLiveState", true)
addEventHandler("mta_racing:receiveLiveState", root, function(state)
    if type(state) == "table" and type(state.profile) == "table" then
        canBuildCircuits = state.profile.canBuildCircuits == true
    end
    pushToJS("liveState", state)
end)

addEvent("mta_racing:receiveRunDetails", true)
addEventHandler("mta_racing:receiveRunDetails", root, function(details)
    pushToJS("runDetails", details)
end)

addEvent("mta_racing:actionFeedback", true)
addEventHandler("mta_racing:actionFeedback", root, function(feedback)
    pushToJS("feedback", feedback)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    MtaRaceUI.close()
end)
