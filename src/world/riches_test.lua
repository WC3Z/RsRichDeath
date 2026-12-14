-- TEST: draws cache models (converted to shape data in src/models) on Death's desk
-- with the ShapeList API, to see how they look as world shapes.
local triangle_order = require("src/world/triangle_order")

local riches_test = {}

local subscription_name = "Rich-Death riches test"

-- How far the camera has to move, in fine units, before the triangles are put in
-- a new order (see triangle_order).
local resort_distance = 8

-- Fine units (world and model positions) per tile.
local tile_size = 512

-- Height of the desk top above the ground, in fine units, as the game gives it on
-- the desk's own tiles. Used where the game gives no loc height: the desk's model
-- reaches past the tiles the desk takes up (see surface_height).
local desk_top_height = 1182

-- Death's desk: level, map square x and z, tile x and z.
local desk_tile = { 0, 6, 10, 29, 38 }
-- The player counts as in Death's office within this many tiles of his desk. The
-- riches are only placed and drawn there.
local office_radius = 40

-- What to draw and where. model is the file name in src/models. The spot is the
-- level, the map square, and the tile within it; the tile can have fractions: a
-- whole number is the middle of that tile, and 29.5 is the border between tiles
-- 29 and 30. height_offset moves the model up (or down when negative) from the
-- surface, in fine units, for models that float or sink there. name tells apart
-- entries with the same model (defaults to the model). draw_options go to models
-- that draw themselves (see model_draw_options).
local riches = {
    { model = "gold_bar", height_offset = -12, spot = { level = 0, square_x = 6, square_z = 10, x = 29.1, z = 38 } },
    { model = "red_partyhat", height_offset = -20, spot = { level = 0, square_x = 6, square_z = 10, x = 29.6, z = 38 } },
}

-- TEST: every model in floating rows in front of the desk, to check how they
-- look. float_height is the height above the ground, in fine units, instead of
-- the surface there.
-- Draw options per model (see model_draw_options), like { twoSided = true } for
-- models built partly from single-sided strips, which vanish from behind.
local showcase_draw_options = {}

local function add_showcase(model, x, z)
    table.insert(riches, {
        model = model,
        name = string.format("showcase_%s_%s_%s", model, x, z),
        float_height = desk_top_height,
        draw_options = showcase_draw_options[model],
        spot = { level = 0, square_x = 6, square_z = 10, x = x, z = z },
    })
end

-- Items, half a tile apart, two tiles in front of the desk.
local showcase_items = {
    "gold_bar", "red_partyhat", "yellow_partyhat", "blue_partyhat", "green_partyhat",
    "purple_partyhat", "white_partyhat", "santa_hat", "christmas_cracker", "pumpkin",
    "easter_egg", "half_full_wine_jug", "scythe", "coin_stack",
}
for index, model in ipairs(showcase_items) do
    add_showcase(model, 26 + (index - 1) * 0.5, 36)
end

-- Varrock bank gold bars (a loc), two tiles further, then hero items and gems.
add_showcase("bank_gold_bars", 26, 34)
local showcase_hero_items_and_gems = {
    "hazelmeres_signet_ring", "explorer_hat", "hero_mattock", "hero_hatchet",
    "diamond", "ruby", "emerald", "sapphire", "dragonstone", "onyx",
}
for index, model in ipairs(showcase_hero_items_and_gems) do
    add_showcase(model, 27 + (index - 1) * 0.6, 34)
end

-- The converter's largest part, in triangles: the most one draw is given.
local max_triangles_per_draw = 128

-- Which way round the exported models wind the triangles facing the camera (see
-- triangle_order.parts_far_to_near). Found in game: with 1 the models look
-- solid, with -1 only their far sides are left.
local front_facing = 1

-- What's drawn, as groups of the model parts placed at the same point (a pile
-- and its plinth, say): the parts are sorted far to near together, since the
-- ShapeList keeps no depth between them either (see triangle_order). Each group
-- holds its translation, its model parts and their pieces (found once, see
-- triangle_order.find_pieces), the parts it's drawn as now (in that order), and
-- where the camera was when they were put in that order.
local placed = {}

-- Every entry with its model's parts, loaded once at start; models that aren't
-- there are left out.
local loaded = {}
-- Entries not placed yet: their spot wasn't loaded when last tried.
local waiting = {}
local in_office = false

-- The model's parts, or nil when its file isn't there (not converted yet).
local function load_parts(model)
    local loaded, parts = pcall(require, "src/models/" .. model)
    if not loaded then
        print("[Riches test] no model src/models/" .. model .. ".lua, skipped")
        return nil
    end
    return parts
end

-- The spot in fine coordinates, measured from the middle of its whole tile.
---@return Vector3
local function spot_position(spot)
    local whole_x, whole_z = math.floor(spot.x + 0.5), math.floor(spot.z + 0.5)
    local middle = CoordGrid.new(spot.level, spot.square_x, spot.square_z, whole_x, whole_z):ToCoordFine(true).position
    return Vector3.new(middle.x + (spot.x - whole_x) * tile_size, middle.y, middle.z + (spot.z - whole_z) * tile_size)
end

-- How high the top of whatever stands at the position is, like the desk. The
-- LOCATION offset is the height the game gives the loc there (presumably what
-- dropped items are put on); without one, the tuned desk height is used.
---@param level number
---@param position Vector3
---@param model string Only for the TEMPORARY print
---@return number?
local function surface_height(level, position, model)
    local x, z = math.floor(position.x), math.floor(position.z)
    local ground_height = World.GetGroundHeight(level, x, z)
    if ground_height <= 0 then
        return nil -- the office isn't loaded yet
    end
    local loc_height = World.GetGroundHeight(level, x, z, HeightOffsetType.LOCATION)
    -- TEMPORARY: compare the loc height with the tuned desk height
    print(string.format("[Riches test] %s: ground %d, with loc offset %d (+%d), desk top fallback +%d",
        model, ground_height, loc_height, loc_height - ground_height, desk_top_height))
    if loc_height > ground_height then
        return loc_height
    end
    return ground_height + desk_top_height
end

-- How high the entry is drawn: float_height above the ground, or on the surface
-- there (like the desk).
local function entry_height(riches_entry, position)
    local level = riches_entry.spot.level
    if riches_entry.float_height then
        local ground_height = World.GetGroundHeight(level, math.floor(position.x), math.floor(position.z))
        if ground_height <= 0 then
            return nil -- not loaded yet
        end
        return ground_height + riches_entry.float_height
    end
    return surface_height(level, position, riches_entry.name or riches_entry.model)
end

-- The group at the translation, made when there's none there yet.
-- Newer files from the model converter come with their own draw(position,
-- options): it leaves out hidden faces, sorts the rest per view, and keeps the
-- game from re-sorting its separate draws by their bounds. Those models draw
-- themselves; older files are only shape data, put in order by triangle_order.
local function draws_itself(parts)
    return type(parts.draw) == "function"
end

-- What's passed to a model's own draw: the entry's draw_options (twoSided to
-- draw both sides of each face, opaque to draw see-through colours solid), and
-- ignoreDepth false, so it's hidden behind the world like the rest.
local function model_draw_options(riches_entry)
    local options = { ignoreDepth = false }
    for key, value in pairs(riches_entry.draw_options or {}) do
        options[key] = value
    end
    return options
end

local function group_at(translation)
    for _, group in ipairs(placed) do
        local other = group.translation
        if other.x == translation.x and other.y == translation.y and other.z == translation.z then
            return group
        end
    end
    local group = { translation = translation, parts = {}, pieces = nil, drawn_parts = {}, sorted_for = nil, models = {} }
    table.insert(placed, group)
    return group
end

local function place(riches_entry, parts)
    local position = spot_position(riches_entry.spot)
    local height = entry_height(riches_entry, position)
    if not height then
        return false
    end

    local group = group_at(Vector3.new(position.x, height + (riches_entry.height_offset or 0), position.z))
    if draws_itself(parts) then
        table.insert(group.models, { model = parts, options = model_draw_options(riches_entry) })
        return true
    end
    for _, part in ipairs(parts) do
        table.insert(group.parts, part)
    end
    group.pieces = nil
    group.sorted_for = nil
    return true
end

local function moved_far(from, to)
    if not from then
        return true
    end
    local dx, dy, dz = to.x - from.x, to.y - from.y, to.z - from.z
    return dx * dx + dy * dy + dz * dz > resort_distance * resort_distance
end

-- Puts the group's triangles in far-to-near order when the camera has moved.
local function sort_for_camera(group, camera)
    if not moved_far(group.sorted_for, camera) then
        return
    end
    -- The shapes are only moved (no rotation or scale), so the camera in the
    -- shape's own space is just the camera minus the translation.
    local translation = group.translation
    local viewer = { x = camera.x - translation.x, y = camera.y - translation.y, z = camera.z - translation.z }
    group.pieces = group.pieces or triangle_order.find_pieces(group.parts)
    group.drawn_parts = triangle_order.parts_far_to_near(group.parts, viewer, max_triangles_per_draw, front_facing, group.pieces)
    group.sorted_for = { x = camera.x, y = camera.y, z = camera.z }
end

local function squared_distance(from, to)
    local dx, dy, dz = to.x - from.x, to.y - from.y, to.z - from.z
    return dx * dx + dy * dy + dz * dz
end

-- Draws every group for this frame, the furthest group first so nearer riches
-- cover it. ShapeList.Draw only lasts one frame, but unlike a ShapeInstance it
-- takes new triangles straight away: an instance given new shape data every
-- frame while the camera moved wasn't drawn at all.
local function draw()
    if not in_office or #placed == 0 or not Camera.IsAvailable() then
        return
    end
    local camera = Camera.GetPosition()
    table.sort(placed, function(left, right)
        return squared_distance(left.translation, camera) > squared_distance(right.translation, camera)
    end)
    for _, group in ipairs(placed) do
        -- A model drawing itself keeps its view in the model file, so one model
        -- in two spots is sorted again for each spot every frame.
        for _, entry in ipairs(group.models) do
            entry.model.draw(group.translation, entry.options)
        end
        if #group.parts > 0 then
            sort_for_camera(group, camera)
        end
        for _, part in ipairs(group.drawn_parts) do
            ShapeList.Draw({
                shapePositions = part.shapePositions,
                shapeRGBA = part.shapeRGBA,
                shapeTris = part.shapeTris,
                translation = group.translation,
                ignoreDepth = false,
            })
        end
    end
end

-- How many tiles the player is from Death's desk, ignoring height, or nil when
-- the player isn't there to ask.
---@return number?
local function player_tiles_from_desk()
    local player = Player.GetEntity()
    if not player then
        return nil
    end
    local position = player.coordGrid:ToCoordFine(true).position
    local desk = CoordGrid.new(table.unpack(desk_tile)):ToCoordFine(true).position
    return math.sqrt((position.x - desk.x) ^ 2 + (position.z - desk.z) ^ 2) / tile_size
end

-- Places the entries still waiting.
local function place_waiting()
    local still_waiting = {}
    for _, entry in ipairs(waiting) do
        if not place(entry.riches_entry, entry.parts) then
            table.insert(still_waiting, entry)
        end
    end
    waiting = still_waiting
end

-- Every server tick: on entering the office everything is placed again (so the
-- heights are read fresh), and on leaving nothing is drawn any more.
local function check_office()
    local distance = player_tiles_from_desk()
    local now_in_office = distance ~= nil and distance <= office_radius
    if now_in_office and not in_office then
        placed = {}
        waiting = {}
        for _, entry in ipairs(loaded) do
            table.insert(waiting, entry)
        end
    elseif not now_in_office and in_office then
        placed = {}
        waiting = {}
    end
    in_office = now_in_office

    if in_office then
        place_waiting()
    end
end

function riches_test.start()
    loaded = {}
    for _, riches_entry in ipairs(riches) do
        local parts = load_parts(riches_entry.model)
        if parts then
            table.insert(loaded, { riches_entry = riches_entry, parts = parts })
        end
    end

    Event.ServerLogic.Subscribe(subscription_name, check_office)
    Event.Draw.Subscribe(subscription_name, draw)
end

function riches_test.stop()
    Event.ServerLogic.Unsubscribe(subscription_name)
    Event.Draw.Unsubscribe(subscription_name)
    placed = {}
    waiting = {}
    in_office = false
end

return riches_test
