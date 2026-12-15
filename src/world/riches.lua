-- Draws the riches in Death's office for the death cost paid (see
-- riches_milestones): models as shape data in src/models, drawn with the
-- ShapeList API.
local db = require("src/database/db")
local riches_milestones = require("src/world/riches_milestones")
local triangle_order = require("src/world/triangle_order")

local riches = {}

local subscription_name = "Rich-Death riches"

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


-- The converter's largest part, in triangles: the most one draw is given.
local max_triangles_per_draw = 128

-- Which way round the exported models wind the triangles facing the camera (see
-- triangle_order.parts_far_to_near). Found in game: with 1 the models look
-- solid, with -1 only their far sides are left.
local front_facing = 1

-- What's drawn, as groups of the models placed at the same point and turned the
-- same way (a pile and its plinth, say): their parts are sorted far to near
-- together, since the ShapeList keeps no depth between them either (see
-- triangle_order). Each group holds its translation and yaw, the models that
-- draw themselves (with their options), the other models' parts and their pieces
-- (found once, see triangle_order.find_pieces), the parts it's drawn as now (in
-- that order), and where the camera was when they were put in that order.
local placed = {}
-- Groups shown apart from the milestones (see show_extra), by key.
local extras = {}

-- The entries for the milestone shown (see riches_milestones), each with its
-- model's parts; models that aren't there are left out.
local loaded = {}
-- How many milestones the shown riches are for, or nil before they're loaded.
local shown_milestones = nil
-- A death cost to show instead of the one paid (see preview_cost).
local preview_cost = nil
-- Entries not placed yet: their spot wasn't loaded when last tried.
local waiting = {}
local in_office = false

-- The model's parts, or nil when its file isn't there.
local function load_parts(model)
    local found, parts = pcall(require, "src/models/" .. model)
    if not found then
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
---@return number?
local function surface_height(level, position)
    local x, z = math.floor(position.x), math.floor(position.z)
    local ground_height = World.GetGroundHeight(level, x, z)
    if ground_height <= 0 then
        return nil -- the office isn't loaded yet
    end
    local loc_height = World.GetGroundHeight(level, x, z, HeightOffsetType.LOCATION)
    if loc_height > ground_height then
        return loc_height
    end
    return ground_height + desk_top_height
end

-- How high the entry is drawn: height above the ground, or on the surface there
-- (like the desk).
local function entry_height(riches_entry, position)
    local level = riches_entry.spot.level
    if riches_entry.height then
        local ground_height = World.GetGroundHeight(level, math.floor(position.x), math.floor(position.z))
        if ground_height <= 0 then
            return nil -- not loaded yet
        end
        return ground_height + riches_entry.height
    end
    return surface_height(level, position)
end

-- Newer files from the model converter come with their own draw(position,
-- options): it leaves out hidden faces, sorts the rest per view, and keeps the
-- game from re-sorting its separate draws by their bounds. Those models draw
-- themselves; older files are only shape data, put in order by triangle_order.
local function draws_itself(parts)
    return type(parts.draw) == "function"
end

-- What's passed to a model's own draw: the draw_options (twoSided to draw both
-- sides of each face, opaque to draw see-through colours solid), the yaw and scale, and
-- ignoreDepth false, so it's hidden behind the world like the rest.
local function model_draw_options(draw_options, yaw, scale)
    local options = { ignoreDepth = false, yaw = yaw, scale = scale }
    for key, value in pairs(draw_options or {}) do
        options[key] = value
    end
    return options
end

local function new_group(translation, yaw, scale)
    return {
        translation = translation,
        yaw = yaw,
        rotation = yaw ~= 0 and Vector3.new(yaw, 0, 0) or nil,
        scale = scale,
        scale_vector = scale ~= 1 and Vector3.new(scale, scale, scale) or nil,
        models = {},
        parts = {},
        pieces = nil,
        drawn_parts = {},
        sorted_for = nil,
    }
end

-- The placed group at the translation, yaw and scale, made when there's none yet.
local function group_at(translation, yaw, scale)
    for _, group in ipairs(placed) do
        local other = group.translation
        if other.x == translation.x and other.y == translation.y and other.z == translation.z and group.yaw == yaw
            and group.scale == scale then
            return group
        end
    end
    local group = new_group(translation, yaw, scale)
    table.insert(placed, group)
    return group
end

local function add_model(group, parts, draw_options)
    if draws_itself(parts) then
        table.insert(group.models, { model = parts, options = model_draw_options(draw_options, group.yaw, group.scale) })
        return
    end
    for _, part in ipairs(parts) do
        table.insert(group.parts, part)
    end
    group.pieces = nil
    group.sorted_for = nil
end

local function place(riches_entry, parts)
    local position = spot_position(riches_entry.spot)
    local height = entry_height(riches_entry, position)
    if not height then
        return false
    end

    local translation = Vector3.new(position.x, height + (riches_entry.height_offset or 0), position.z)
    add_model(group_at(translation, riches_entry.yaw or 0, riches_entry.scale or 1), parts, riches_entry.draw_options)
    return true
end

local function moved_far(from, to)
    if not from then
        return true
    end
    local dx, dy, dz = to.x - from.x, to.y - from.y, to.z - from.z
    return dx * dx + dy * dy + dz * dz > resort_distance * resort_distance
end

-- The camera in the group's own space: moved by the translation, turned back by
-- the yaw and shrunk by the scale, the same way the converter's own draw does it.
local function viewer_in_group(group, camera)
    local dx, dy, dz = camera.x - group.translation.x, camera.y - group.translation.y, camera.z - group.translation.z
    local radians = math.rad(group.yaw)
    local c, s = math.cos(radians), math.sin(radians)
    local scale = group.scale
    return { x = (c * dx - s * dz) / scale, y = dy / scale, z = (s * dx + c * dz) / scale }
end

-- Puts the group's triangles in far-to-near order when the camera has moved.
local function sort_for_camera(group, camera)
    if not moved_far(group.sorted_for, camera) then
        return
    end
    local viewer = viewer_in_group(group, camera)
    group.pieces = group.pieces or triangle_order.find_pieces(group.parts)
    group.drawn_parts = triangle_order.parts_far_to_near(group.parts, viewer, max_triangles_per_draw, front_facing, group.pieces)
    group.sorted_for = { x = camera.x, y = camera.y, z = camera.z }
end

local function squared_distance(from, to)
    local dx, dy, dz = to.x - from.x, to.y - from.y, to.z - from.z
    return dx * dx + dy * dy + dz * dz
end

local function draw_group(group, camera)
    -- A model drawing itself keeps its view in the model file, so one model in
    -- two spots is sorted again for each spot every frame.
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
            rotation = group.rotation,
            scale = group.scale_vector,
            ignoreDepth = false,
        })
    end
end

-- Draws every group for this frame, the furthest group first so nearer riches
-- cover it. ShapeList.Draw only lasts one frame, but unlike a ShapeInstance it
-- takes new triangles straight away: an instance given new shape data every
-- frame while the camera moved wasn't drawn at all.
local function draw()
    if not in_office or not Camera.IsAvailable() then
        return
    end
    local groups = {}
    for _, group in ipairs(placed) do
        table.insert(groups, group)
    end
    for _, group in pairs(extras) do
        table.insert(groups, group)
    end
    if #groups == 0 then
        return
    end

    local camera = Camera.GetPosition()
    table.sort(groups, function(left, right)
        return squared_distance(left.translation, camera) > squared_distance(right.translation, camera)
    end)
    for _, group in ipairs(groups) do
        draw_group(group, camera)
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

-- Loads the entries for the milestones a death cost has reached.
local function load_milestone(cost)
    loaded = {}
    for _, riches_entry in ipairs(riches_milestones.entries_at(cost)) do
        local parts = load_parts(riches_entry.model)
        if parts then
            table.insert(loaded, { riches_entry = riches_entry, parts = parts })
        end
    end
    shown_milestones = riches_milestones.reached(cost)
end

-- Clears what's drawn and places every loaded entry again.
local function place_all()
    placed = {}
    waiting = {}
    for _, entry in ipairs(loaded) do
        table.insert(waiting, entry)
    end
end

-- Every server tick: on passing a milestone the riches for it are loaded, on
-- entering the office everything is placed again (so the heights are read
-- fresh), and on leaving nothing is drawn any more.
local function check_office()
    local cost = preview_cost or db.get_death_cost()
    local new_milestone = riches_milestones.reached(cost) ~= shown_milestones
    if new_milestone then
        load_milestone(cost)
    end

    local distance = player_tiles_from_desk()
    local now_in_office = distance ~= nil and distance <= office_radius
    if now_in_office and (not in_office or new_milestone) then
        place_all()
    elseif not now_in_office and in_office then
        placed = {}
        waiting = {}
    end
    in_office = now_in_office

    if in_office then
        place_waiting()
    end
end

-- Shows a model at a world position, apart from the milestones, until removed or
-- shown again under the same key. Returns whether the model is there to show.
---@param key string
---@param model string The file name in src/models
---@param translation Vector3
---@param yaw number Degrees
---@param scale number 1 for the model's own size
---@param draw_options table?
---@return boolean
function riches.show_extra(key, model, translation, yaw, scale, draw_options)
    local parts = load_parts(model)
    if not parts then
        extras[key] = nil
        return false
    end
    local group = new_group(translation, yaw, scale)
    add_model(group, parts, draw_options)
    extras[key] = group
    return true
end

---@param key string
function riches.remove_extra(key)
    extras[key] = nil
end

-- Shows the riches for a death cost instead of the one paid, or the paid one
-- again with nil. Takes effect on the next server tick.
---@param cost number?
function riches.preview_cost(cost)
    preview_cost = cost
end

-- How many milestones the shown riches are for (0 before the first).
---@return integer
function riches.shown_milestones()
    return shown_milestones or 0
end

function riches.start()
    shown_milestones = nil
    preview_cost = nil

    Event.ServerLogic.Subscribe(subscription_name, check_office)
    Event.Draw.Subscribe(subscription_name, draw)
end

function riches.stop()
    Event.ServerLogic.Unsubscribe(subscription_name)
    Event.Draw.Unsubscribe(subscription_name)
    placed = {}
    extras = {}
    waiting = {}
    loaded = {}
    shown_milestones = nil
    preview_cost = nil
    in_office = false
end

return riches
