MtaRaceFonts = {}

local uiScale = (MtaRaceUi and MtaRaceUi.scale and MtaRaceUi.scale())
    or MtaRaceUtils.clamp(select(2, guiGetScreenSize()) / 1080, 0.82, 1.25)
local cache = {}

local function px(n, minV)
    return math.max(minV or 1, math.floor(n * uiScale + 0.5))
end

local FONT_SPECS = {
    displayHuge = {
        size = px(64, 24),
        bold = false,
        fallback = "default-bold",
        paths = { "assets/fonts/display.ttf", ":velocimetro/font/Prototype.ttf", ":velocimetro/font/aero.ttf" },
    },
    displayLg = {
        size = px(34, 14),
        bold = false,
        fallback = "default-bold",
        paths = { "assets/fonts/display.ttf", ":velocimetro/font/Prototype.ttf", ":spc_core/fonts/RobotoB.ttf" },
    },
    displayMd = {
        size = px(20, 10),
        bold = false,
        fallback = "default-bold",
        paths = { "assets/fonts/display-medium.ttf", "assets/fonts/display.ttf", ":velocimetro/font/Prototype.ttf", ":spc_core/fonts/RobotoB.ttf" },
    },
    uiBold = {
        size = px(11, 9),
        bold = true,
        fallback = "default-bold",
        paths = { "assets/fonts/ui.ttf", ":spc_core/fonts/RobotoB.ttf", ":velocimetro/font/opensans.ttf" },
    },
    uiReg = {
        size = px(10, 9),
        bold = false,
        fallback = "default",
        paths = { "assets/fonts/ui.ttf", ":spc_core/fonts/Roboto.ttf", ":velocimetro/font/opensans.ttf" },
    },
    uiSm = {
        size = px(9, 8),
        bold = false,
        fallback = "default",
        paths = { "assets/fonts/ui.ttf", ":spc_core/fonts/Roboto.ttf", ":velocimetro/font/opensans.ttf" },
    },
    monoMd = {
        size = px(16, 10),
        bold = false,
        fallback = "default-bold",
        paths = { "assets/fonts/mono.ttf", ":spc_core/fonts/Roboto.ttf" },
    },
    monoSm = {
        size = px(10, 8),
        bold = false,
        fallback = "default",
        paths = { "assets/fonts/mono.ttf", ":spc_core/fonts/Roboto.ttf" },
    },
}

local function createFromCandidatePaths(spec)
    for _, path in ipairs(spec.paths) do
        if fileExists(path) then
            local handle = dxCreateFont(path, spec.size, spec.bold, "antialiased")
            if isElement(handle) then
                return handle
            end
        end
    end
    return spec.fallback
end

function MtaRaceFonts.get(key)
    local cached = cache[key]
    if cached ~= nil and (type(cached) == "string" or isElement(cached)) then
        return cached
    end

    local spec = FONT_SPECS[key]
    if not spec then
        return "default-bold"
    end

    local resolved = createFromCandidatePaths(spec)
    cache[key] = resolved
    return resolved
end

function MtaRaceFonts.preloadAll()
    for key in pairs(FONT_SPECS) do
        MtaRaceFonts.get(key)
    end
end

function MtaRaceFonts.destroyAll()
    for key, fontHandle in pairs(cache) do
        if isElement(fontHandle) then
            destroyElement(fontHandle)
        end
        cache[key] = nil
    end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
    MtaRaceFonts.preloadAll()
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    MtaRaceFonts.destroyAll()
end)
