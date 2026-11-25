MtaRaceUi = {}

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function hudCfg()
    return (MtaRaceTheme and MtaRaceTheme.hud) or { baselineHeight = 1080, scaleMin = 0.8, scaleMax = 1.3, fadeMs = 160 }
end

function MtaRaceUi.scale(screenH)
    local h = screenH or select(2, guiGetScreenSize())
    local cfg = hudCfg()
    return clamp(h / (cfg.baselineHeight or 1080), cfg.scaleMin or 0.8, cfg.scaleMax or 1.3)
end

function MtaRaceUi.px(n, scale)
    return math.floor((tonumber(n) or 0) * (scale or MtaRaceUi.scale()) + 0.5)
end

function MtaRaceUi.easeOutCubic(t)
    t = clamp(tonumber(t) or 0, 0, 1)
    local inv = 1 - t
    return 1 - inv * inv * inv
end

function MtaRaceUi.fadeAlpha(startTick, now, ms)
    ms = ms or hudCfg().fadeMs or 160
    if not startTick or ms <= 0 then
        return 1
    end
    return MtaRaceUi.easeOutCubic(((now or getTickCount()) - startTick) / ms)
end

function MtaRaceUi.color(name, alpha, mult)
    return MtaRaceTheme.rgba(name, math.floor(clamp((alpha or 255) * (mult or 1), 0, 255)))
end

function MtaRaceUi.panel(x, y, w, h, bgName, bgAlpha, lineName, mult, lineAlpha)
    if bgName then
        dxDrawRectangle(x, y, w, h, MtaRaceUi.color(bgName, bgAlpha or 180, mult))
    end
    if lineName then
        local c = MtaRaceUi.color(lineName, lineAlpha or 255, mult)
        dxDrawRectangle(x, y, w, 1, c)
        dxDrawRectangle(x, y + h - 1, w, 1, c)
        dxDrawRectangle(x, y, 1, h, c)
        dxDrawRectangle(x + w - 1, y, 1, h, c)
    end
end

function MtaRaceUi.label(text, x, y, w, h, colorName, alpha, font, alignX, alignY, scale, withShadow)
    local a = clamp(alpha or 255, 0, 255)
    local sc = scale or 1.0
    local ft = font or "default"
    local ax = alignX or "left"
    local ay = alignY or "center"
    if withShadow then
        dxDrawText(text, x + 1, y + 1, x + w + 1, y + h + 1, MtaRaceTheme.rgba("bg0", math.floor(a * 0.8)), sc, ft, ax, ay, false, false, false, false, true)
    end
    dxDrawText(text, x, y, x + w, y + h, MtaRaceTheme.rgba(colorName or "ink", a), sc, ft, ax, ay, false, false, false, false, true)
end

function MtaRaceUi.meter(x, y, w, ratio, fillName, mult, thickness)
    thickness = thickness or 2
    ratio = clamp(tonumber(ratio) or 0, 0, 1)
    dxDrawRectangle(x, y, w, thickness, MtaRaceUi.color("line", 255, mult))
    local fw = math.floor(w * ratio)
    if fw > 0 then
        dxDrawRectangle(x, y, fw, thickness, MtaRaceUi.color(fillName or "ink", 255, mult))
    end
end
