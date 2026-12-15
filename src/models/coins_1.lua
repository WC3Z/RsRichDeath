-- Generated from OBJ; colours sample textures at vertices only.
-- In Event.Draw: model.draw(position) or model.draw(position, { yaw = 90, scale = 2 })
local parts = {
  {shapePositions={Vector3.new(-8.000000,12.000000,24.000000),Vector3.new(-8.000000,0.000000,24.000000),Vector3.new(8.000000,12.000000,24.000000),Vector3.new(8.000000,0.000000,24.000000),Vector3.new(8.000000,12.000000,-24.000000),Vector3.new(8.000000,0.000000,-24.000000),Vector3.new(-8.000000,12.000000,-24.000000),Vector3.new(-8.000000,0.000000,-24.000000),Vector3.new(24.000000,12.000000,8.000000),Vector3.new(24.000000,0.000000,8.000000),Vector3.new(24.000000,12.000000,-8.000000),Vector3.new(24.000000,0.000000,-8.000000),Vector3.new(-24.000000,12.000000,-8.000000),Vector3.new(-24.000000,0.000000,-8.000000),Vector3.new(-24.000000,12.000000,8.000000),Vector3.new(-24.000000,0.000000,8.000000),Vector3.new(-23.996838,12.000000,7.990513),Vector3.new(-8.005547,12.000000,-23.991679),Vector3.new(-23.990000,12.000000,-8.000000),Vector3.new(7.991679,12.000000,-23.994453),Vector3.new(23.990000,12.000000,-8.000000),Vector3.new(23.990513,12.000000,7.996838),Vector3.new(7.995528,12.000000,23.991056),Vector3.new(-8.000000,12.000000,23.990000),},shapeRGBA={0xB77B01FF,0xB77B01FF,0xDB9302FF,0xDB9302FF,0x976601FF,0x976601FF,0x976601FF,0x976601FF,0xD38E02FF,0xD38E02FF,0xA36E01FF,0xA36E01FF,0x976601FF,0x976601FF,0x976601FF,0x976601FF,0xFFAB02FF,0xFFAB02FF,0xFFAB02FF,0xFFAB02FF,0xFFAB02FF,0xFFAB02FF,0xFFAB02FF,0xFFAB02FF,},shapeTris={0,1,2,1,3,2,4,5,6,5,7,6,2,3,8,3,9,8,8,9,10,9,11,10,10,11,4,11,5,4,6,7,12,7,13,12,12,13,14,13,15,14,14,15,0,15,1,0,16,17,18,16,19,17,16,20,19,16,21,20,16,22,21,16,23,22,},colour=0xFFFFFFFF},
}
for _, part in ipairs(parts) do part.paintedRGBA = part.shapeRGBA end
local centreX, centreY, centreZ = 0, 6, 0
local radius, sourceOpaque = 26, true
local batchSize = 127
local views, offsets

-- Keep the indexed parts available to custom renderers. Build a compact,
-- sequential plane/centroid buffer only on the first camera-aware draw.
local geometry, points, colours
local visible, depth, reverse, bins
local batches, pending = {}, {}
local batchCount, stage = 0, 0
local lastX, lastY, lastZ, lastTwoSided, lastOpaque
local previousX, previousY, previousZ
local rotation, scale, binCount
local visibleCount, lo, hi

local function prepare()
    geometry, points, colours = {}, {}, {}
    visible, depth, reverse, bins = {}, {}, {}, {}
    local g, n = 0, 0
    for _, part in ipairs(parts) do
        local p, rgba, indices = part.shapePositions, part.shapeRGBA, part.shapeTris
        for i = 1, #indices, 3 do
            local ia, ib, ic = indices[i] + 1, indices[i + 1] + 1, indices[i + 2] + 1
            local a, b, c = p[ia], p[ib], p[ic]
            local ax, ay, az = a.x, a.y, a.z
            local bx, by, bz = b.x, b.y, b.z
            local cx, cy, cz = c.x, c.y, c.z
            local ux, uy, uz = bx - ax, by - ay, bz - az
            local vx, vy, vz = cx - ax, cy - ay, cz - az
            local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
            geometry[g + 1], geometry[g + 2], geometry[g + 3] = nx, ny, nz
            geometry[g + 4] = nx * ax + ny * ay + nz * az
            geometry[g + 5], geometry[g + 6], geometry[g + 7] = ax + bx + cx, ay + by + cy, az + bz + cz
            points[n + 1], points[n + 2], points[n + 3] = a, b, c
            colours[n + 1], colours[n + 2], colours[n + 3] = rgba[ia], rgba[ib], rgba[ic]
            g, n = g + 7, n + 3
        end
    end
    binCount = math.max(1, n // 12)
    for i = 1, binCount do bins[i] = {} end
end

local function fartherFirst(a, b)
    if depth[a] == depth[b] then return a < b end
    return depth[a] < depth[b]
end

local function project(x, y, z, twoSided, opaque)
    local dx, dy, dz = x - centreX, y - centreY, z - centreZ
    local distance = math.sqrt(dx*dx + dy*dy + dz*dz)
    local row, bit, weight
    -- A translucent, two-sided or interior view can expose hidden surfaces.
    if views and not twoSided and (sourceOpaque or opaque) and distance > radius then
        local yaw = math.floor(math.deg(math.atan(dx, dz)) / 12 + 0.5) % 30
        local pitch = math.deg(math.atan(dy, math.sqrt(dx*dx + dz*dz)))
        row = views[math.max(1, math.min(15, math.floor(pitch / 12 + 8.5)))]
        bit = 1 << yaw
        weight = distance * radius * (3 / 32768)
    end
    lo, hi = math.huge, -math.huge
    local count = 0
    local geo, ids, depths = geometry, visible, depth
    local face = 0
    for g = 1, #geo, 7 do
        face = face + 1
        local side = geo[g] * x + geo[g + 1] * y + geo[g + 2] * z - geo[g + 3]
        if (side > 0 and (not row or row[face] & bit ~= 0)) or (twoSided and side < 0) then
            local d = geo[g + 4] * dx + geo[g + 5] * dy + geo[g + 6] * dz
            if row then d = d + offsets[face] * weight end
            if d < lo then lo = d end
            if d > hi then hi = d end
            count = count + 1
            ids[count], depths[face] = face, d
            if twoSided then reverse[face] = side < 0 end
        end
    end
    visibleCount = count
end

-- Disjoint depth ranges avoid a global comparison sort. Sort within each
-- range at full precision so close layers never snap to a shared depth.
local function distribute()
    local ids, depths = visible, depth
    local factor = (binCount - 1) / (hi - lo)
    local floor = math.floor
    for i = 1, visibleCount do
        local f = ids[i]
        local bin = bins[1 + floor((depths[f] - lo) * factor)]
        bin[#bin + 1] = f
    end
end

local function sortBins()
    local count, ids, depths = 0, visible, depth
    for i = 1, binCount do
        local bin = bins[i]
        local n = #bin
        if n > 1 then
            if n > 12 then
                table.sort(bin, fartherFirst)
            else
                -- Most bins are tiny and already in source order for ties.
                for j = 2, n do
                    local f, k = bin[j], j
                    while k > 1 and depths[bin[k - 1]] > depths[f] do
                        bin[k] = bin[k - 1]
                        k = k - 1
                    end
                    bin[k] = f
                end
            end
        end
        for j = 1, n do
            ids[count + j], bin[j] = bin[j], nil
        end
        count = count + n
    end
end

-- The client can re-sort whole shapes by their bounds, undoing the face sort.
-- Enclose each batch with one zero-area triangle. Its midpoint advances along
-- the view ray, keeping the shape order monotone without moving visible vertices.
local function pack(target, first, last, twoSided, opaque)
    local mask = opaque and 0xFF or 0
    local ids, p, coloursIn = visible, points, colours
    if first > last then return end
    local count = (visibleCount + batchSize - 1) // batchSize
    local dx, dy, dz = lastX - centreX, lastY - centreY, lastZ - centreZ
    local distance = math.sqrt(dx*dx + dy*dy + dz*dz)
    local step = math.min(radius * 0.5, distance) / (count * math.max(distance, radius * 1e-6))
    local extent = radius * 1.25
    for j = first, last do
        local batch = target[j]
        if not batch then
            batch = { draw = { shapePositions = {}, shapeRGBA = {}, shapeTris = {} } }
            target[j] = batch
        end
        local draw = batch.draw
        local positions, rgba, tris = draw.shapePositions, draw.shapeRGBA, draw.shapeTris
        local n = 0
        for i = (j - 1) * batchSize + 1, math.min(j * batchSize, visibleCount) do
            local face = ids[i]
            local c = face * 3
            local a, b = c - 2, c - 1
            if twoSided and reverse[face] then b, c = c, b end
            positions[n + 1], positions[n + 2], positions[n + 3] = p[a], p[b], p[c]
            rgba[n + 1], rgba[n + 2], rgba[n + 3] = coloursIn[a] | mask, coloursIn[b] | mask, coloursIn[c] | mask
            n = n + 3
        end
        if count > 1 then
            local t = (j - (count + 1) * 0.5) * step
            local x, y, z = centreX + t*dx, centreY + t*dy, centreZ + t*dz
            if not batch.low then
                batch.low, batch.high = Vector3.new(0, 0, 0), Vector3.new(0, 0, 0)
            end
            local low, high = batch.low, batch.high
            low.x, low.y, low.z = x - extent, y - extent, z - extent
            high.x, high.y, high.z = x + extent, y + extent, z + extent
            positions[n + 1], positions[n + 2], positions[n + 3] = low, high, low
            rgba[n + 1], rgba[n + 2], rgba[n + 3] = 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF
            n = n + 3
        end
        for i = #tris + 1, n do tris[i] = i - 1 end
        for i = #tris, n + 1, -1 do positions[i], rgba[i], tris[i] = nil, nil, nil end
    end
end

-- For a fixed, dense model, optionally spread a new view over draw frames.
-- Always submit a complete view, never a mix of old and new surface layers.
local function update(x, y, z, options)
    local twoSided, opaque = options.twoSided, options.opaque
    local changed = twoSided ~= lastTwoSided or opaque ~= lastOpaque
    local staged = options.staged and previousX and not changed
    if staged then
        -- Detect cuts between frames, not cumulative motion during a rebuild.
        local u, v, w = x - previousX, y - previousY, z - previousZ
        local dx, dy, dz = x - centreX, y - centreY, z - centreZ
        staged = u*u + v*v + w*w < 0.04 * (dx*dx + dy*dy + dz*dz)
    end
    previousX, previousY, previousZ = x, y, z
    if stage == 0 and not changed and x == lastX and y == lastY and z == lastZ then return end
    if not staged or stage == 0 then
        if stage == 2 then
            -- Discard a distributed view before reusing its bins.
            for _, bin in ipairs(bins) do
                for j = #bin, 1, -1 do bin[j] = nil end
            end
        end
        project(x, y, z, twoSided, opaque)
        lastX, lastY, lastZ, lastTwoSided, lastOpaque = x, y, z, twoSided, opaque
        stage = hi > lo and 1 or 3
        if staged then return end
    end
    if stage == 1 then
        distribute()
        stage = 2
        if staged then return end
    end
    if stage == 2 then
        sortBins()
        stage = 3
        if staged then return end
    end
    local count = (visibleCount + batchSize - 1) // batchSize
    if staged then
        local half = count // 2
        if stage == 3 and half > 0 then
            pack(pending, 1, half, twoSided, opaque)
            stage = 4
            return
        end
        pack(pending, half + 1, count, twoSided, opaque)
        batches, pending = pending, batches
    else
        pack(batches, 1, count, twoSided, opaque)
    end
    batchCount, stage = count, 0
end

local defaults = {}
local function submit(position, options)
    for i = 1, batchCount do
        local draw = batches[i].draw
        if position then
            draw.translation, draw.rotation, draw.scale = position, rotation, scale
            draw.ignoreDepth = options.ignoreDepth or false
        end
        ShapeList.Draw(draw)
    end
end

function parts.draw(position, options)
    options = options or defaults
    if not Camera.IsAvailable() then
        -- Draw calls last one frame. A fixed model can keep its last complete
        -- view without advancing a pending sort against an invalid camera.
        if options.holdView then submit() end
        return
    end
    local yaw, size = options.yaw or 0, options.scale or 1
    assert(size > 0, "scale must be positive")
    if not geometry then
        prepare()
        rotation = Vector3.new(yaw, 0, 0)
        scale = Vector3.new(size, size, size)
    end
    rotation.x = yaw
    scale.x, scale.y, scale.z = size, size, size

    local eye = Camera.GetPosition()
    local dx, dy, dz = eye.x - position.x, eye.y - position.y, eye.z - position.z
    local radians = math.rad(yaw)
    local c, s = math.cos(radians), math.sin(radians)
    local x, y, z = (c * dx - s * dz) / size, dy / size, (s * dx + c * dz) / size
    update(x, y, z, options)
    submit(position, options)
end

return parts
