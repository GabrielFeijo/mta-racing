MtaRaceFonts = {}

local cache = {}
local cachedScreenH = 0
local cachedScale = 1.0

local function computeScale(screenH)
    if MtaRaceUi and MtaRaceUi.scale then
        return MtaRaceUi.scale(screenH)
    end
    return MtaRaceUtils.clamp(screenH / 1080, 0.8, 1.3)
end

local function pxSize(baseSize, minSize, scale)
    return math.max(minSize or 1, math.floor(baseSize * scale + 0.5))
end

local FONT_SPECS = {
    displayHuge = {
        baseSize = 64,
        minSize = 24,
        bold = false,
        fallback = "default-bold",
        paths = { "frontend/dist/fonts/display.ttf", "assets/fonts/display.ttf", ":velocimetro/font/Prototype.ttf", ":velocimetro/font/aero.ttf" },
    },
    displayLg = {
        baseSize = 34,
        minSize = 14,
        bold = false,
        fallback = "default-bold",
        paths = { "frontend/dist/fonts/display.ttf", "assets/fonts/display.ttf", ":velocimetro/font/Prototype.ttf", ":spc_core/fonts/RobotoB.ttf" },
    },
    displayMd = {
        baseSize = 20,
        minSize = 10,
        bold = false,
        fallback = "default-bold",
        paths = { "frontend/dist/fonts/display-medium.ttf", "frontend/dist/fonts/display.ttf", "assets/fonts/display-medium.ttf", "assets/fonts/display.ttf", ":velocimetro/font/Prototype.ttf", ":spc_core/fonts/RobotoB.ttf" },
    },
    uiBold = {
        baseSize = 11,
        minSize = 9,
        bold = true,
        fallback = "default-bold",
        paths = { "frontend/dist/fonts/ui.ttf", "assets/fonts/ui.ttf", ":spc_core/fonts/RobotoB.ttf", ":velocimetro/font/opensans.ttf" },
    },
    uiReg = {
        baseSize = 10,
        minSize = 9,
        bold = false,
        fallback = "default",
        paths = { "frontend/dist/fonts/ui.ttf", "assets/fonts/ui.ttf", ":spc_core/fonts/Roboto.ttf", ":velocimetro/font/opensans.ttf" },
    },
    uiSm = {
        baseSize = 9,
        minSize = 8,
        bold = false,
        fallback = "default",
        paths = { "frontend/dist/fonts/ui.ttf", "assets/fonts/ui.ttf", ":spc_core/fonts/Roboto.ttf", ":velocimetro/font/opensans.ttf" },
    },
    monoMd = {
        baseSize = 16,
        minSize = 10,
        bold = false,
        fallback = "default-bold",
        paths = { "frontend/dist/fonts/mono.ttf", "assets/fonts/mono.ttf", ":spc_core/fonts/Roboto.ttf" },
    },
    monoSm = {
        baseSize = 10,
        minSize = 8,
        bold = false,
        fallback = "default",
        paths = { "frontend/dist/fonts/mono.ttf", "assets/fonts/mono.ttf", ":spc_core/fonts/Roboto.ttf" },
    },
}

local function createFromCandidatePaths(spec, size)
    for _, path in ipairs(spec.paths) do
        if fileExists(path) then
            local handle = dxCreateFont(path, size, spec.bold, "antialiased")
            if isElement(handle) then
                return handle
            end
        end
    end
    return spec.fallback
end

local function ensureCurrentResolution()
    local _, screenH = guiGetScreenSize()
    if cachedScreenH ~= screenH then
        MtaRaceFonts.destroyAll()
        cachedScreenH = screenH
        cachedScale = computeScale(screenH)
    end
end

function MtaRaceFonts.get(key)
    ensureCurrentResolution()

    local cached = cache[key]
    if cached ~= nil and (type(cached) == "string" or isElement(cached)) then
        return cached
    end

    local spec = FONT_SPECS[key]
    if not spec then
        return "default-bold"
    end

    local size = pxSize(spec.baseSize, spec.minSize, cachedScale)
    local resolved = createFromCandidatePaths(spec, size)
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
