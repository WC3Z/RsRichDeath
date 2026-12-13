-- The ShapeList draws a shape's triangles in list order, with no depth between
-- them: a later triangle covers an earlier one wherever they overlap, so the far
-- side of a solid shape can show through its near side. Drawing the triangles
-- furthest from the camera first (the painter's algorithm) makes the near ones
-- cover the far ones, from any side and however each triangle is wound.
local triangle_order = {}

-- How far the middle of the triangle starting at tris[first] is from the viewer,
-- squared (only used to compare).
local function squared_distance(positions, tris, first, viewer)
    local a = positions[tris[first] + 1]
    local b = positions[tris[first + 1] + 1]
    local c = positions[tris[first + 2] + 1]
    local dx = (a.x + b.x + c.x) / 3 - viewer.x
    local dy = (a.y + b.y + c.y) / 3 - viewer.y
    local dz = (a.z + b.z + c.z) / 3 - viewer.z
    return dx * dx + dy * dy + dz * dz
end

local function sort_far_to_near(triangles)
    table.sort(triangles, function(left, right)
        return left.distance > right.distance
    end)
end

-- The triangle indices reordered so the triangles whose middles are furthest
-- from the viewer come first. Indices are 0-based, like ShapeData's tris; the
-- viewer is in the same space as the positions.
---@param positions Vector3[]
---@param tris integer[]
---@param viewer Vector3
---@return integer[]
function triangle_order.far_to_near(positions, tris, viewer)
    local triangles = {}
    for first = 1, #tris - 2, 3 do
        table.insert(triangles, { first = first, distance = squared_distance(positions, tris, first, viewer) })
    end
    sort_far_to_near(triangles)

    local sorted = {}
    for _, triangle in ipairs(triangles) do
        table.insert(sorted, tris[triangle.first])
        table.insert(sorted, tris[triangle.first + 1])
        table.insert(sorted, tris[triangle.first + 2])
    end
    return sorted
end

-- Sorting each part on its own isn't enough when a model is split into parts, or
-- when several models share a spot (a coin pile on its plinth): the parts are
-- still drawn one after the other, so a far part can cover a near one. This puts
-- the triangles of all the parts in one far-to-near order, then cuts that order
-- into new parts of at most max_triangles each (drawn in the order returned),
-- each with only the positions and colours its own triangles use.
---@param parts { shapePositions: Vector3[], shapeRGBA: integer[], shapeTris: integer[] }[]
---@param viewer Vector3
---@param max_triangles integer
---@return { shapePositions: Vector3[], shapeRGBA: integer[], shapeTris: integer[] }[]
function triangle_order.parts_far_to_near(parts, viewer, max_triangles)
    local triangles = {}
    for _, part in ipairs(parts) do
        local tris = part.shapeTris
        for first = 1, #tris - 2, 3 do
            table.insert(triangles, { part = part, first = first, distance = squared_distance(part.shapePositions, tris, first, viewer) })
        end
    end
    sort_far_to_near(triangles)

    local new_parts = {}
    local new_part, new_index_of
    for _, triangle in ipairs(triangles) do
        if not new_part or #new_part.shapeTris >= max_triangles * 3 then
            new_part = { shapePositions = {}, shapeRGBA = {}, shapeTris = {} }
            -- per old part: its position index -> the index in the new part
            new_index_of = {}
            table.insert(new_parts, new_part)
        end

        local part = triangle.part
        local index_of = new_index_of[part]
        if not index_of then
            index_of = {}
            new_index_of[part] = index_of
        end
        for corner = 0, 2 do
            local old_index = part.shapeTris[triangle.first + corner]
            local new_index = index_of[old_index]
            if not new_index then
                new_index = #new_part.shapePositions
                table.insert(new_part.shapePositions, part.shapePositions[old_index + 1])
                -- A part without colours is drawn white (ShapeData's default)
                table.insert(new_part.shapeRGBA, part.shapeRGBA[old_index + 1] or 0xFFFFFFFF)
                index_of[old_index] = new_index
            end
            table.insert(new_part.shapeTris, new_index)
        end
    end
    return new_parts
end

return triangle_order
