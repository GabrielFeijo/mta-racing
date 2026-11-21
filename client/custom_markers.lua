MtaRaceMarkers = {}

local assetsLoaded = false
local textures = {}
local decalShaders = {}
local pylonShader = nil
local shaderFailed = false
local surfaceCache = {}
local surfaceCacheCount = 0
local SURFACE_CACHE_TTL_MS = 450

local SVG_SOURCES = {
    apexPad     = { path = "assets/markers/apex_pad.svg",     w = 512,  h = 512, decal = true },
    sectorLine  = { path = "assets/markers/sector_line.svg",  w = 512,  h = 64,  decal = true },
    gatePylon   = { path = "assets/markers/gate_pylon.svg",   w = 256,  h = 512, decal = false },
    finishStrip = { path = "assets/markers/finish_strip.svg", w = 512,  h = 256, decal = true },
    finishArch  = { path = "assets/markers/finish_arch.svg",  w = 1024, h = 256, decal = false },
    gridBox     = { path = "assets/markers/grid_box.svg",     w = 256,  h = 512, decal = true },
    vendorSeal  = { path = "assets/markers/vendor_seal.svg",  w = 512,  h = 512, decal = true },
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

    local canUseDecalShader = fileExists("assets/shaders/asphalt_decal.fx")

    for key, spec in pairs(SVG_SOURCES) do
        local tex = loadSvgTexture(spec.path, spec.w, spec.h)
        textures[key] = tex
        if spec.decal and isElement(tex) and canUseDecalShader then
            local dsh = dxCreateShader("assets/shaders/asphalt_decal.fx")
            if isElement(dsh) then
                dxSetShaderValue(dsh, "gTexture", tex)
                decalShaders[key] = dsh
            end
        end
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
    for key, sh in pairs(decalShaders) do
        if isElement(sh) then
            destroyElement(sh)
        end
        decalShaders[key] = nil
    end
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
    surfaceCache = {}
    surfaceCacheCount = 0
end

local function getDecalMaterial(key)
    local sh = decalShaders[key]
    if isElement(sh) then
        return sh, 0.018
    end
    return textures[key], 0.028
end

local function sampleSurface(x, y, refZ, nowMs)
    local tick = nowMs or getTickCount()
    local kx = math.floor(x * 4 + 0.5)
    local ky = math.floor(y * 4 + 0.5)
    local kz = math.floor(refZ * 2 + 0.5)
    local key = kx .. ":" .. ky .. ":" .. kz
    local cached = surfaceCache[key]
    if cached and (tick - cached.tick) <= SURFACE_CACHE_TTL_MS then
        return cached.z, cached.nx, cached.ny, cached.nz
    end

    local z = nil
    local nx, ny, nz = 0, 0, 1

    local hit, _, _, hz, _, rnx, rny, rnz = processLineOfSight(
        x, y, refZ + 2.6,
        x, y, refZ - 4.2,
        true,
        false,
        false,
        true,
        false,
        false,
        false,
        false
    )

    if hit and hz and math.abs(hz - refZ) <= 3.6 then
        z = hz
        if rnz and rnz >= 0.38 then
            local len = math.sqrt(rnx * rnx + rny * rny + rnz * rnz)
            if len > 0.001 then
                nx, ny, nz = rnx / len, rny / len, rnz / len
            end
        end
    else
        local gz = getGroundPosition(x, y, refZ + 1.8)
        if gz and gz ~= 0 and math.abs(gz - refZ) <= 3.6 then
            z = gz
        else
            z = refZ - 0.5
        end
    end

    if surfaceCacheCount > 640 then
        surfaceCache = {}
        surfaceCacheCount = 0
    end
    if not surfaceCache[key] then
        surfaceCacheCount = surfaceCacheCount + 1
    end
    surfaceCache[key] = { z = z, nx = nx, ny = ny, nz = nz, tick = tick }
    return z, nx, ny, nz
end

local function resolveLaneCenter(cp, rightX, rightY, nowMs)
    local cz, cnx, cny, cnz = sampleSurface(cp.x, cp.y, cp.z, nowMs)
    local probeOffset = 2.35
    local lx, ly = cp.x - rightX * probeOffset, cp.y - rightY * probeOffset
    local rx, ry = cp.x + rightX * probeOffset, cp.y + rightY * probeOffset
    local lz, lnx, lny, lnz = sampleSurface(lx, ly, cp.z, nowMs)
    local rz, rnx, rny, rnz = sampleSurface(rx, ry, cp.z, nowMs)

    local dropL = cz - lz
    local dropR = cz - rz

    if dropL >= 0.13 and dropL <= 0.85 and dropL >= dropR then
        return cp.x - rightX * 1.85, cp.y - rightY * 1.85, lz, lnx, lny, lnz
    elseif dropR >= 0.13 and dropR <= 0.85 then
        return cp.x + rightX * 1.85, cp.y + rightY * 1.85, rz, rnx, rny, rnz
    end

    return cp.x, cp.y, cz, cnx, cny, cnz
end

local function drawSlopedDecal(cx, cy, refZ, dirX, dirY, halfLen, width, matKey, color, nowMs)
    local mat, lift = getDecalMaterial(matKey)
    if not isElement(mat) then
        return
    end

    local cz, nx, ny, nz = sampleSurface(cx, cy, refZ, nowMs)
    local fx, fy = cx + dirX * halfLen, cy + dirY * halfLen
    local bx, by = cx - dirX * halfLen, cy - dirY * halfLen
    local fz = sampleSurface(fx, fy, cz, nowMs)
    local bz = sampleSurface(bx, by, cz, nowMs)

    local maxSlopeDelta = halfLen * 0.24
    if math.abs(fz - cz) > maxSlopeDelta then
        fz = math.min(fz, cz)
    end
    if math.abs(bz - cz) > maxSlopeDelta then
        bz = math.min(bz, cz)
    end
    if math.abs(fz - bz) > (halfLen * 0.36) then
        local low = math.min(fz, bz, cz)
        fz = low
        bz = low
        cz = low
    end

    local ox, oy, oz = nx * lift, ny * lift, nz * lift
    local midZ = (fz + bz) * 0.5 + oz

    dxDrawMaterialLine3D(
        fx + ox, fy + oy, fz + oz,
        bx + ox, by + oy, bz + oz,
        mat, width, color,
        cx + nx * 10, cy + ny * 10, midZ + nz * 10
    )
end

local function drawSegmentedGateStrip(cx, cy, refZ, dirX, dirY, rightX, rightY, spanHalf, halfDepth, matKey, color, segments, nowMs)
    local mat, lift = getDecalMaterial(matKey)
    if not isElement(mat) then
        return
    end

    local count = segments or 5
    local totalW = spanHalf * 2.0
    local segW = totalW / count

    for i = 1, count do
        local offset = -spanHalf + (i - 0.5) * segW
        local sx = cx + rightX * offset
        local sy = cy + rightY * offset
        local sz, nx, ny, nz = sampleSurface(sx, sy, refZ, nowMs)

        local fx, fy = sx + dirX * halfDepth, sy + dirY * halfDepth
        local bx, by = sx - dirX * halfDepth, sy - dirY * halfDepth
        local fz = sampleSurface(fx, fy, sz, nowMs)
        local bz = sampleSurface(bx, by, sz, nowMs)

        if math.abs(fz - bz) > (halfDepth * 0.55) then
            local base = math.min(sz, fz, bz)
            fz = base
            bz = base
        end

        local ox, oy, oz = nx * lift, ny * lift, nz * lift
        local midZ = (fz + bz) * 0.5 + oz

        dxDrawMaterialLine3D(
            fx + ox, fy + oy, fz + oz,
            bx + ox, by + oy, bz + oz,
            mat, segW * 1.02, color,
            sx + nx * 10, sy + ny * 10, midZ + nz * 10
        )
    end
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

local function computeTrackOrFallbackDir(cp, nextCp, prevCp, isFinal)
    if isFinal and prevCp then
        return computeHeadingVector(prevCp.x, prevCp.y, cp.x, cp.y)
    end
    if nextCp and prevCp then
        local inX, inY = computeHeadingVector(prevCp.x, prevCp.y, cp.x, cp.y)
        local outX, outY = computeHeadingVector(cp.x, cp.y, nextCp.x, nextCp.y)
        local bx, by = inX + outX, inY + outY
        local blen = math.sqrt(bx * bx + by * by)
        if blen > 0.25 then
            return bx / blen, by / blen
        end
        return outX, outY
    end
    if nextCp then
        return computeHeadingVector(cp.x, cp.y, nextCp.x, nextCp.y)
    end
    if prevCp then
        return computeHeadingVector(prevCp.x, prevCp.y, cp.x, cp.y)
    end
    local px, py = getElementPosition(localPlayer)
    return computeHeadingVector(px, py, cp.x, cp.y)
end

local function drawFloatingTag(wx, wy, wz, text, subText)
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

    dxDrawMaterialLine3D(px, py, baseZ + height, px, py, baseZ - 0.02, mat, width, color)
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
    local dirX, dirY = computeTrackOrFallbackDir(cp, nextCp, prevCp, isFinal)
    local rightX, rightY = dirY, -dirX

    local r, g, b = 255, 255, 255
    local alphaGround = 248
    local alphaPylon = 245
    local groundCol = tocolor(r, g, b, alphaGround)

    local gateRadius = tonumber(radius) or Config.Race.checkpointRadius
    local spanHalf = gateRadius * 0.86

    if isFinal then
        drawSegmentedGateStrip(cp.x, cp.y, cp.z, dirX, dirY, rightX, rightY, spanHalf, 0.95, "finishStrip", groundCol, 5, nowMs)
    else
        drawSegmentedGateStrip(cp.x, cp.y, cp.z, dirX, dirY, rightX, rightY, spanHalf, 0.34, "sectorLine", tocolor(r, g, b, 215), 5, nowMs)
        local laneX, laneY = resolveLaneCenter(cp, rightX, rightY, nowMs)
        local padHalfLen = math.min(gateRadius * 0.56, 3.35)
        local padWidth = math.min(gateRadius * 0.92, 4.75)
        drawSlopedDecal(laneX, laneY, cp.z, dirX, dirY, padHalfLen, padWidth, "apexPad", groundCol, nowMs)
    end

    local lx = cp.x - rightX * spanHalf
    local ly = cp.y - rightY * spanHalf
    local rx = cp.x + rightX * spanHalf
    local ry = cp.y + rightY * spanHalf
    local lz = sampleSurface(lx, ly, cp.z, nowMs)
    local rz = sampleSurface(rx, ry, cp.z, nowMs)

    local pylonH = isFinal and (visCfg.finishPylonHeight or 2.35) or (visCfg.gatePylonHeight or 1.85)
    local pylonW = isFinal and 0.92 or 0.78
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

    if distFromCam >= 22 then
        local label = isFinal and "CHEGADA" or string.format("%dm", math.floor(distFromCam))
        local tagZ = math.max(lz, rz) + math.max(pylonH, 1.5) + (isFinal and 0.85 or 0.65)
        drawFloatingTag(cp.x, cp.y, tagZ, label, isFinal and "LINHA FINAL" or nil)
    end
end

function MtaRaceMarkers.drawNextPreview(nextCp, followingCp, cpRef, distFromCam, nowMs)
    if not nextCp or (Config.WorldVisuals.showNextPreview == false) then
        return
    end
    ensureAssets()

    local maxDist = Config.WorldVisuals.drawDistance or 420.0
    if distFromCam > maxDist then
        return
    end

    local dirX, dirY = computeTrackOrFallbackDir(nextCp, followingCp, cpRef)
    local rightX, rightY = dirY, -dirX
    local gateRadius = tonumber(nextCp.radius) or Config.Race.checkpointRadius
    local alpha = Config.WorldVisuals.nextPreviewAlpha or 105
    local ghostCol = tocolor(255, 255, 255, alpha)

    local laneX, laneY = resolveLaneCenter(nextCp, rightX, rightY, nowMs)
    local padHalfLen = math.min(gateRadius * 0.48, 2.85)
    local padWidth = math.min(gateRadius * 0.78, 4.1)
    drawSlopedDecal(laneX, laneY, nextCp.z, dirX, dirY, padHalfLen, padWidth, "apexPad", ghostCol, nowMs)

    local span = gateRadius * 0.82
    local gx1, gy1 = nextCp.x - rightX * span, nextCp.y - rightY * span
    local gx2, gy2 = nextCp.x + rightX * span, nextCp.y + rightY * span
    local gz1 = sampleSurface(gx1, gy1, nextCp.z, nowMs)
    local gz2 = sampleSurface(gx2, gy2, nextCp.z, nowMs)
    local pCol = tocolor(255, 255, 255, math.floor(alpha * 0.9))
    drawGatePylon(gx1, gy1, gz1, 1.35, 0.62, pCol, nowMs / 1000.0)
    drawGatePylon(gx2, gy2, gz2, 1.35, 0.62, pCol, nowMs / 1000.0)
end

function MtaRaceMarkers.drawGridBox(slot, index, distFromCam, showLabel)
    if not slot or distFromCam > 220 then
        return
    end
    ensureAssets()

    local rad = math.rad(tonumber(slot.rot) or 0)
    local dirX, dirY = -math.sin(rad), math.cos(rad)
    local halfLen = 2.55
    local width = 2.55
    local col = tocolor(255, 255, 255, 240)
    local nowMs = getTickCount()

    drawSlopedDecal(slot.x, slot.y, slot.z, dirX, dirY, halfLen, width, "gridBox", col, nowMs)

    if showLabel and distFromCam < 90 then
        local gz = sampleSurface(slot.x, slot.y, slot.z, nowMs)
        drawFloatingTag(slot.x, slot.y, gz + 1.15, string.format("P%d", index), nil)
    end
end

function MtaRaceMarkers.drawBuilderCheckpoint(cp, nextCp, prevCp, idx, isLast, isLoop, distFromCam, nowMs)
    if not cp or distFromCam > 340 then
        return
    end
    ensureAssets()

    local col = tocolor(255, 255, 255, 235)
    local dirX, dirY = computeTrackOrFallbackDir(cp, nextCp, prevCp)
    local rightX, rightY = dirY, -dirX
    local gateRadius = tonumber(cp.radius) or Config.Race.checkpointRadius
    local spanHalf = gateRadius * 0.84

    drawSegmentedGateStrip(cp.x, cp.y, cp.z, dirX, dirY, rightX, rightY, spanHalf, 0.32, "sectorLine", tocolor(255, 255, 255, 200), 5, nowMs)
    local laneX, laneY = resolveLaneCenter(cp, rightX, rightY, nowMs)
    drawSlopedDecal(laneX, laneY, cp.z, dirX, dirY, math.min(gateRadius * 0.52, 3.1), math.min(gateRadius * 0.86, 4.5), "apexPad", col, nowMs)

    local lx, ly = cp.x - rightX * spanHalf, cp.y - rightY * spanHalf
    local rx, ry = cp.x + rightX * spanHalf, cp.y + rightY * spanHalf
    local lz = sampleSurface(lx, ly, cp.z, nowMs)
    local rz = sampleSurface(rx, ry, cp.z, nowMs)

    drawGatePylon(lx, ly, lz, 1.75, 0.74, col, nowMs / 1000.0)
    drawGatePylon(rx, ry, rz, 1.75, 0.74, col, nowMs / 1000.0)

    if distFromCam < 160 then
        local title = (isLast and not isLoop) and string.format("CP %02d (FIM)", idx) or string.format("CP %02d", idx)
        drawFloatingTag(cp.x, cp.y, math.max(lz, rz) + 2.25, title, nil)
    end
end

function MtaRaceMarkers.drawVendorBeacon(cfg, nowMs, isNear)
    if not cfg then
        return
    end
    ensureAssets()

    local radius = Config.WorldVisuals.vendorSealRadius or (cfg.markerSize or 1.45)
    local alpha = isNear and 250 or 230
    drawSlopedDecal(cfg.x, cfg.y, cfg.z, 1, 0, radius, radius * 2.0, "vendorSeal", tocolor(255, 255, 255, alpha), nowMs)
end

addEventHandler("onClientResourceStart", resourceRoot, function()
    ensureAssets()
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    destroyAssets()
end)
