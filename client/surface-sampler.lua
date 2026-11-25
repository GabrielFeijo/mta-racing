MtaRaceSurface = {}

local floor = math.floor
local abs = math.abs
local min = math.min
local sqrt = math.sqrt

local HIT_CACHE_TTL_MS = 60000
local MISS_CACHE_TTL_MS = 750
local MAX_RAYCASTS_PER_FRAME = 4

MtaRaceSurface.COLLISION_STREAM_DIST = 135.0

local surfaceCache = {}
local surfaceCacheCount = 0
local frameRaycastTick = 0
local frameRaycastCount = 0

local function clampNum(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function computeSpatialKey(x, y, refZ)
    local cx = clampNum(x, -4096, 4095)
    local cy = clampNum(y, -4096, 4095)
    local cz = clampNum(refZ, -512, 1535)
    local kx = floor((cx + 4096) * 4 + 0.5)
    local ky = floor((cy + 4096) * 4 + 0.5)
    local kz = floor((cz + 512) * 2 + 0.5)
    return (kx * 32768 + ky) * 4096 + kz
end

local function pruneExpiredCache(tick)
    for k, entry in pairs(surfaceCache) do
        local ttl = entry.valid and HIT_CACHE_TTL_MS or MISS_CACHE_TTL_MS
        if (tick - entry.tick) > ttl then
            surfaceCache[k] = nil
            surfaceCacheCount = surfaceCacheCount - 1
        end
    end
end

local function normalizeNormal(rnx, rny, rnz)
    if not rnz or rnz < 0.38 then
        return 0, 0, 1
    end
    local len = sqrt(rnx * rnx + rny * rny + rnz * rnz)
    if len <= 0.001 then
        return 0, 0, 1
    end
    return rnx / len, rny / len, rnz / len
end

local function performSurfaceRaycast(x, y, refZ)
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
    if hit and hz and abs(hz - refZ) <= 3.6 then
        local nx, ny, nz = normalizeNormal(rnx, rny, rnz)
        return hz, nx, ny, nz, true
    end

    local gz = getGroundPosition(x, y, refZ + 1.8)
    if gz and gz ~= 0 and abs(gz - refZ) <= 3.6 then
        return gz, 0, 0, 1, true
    end

    return refZ - 0.5, 0, 0, 1, false
end

function MtaRaceSurface.resetCache()
    surfaceCache = {}
    surfaceCacheCount = 0
    frameRaycastTick = 0
    frameRaycastCount = 0
end

function MtaRaceSurface.sample(x, y, refZ, nowMs, skipRaycast)
    if skipRaycast then
        return refZ - 0.5, 0, 0, 1
    end

    local tick = nowMs or getTickCount()
    if frameRaycastTick ~= tick then
        frameRaycastTick = tick
        frameRaycastCount = 0
    end

    local key = computeSpatialKey(x, y, refZ)
    local cached = surfaceCache[key]
    if cached then
        local ttl = cached.valid and HIT_CACHE_TTL_MS or MISS_CACHE_TTL_MS
        if (tick - cached.tick) <= ttl then
            return cached.z, cached.nx, cached.ny, cached.nz
        end
    end

    if frameRaycastCount >= MAX_RAYCASTS_PER_FRAME then
        if cached then
            return cached.z, cached.nx, cached.ny, cached.nz
        end
        return refZ - 0.5, 0, 0, 1
    end

    frameRaycastCount = frameRaycastCount + 1
    local z, nx, ny, nz, isValid = performSurfaceRaycast(x, y, refZ)

    if surfaceCacheCount > 2048 then
        pruneExpiredCache(tick)
        if surfaceCacheCount > 2048 then
            surfaceCache = {}
            surfaceCacheCount = 0
        end
    end
    if not surfaceCache[key] then
        surfaceCacheCount = surfaceCacheCount + 1
    end
    surfaceCache[key] = { z = z, nx = nx, ny = ny, nz = nz, tick = tick, valid = isValid }
    return z, nx, ny, nz
end

function MtaRaceSurface.resolveLaneCenter(cp, rightX, rightY, nowMs, skipRaycast)
    local cz, cnx, cny, cnz = MtaRaceSurface.sample(cp.x, cp.y, cp.z, nowMs, skipRaycast)
    if skipRaycast then
        return cp.x, cp.y, cz, cnx, cny, cnz
    end

    local probeOffset = 2.35
    local lx, ly = cp.x - rightX * probeOffset, cp.y - rightY * probeOffset
    local rx, ry = cp.x + rightX * probeOffset, cp.y + rightY * probeOffset
    local lz, lnx, lny, lnz = MtaRaceSurface.sample(lx, ly, cp.z, nowMs, false)
    local rz, rnx, rny, rnz = MtaRaceSurface.sample(rx, ry, cp.z, nowMs, false)

    local dropL = cz - lz
    local dropR = cz - rz

    if dropL >= 0.13 and dropL <= 0.85 and dropL >= dropR then
        return cp.x - rightX * 1.85, cp.y - rightY * 1.85, lz, lnx, lny, lnz
    end
    if dropR >= 0.13 and dropR <= 0.85 then
        return cp.x + rightX * 1.85, cp.y + rightY * 1.85, rz, rnx, rny, rnz
    end
    return cp.x, cp.y, cz, cnx, cny, cnz
end

function MtaRaceSurface.clampSlopeHeights(cz, fz, bz, maxStepDelta, maxSpanDelta)
    if maxStepDelta then
        if abs(fz - cz) > maxStepDelta then
            fz = min(fz, cz)
        end
        if abs(bz - cz) > maxStepDelta then
            bz = min(bz, cz)
        end
    end

    if maxSpanDelta and abs(fz - bz) > maxSpanDelta then
        local low = min(cz, fz, bz)
        fz = low
        bz = low
    end

    return fz, bz
end
