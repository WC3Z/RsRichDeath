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

-- Whether the triangle starting at tris[first] is wound the given way round as
-- seen from the viewer: facing 1 for one way, -1 for the other. Which one a
-- model's front faces use depends on where the model comes from.
local function faces_viewer(positions, tris, first, viewer, facing)
    local a = positions[tris[first] + 1]
    local b = positions[tris[first + 1] + 1]
    local c = positions[tris[first + 2] + 1]
    local abx, aby, abz = b.x - a.x, b.y - a.y, b.z - a.z
    local acx, acy, acz = c.x - a.x, c.y - a.y, c.z - a.z
    local nx = aby * acz - abz * acy
    local ny = abz * acx - abx * acz
    local nz = abx * acy - aby * acx
    local towards_viewer = nx * (viewer.x - a.x) + ny * (viewer.y - a.y) + nz * (viewer.z - a.z)
    return towards_viewer * facing > 0
end

-- Triangles further away first; with pieces, by their piece's distance first
-- (see find_pieces) and by their own only within a piece.
local function sort_far_to_near(triangles)
    table.sort(triangles, function(left, right)
        local left_piece, right_piece = left.piece_distance or 0, right.piece_distance or 0
        if left_piece ~= right_piece then
            return left_piece > right_piece
        end
        return left.distance > right.distance
    end)
end

-- Positions closer than this (in the positions' units) count as the same corner
-- when finding pieces: the export nudges split corners apart by hundredths.
local same_corner_distance = 1

local function corner_key(position)
    return string.format("%d,%d,%d",
        math.floor(position.x / same_corner_distance + 0.5),
        math.floor(position.y / same_corner_distance + 0.5),
        math.floor(position.z / same_corner_distance + 0.5))
end

-- Splits the parts' triangles into pieces: triangles connected through shared
-- corners, like each bar in a stack of gold bars. Single triangles that sort
-- well on their own can still go wrong between pieces (a lower bar's big top
-- face counted nearer than the side of the bar lying on it), while whole pieces
-- sort well by their middles; see parts_far_to_near. Done once per model, as the
-- positions don't change.
---@param parts { shapePositions: Vector3[], shapeTris: integer[] }[]
---@return { piece_of: table<table, table<integer, integer>>, middles: Vector3[] }
function triangle_order.find_pieces(parts)
    local parent = {}
    local function root(key)
        while parent[key] ~= key do
            parent[key] = parent[parent[key]]
            key = parent[key]
        end
        return key
    end
    local function join(a, b)
        local root_a, root_b = root(a), root(b)
        if root_a ~= root_b then
            parent[root_b] = root_a
        end
    end

    local corner_keys = {}
    for _, part in ipairs(parts) do
        local keys = {}
        for index, position in ipairs(part.shapePositions) do
            local key = corner_key(position)
            keys[index - 1] = key
            parent[key] = parent[key] or key
        end
        corner_keys[part] = keys
        local tris = part.shapeTris
        for first = 1, #tris - 2, 3 do
            join(keys[tris[first]], keys[tris[first + 1]])
            join(keys[tris[first]], keys[tris[first + 2]])
        end
    end

    local piece_of, middles, sums, piece_by_root = {}, {}, {}, {}
    for _, part in ipairs(parts) do
        local keys, tris, positions = corner_keys[part], part.shapeTris, part.shapePositions
        local pieces = {}
        piece_of[part] = pieces
        for first = 1, #tris - 2, 3 do
            local piece_root = root(keys[tris[first]])
            local piece = piece_by_root[piece_root]
            if not piece then
                piece = #sums + 1
                piece_by_root[piece_root] = piece
                sums[piece] = { x = 0, y = 0, z = 0, count = 0 }
            end
            pieces[first] = piece
            local sum = sums[piece]
            for corner = 0, 2 do
                local position = positions[tris[first + corner] + 1]
                sum.x, sum.y, sum.z = sum.x + position.x, sum.y + position.y, sum.z + position.z
                sum.count = sum.count + 1
            end
        end
    end
    for piece, sum in ipairs(sums) do
        middles[piece] = { x = sum.x / sum.count, y = sum.y / sum.count, z = sum.z / sum.count }
    end
    return { piece_of = piece_of, middles = middles }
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
--
-- With facing set (1 or -1, see faces_viewer), triangles that don't face the
-- viewer that way are left out: the back faces of a solid model can then never
-- show through, and fewer triangles have to be put in order.
--
-- With pieces (from find_pieces on the same parts), whole pieces are put in
-- order by their middles, and triangles only within their piece.
---@param parts { shapePositions: Vector3[], shapeRGBA: integer[], shapeTris: integer[] }[]
---@param viewer Vector3
---@param max_triangles integer
---@param facing integer?
---@param pieces { piece_of: table<table, table<integer, integer>>, middles: Vector3[] }?
---@return { shapePositions: Vector3[], shapeRGBA: integer[], shapeTris: integer[] }[]
function triangle_order.parts_far_to_near(parts, viewer, max_triangles, facing, pieces)
    local piece_distances = {}
    if pieces then
        for piece, middle in ipairs(pieces.middles) do
            local dx, dy, dz = middle.x - viewer.x, middle.y - viewer.y, middle.z - viewer.z
            piece_distances[piece] = dx * dx + dy * dy + dz * dz
        end
    end

    local triangles = {}
    for _, part in ipairs(parts) do
        local positions, tris = part.shapePositions, part.shapeTris
        local piece_of = pieces and pieces.piece_of[part]
        for first = 1, #tris - 2, 3 do
            if not facing or faces_viewer(positions, tris, first, viewer, facing) then
                table.insert(triangles, {
                    part = part,
                    first = first,
                    distance = squared_distance(positions, tris, first, viewer),
                    piece_distance = piece_of and piece_distances[piece_of[first]],
                })
            end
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
