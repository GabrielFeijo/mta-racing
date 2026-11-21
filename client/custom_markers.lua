MtaRaceMarkers = {}

local assetsLoaded = false
local textures = {}
local pylonShader = nil
local shaderFailed = false

local SVG_SOURCES = {
    apexPad     = { path = "assets/markers/apex_pad.svg",     w = 512,  h = 512 },
    gatePylon   = { path = "assets/markers/gate_pylon.svg",   w = 256,  h = 512 },
    finishStrip = { path = "assets/markers/finish_strip.svg", w = 512,  h = 256 },
    finishArch  = { path = "assets/markers/finish_arch.svg",  w = 1024, h = 256 },
    gridBox     = { path = "assets/markers/grid_box.svg",     w = 256,  h = 512 },
    vendorSeal  = { path = "assets/markers/vendor_seal.svg",  w = 512,  h = 512 },
}

local function loadSvgTexture(path, w, h)
    if not fileExists(path) or type(svgCreate) ~= "function" then
        return nil
    end
    local f = fileOpen(path, true)
    if not f then
        return nil
    end
    local size = fileGetSize(f)
    local xml = size > 0 and fileRead(f, size) or nil
    fileClose(f)
    if not xml or xml == "" then
        return nil
    end
    local tex = svgCreate(w, h, xml)
    return isElement(tex) and tex or nil
end

local function ensureAssets()
    if assetsLoaded then
        return true
    end
    assetsLoaded = true

    for key, spec in pairs(SVG_SOURCES) do
        textures[key] = loadSvgTexture(spec.path, spec.w, spec.h)
    end

    if (Config.WorldVisuals.useGateShader ~= false) and not shaderFailed and fileExists("assets/shaders/race_gate.fx") then
        local sh = dxCreateShader("assets/shaders/race_gate.fx")
        if isElement(sh) then
            pylonShader = sh
        else
            shaderFailed = true
        end
    end
    return true
end

local function destroyAssets()
    for key, tex in pairs(textures) do
        if isElement(tex) then
            destroyElement(tex)
        end
        textures[key] = nil
    end
    if isElement(pylonShader) then
        destroyElement(pylonShader)
    end
    pylonShader = nil
    assetsLoaded = false
end

local function resolveGroundZ(x, y, refZ)
    local gz = getGroundPosition(x, y, refZ + 1.4)
    if gz and math.abs(gz - refZ) <= 2.6 then
        return gz + 0.06
    end
    return refZ - 0.62
end

local function computeHeadingVector(ax, ay, bx, by)
    if bx and by then
        local dx = bx - ax
        local dy = by - ay
        local len = math.sqrt(dx * dx + dy * dy)
        if len > 0.05 then
            return dx / len, dy / len
        end
    end
    return 0, 1
end

local function computeTrackOrFallbackDir(cp, nextCp, prevCp)
    if nextCp then
        return computeHeadingVector(cp.x, cp.y, nextCp.x, nextCp.y)
    end
    if prevCp then
        return computeHeadingVector(prevCp.x, prevCp.y, cp.x, cp.y)
    end
    local px, py = getElementPosition(localPlayer)
    return computeHeadingVector(px, py, cp.x, cp.y)
end

local function drawFloatingTag(wx, wy, wz, text, subText, accentColor)

    local sx, sy = getScreenFromWorldPosition(wx, wy, wz, 0, false)
    if not sx or not sy then
        return
    end

    local mainFont = MtaRaceFonts.get("displayMd")
    local subFont = MtaRaceFonts.get("uiBold")
    local x0, x1 = math.floor(sx - 160), math.floor(sx + 160)
    local y0 = math.floor(sy - (subText and 18 or 10))
    local y1 = y0 + 20

    local ink = MtaRaceTheme.rgba("ink", 235)
    local shadow = tocolor(0, 0, 0, 190)
    dxDrawText(text, x0 + 1, y0 + 1, x1 + 1, y1 + 1, shadow, 1.0, mainFont, "center", "center")
    dxDrawText(text, x0, y0, x1, y1, ink, 1.0, mainFont, "center", "center")
    if subText then
        dxDrawText(subText, x0 + 1, y1 + 1, x1 + 1, y1 + 19, shadow, 1.0, subFont, "center", "center")
        dxDrawText(subText, x0, y1, x1, y1 + 18, MtaRaceTheme.rgba("inkDim", 235), 1.0, subFont, "center", "center")
    end
end

local function drawGatePylon(px, py, baseZ, height, width, color, nowSec)
    local tex = textures.gatePylon
    if not isElement(tex) then
        dxDrawLine3D(px, py, baseZ, px, py, baseZ + height, color, 4)
        return
    end

    local mat = tex
    if isElement(pylonShader) then
        dxSetShaderValue(pylonShader, "gTexture", tex)
        dxSetShaderValue(pylonShader, "gTime", nowSec)
        mat = pylonShader
    end

    dxDrawMaterialLine3D(px, py, baseZ + height, px, py, baseZ, mat, width, color)
end

function MtaRaceMarkers.drawRaceCheckpoint(cp, nextCp, prevCp, isFinal, radius, distFromCam, nowMs)
    if not cp then
        return
    end
    ensureAssets()

    local visCfg = Config.WorldVisuals
    local maxDist = visCfg.drawDistance or 420.0
    if distFromCam > maxDist then
        return
    end

    local nowSec = nowMs / 1000.0
    local dirX, dirY = computeTrackOrFallbackDir(cp, nextCp, prevCp)
    local rightX, rightY = dirY, -dirX

    local r, g, b = 255, 255, 255
    local alphaGround = 240
    local alphaPylon = 235

    local groundZ = resolveGroundZ(cp.x, cp.y, cp.z)
    local gateRadius = tonumber(radius) or Config.Race.checkpointRadius
    local spanHalf = gateRadius * 0.88

    if isFinal and isElement(textures.finishStrip) then
        local halfDepth = gateRadius * 0.42
        dxDrawMaterialLine3D(
            cp.x + dirX * halfDepth, cp.y + dirY * halfDepth, groundZ,
            cp.x - dirX * halfDepth, cp.y - dirY * halfDepth, groundZ,
            textures.finishStrip, gateRadius * 1.9, tocolor(r, g, b, alphaGround),
            cp.x, cp.y, groundZ + 10
        )
    elseif isElement(textures.apexPad) then
        local padHalf = gateRadius * 0.85
        dxDrawMaterialLine3D(
            cp.x + dirX * padHalf, cp.y + dirY * padHalf, groundZ,
            cp.x - dirX * padHalf, cp.y - dirY * padHalf, groundZ,
            textures.apexPad, gateRadius * 1.7, tocolor(r, g, b, alphaGround),
            cp.x, cp.y, groundZ + 10
        )
    end

    local lx = cp.x - rightX * spanHalf
    local ly = cp.y - rightY * spanHalf
    local rx = cp.x + rightX * spanHalf
    local ry = cp.y + rightY * spanHalf
    local lz = resolveGroundZ(lx, ly, cp.z)
    local rz = resolveGroundZ(rx, ry, cp.z)

    local pylonH = isFinal and (visCfg.finishPylonHeight or 1.65) or (visCfg.gatePylonHeight or 1.35)
    local pylonW = isFinal and 1.1 or 0.9
    local pylonCol = tocolor(r, g, b, alphaPylon)

    if pylonH > 0.05 then
        drawGatePylon(lx, ly, lz, pylonH, pylonW, pylonCol, nowSec)
        drawGatePylon(rx, ry, rz, pylonH, pylonW, pylonCol, nowSec)
    end

    if isFinal and visCfg.showFinishOverheadArch == true then
        local archMidZ = math.max(lz, rz) + math.max(pylonH, 3.6) - 0.6
        local archH = 1.8
        local bannerTex = textures.finishArch
        if isElement(bannerTex) then
            dxDrawMaterialLine3D(
                cp.x, cp.y, archMidZ + archH * 0.5,
                cp.x, cp.y, archMidZ - archH * 0.5,
                bannerTex, spanHalf * 2.05, tocolor(255, 255, 255, 235),
                cp.x - dirX * 15, cp.y - dirY * 15, archMidZ
            )
        else
            dxDrawLine3D(lx, ly, archMidZ, rx, ry, archMidZ, pylonCol, 6)
        end
    end

    if distFromCam >= 26 then
        local label = isFinal and "CHEGADA" or string.format("%dm", math.floor(distFromCam))
        local tagZ = math.max(lz, rz) + math.max(pylonH, 1.3) + (isFinal and 0.85 or 0.65)
        drawFloatingTag(cp.x, cp.y, tagZ, label, isFinal and "LINHA FINAL" or nil, tocolor(r, g, b, 245))
    end
end

function MtaRaceMarkers.drawNextPreview(nextCp, followingCp, cpRef, distFromCam, nowMs)
    if not nextCp or (Config.WorldVisuals.showNextPreview == false) then
        return
    end
    ensureAssets()

    local maxDist = Config.WorldVisuals.drawDistance or 420.0
    if distFromCam > maxDist or not isElement(textures.apexPad) then
        return
    end

    local dirX, dirY = computeTrackOrFallbackDir(nextCp, followingCp, cpRef)
    local rightX, rightY = dirY, -dirX
    local groundZ = resolveGroundZ(nextCp.x, nextCp.y, nextCp.z)
    local r = (tonumber(nextCp.radius) or Config.Race.checkpointRadius) * 0.72
    local alpha = Config.WorldVisuals.nextPreviewAlpha or 95
    local ghostCol = tocolor(255, 255, 255, alpha)

    dxDrawMaterialLine3D(
        nextCp.x + dirX * r, nextCp.y + dirY * r, groundZ,
        nextCp.x - dirX * r, nextCp.y - dirY * r, groundZ,
        textures.apexPad, r * 1.9, ghostCol,
        nextCp.x, nextCp.y, groundZ + 10
    )

    local span = r * 0.9
    local gx1, gy1 = nextCp.x - rightX * span, nextCp.y - rightY * span
    local gx2, gy2 = nextCp.x + rightX * span, nextCp.y + rightY * span
    drawGatePylon(gx1, gy1, groundZ, 1.05, 0.7, tocolor(255, 255, 255, math.floor(alpha * 0.9)), nowMs / 1000.0)
    drawGatePylon(gx2, gy2, groundZ, 1.05, 0.7, tocolor(255, 255, 255, math.floor(alpha * 0.9)), nowMs / 1000.0)
end

function MtaRaceMarkers.drawGridBox(slot, index, distFromCam, showLabel)
    if not slot or distFromCam > 220 then
        return
    end
    ensureAssets()

    local rad = math.rad(tonumber(slot.rot) or 0)
    local dirX, dirY = -math.sin(rad), math.cos(rad)
    local groundZ = resolveGroundZ(slot.x, slot.y, slot.z)
    local halfLen = 2.55
    local width = 2.55
    local col = tocolor(255, 255, 255, 235)

    if isElement(textures.gridBox) then
        dxDrawMaterialLine3D(
            slot.x + dirX * halfLen, slot.y + dirY * halfLen, groundZ,
            slot.x - dirX * halfLen, slot.y - dirY * halfLen, groundZ,
            textures.gridBox, width, col,
            slot.x, slot.y, groundZ + 10
        )
    else
        dxDrawLine3D(slot.x, slot.y, groundZ + 0.1, slot.x + dirX * 3.0, slot.y + dirY * 3.0, groundZ + 0.1, col, 3)
    end

    if showLabel and distFromCam < 90 then
        drawFloatingTag(slot.x, slot.y, groundZ + 1.15, string.format("P%d", index), nil, tocolor(255, 255, 255, 235))
    end
end

function MtaRaceMarkers.drawBuilderCheckpoint(cp, nextCp, prevCp, idx, isLast, isLoop, distFromCam, nowMs)
    if not cp or distFromCam > 340 then
        return
    end
    ensureAssets()

    local bCfg = Config.Builder
    local col = tocolor(255, 255, 255, 225)

    local dirX, dirY = computeTrackOrFallbackDir(cp, nextCp, prevCp)
    local groundZ = resolveGroundZ(cp.x, cp.y, cp.z)
    local r = (tonumber(cp.radius) or Config.Race.checkpointRadius) * 0.8

    if isElement(textures.apexPad) then
        dxDrawMaterialLine3D(
            cp.x + dirX * r, cp.y + dirY * r, groundZ,
            cp.x - dirX * r, cp.y - dirY * r, groundZ,
            textures.apexPad, r * 1.9, col,
            cp.x, cp.y, groundZ + 10
        )
    end

    local rightX, rightY = dirY, -dirX
    local span = r * 0.85
    drawGatePylon(cp.x - rightX * span, cp.y - rightY * span, groundZ, 1.35, 0.9, col, nowMs / 1000.0)
    drawGatePylon(cp.x + rightX * span, cp.y + rightY * span, groundZ, 1.35, 0.9, col, nowMs / 1000.0)

    if distFromCam < 160 then
        local title = (isLast and not isLoop) and string.format("CP %02d (FIM)", idx) or string.format("CP %02d", idx)
        drawFloatingTag(cp.x, cp.y, groundZ + 2.0, title, nil, col)
    end
end

function MtaRaceMarkers.drawVendorBeacon(cfg, nowMs, isNear)
    if not cfg then
        return
    end
    ensureAssets()

    local tex = textures.vendorSeal
    local groundZ = resolveGroundZ(cfg.x, cfg.y, cfg.z)
    local nowSec = nowMs / 1000.0
    local angle = 0
    local radius = Config.WorldVisuals.vendorSealRadius or (cfg.markerSize or 1.45)
    local dx = math.cos(angle) * radius
    local dy = math.sin(angle) * radius

    local r, g, b = 255, 255, 255
    local alpha = isNear and 250 or 225

    if isElement(tex) then
        dxDrawMaterialLine3D(
            cfg.x + dx, cfg.y + dy, groundZ,
            cfg.x - dx, cfg.y - dy, groundZ,
            tex, radius * 2.0, tocolor(r, g, b, alpha),
            cfg.x, cfg.y, groundZ + 10
        )
    end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
    ensureAssets()
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    destroyAssets()
end)
