-- What Death's office holds at each milestone of the death cost paid. Every spot
-- fills up over time: it appears at its first stage and swaps to its later stages
-- (bigger piles, dearer models) as the cost grows, up to the full office at 1b.
local riches_milestones = {}

local k, m, b = 1e3, 1e6, 1e9

-- The death costs, in gp, where the office changes.
riches_milestones.milestones = {
    1 * k, 5 * k, 10 * k, 25 * k, 50 * k, 100 * k, 250 * k, 500 * k,
    1 * m, 2.5 * m, 5 * m, 7.5 * m, 10 * m, 15 * m, 25 * m, 35 * m, 50 * m, 75 * m,
    100 * m, 150 * m, 250 * m, 350 * m, 500 * m, 750 * m, 1 * b,
}

-- A spot in Death's office (level 0, map square 6, 10). Tile numbers can have
-- fractions: a whole number is the middle of that tile, and 29.5 is the border
-- between tiles 29 and 30.
local function at(x, z)
    return { level = 0, square_x = 6, square_z = 10, x = x, z = z }
end

-- Each spot has a place and a list of stages. A stage starts at a milestone
-- (from) and sets the model, and can also set any other entry field (scale,
-- height, height_offset, yaw), which then holds for the later stages too.
--   height         how high above the ground, in fine units (512 per tile);
--                  without it the model stands on the surface there (the desk)
--   height_offset  moves a model standing on a surface up (or down when negative)
--   yaw            how far the model is turned, in degrees
--   scale          how much larger the model is drawn (1.1 is 10% larger)
--   draw_options   go to models that draw themselves (see riches)
riches_milestones.spots = {
    -- On Death's desk
    { spot = at(29.6, 38), stages = {
        { from = 250 * k, model = "santa_hat" },
        { from = 10 * m, model = "green_partyhat", height_offset = -20 },
        { from = 100 * m, model = "red_partyhat" },
    } },
    { spot = at(30.5, 38.08), yaw = 45, height = 1182, stages = {
        { from = 75 * m, model = "hazelmeres_signet_ring" },
    } },

    -- On Death's head
    { spot = at(29.99, 40.02), scale = 1.25, height = 830, stages = {
        { from = 50 * m, model = "purple_partyhat" },
        { from = 250 * m, model = "yellow_partyhat" },
        { from = 1 * b, model = "blue_partyhat" },
    } },

    -- Left of Death's chair: coin piles that gather one by one and grow, gems, a
    -- mask, a big pile and a platebody
    { spot = at(26.34, 41.01), yaw = 315, height = 3, stages = {
        { from = 1 * k, model = "coins_2" },
        { from = 50 * k, model = "coins_100" },
        { from = 500 * k, model = "coin_stack" },
    } },
    { spot = at(26.24, 41.3), yaw = 315, height = 3, stages = {
        { from = 10 * k, model = "coins_4" },
        { from = 250 * k, model = "coins_250" },
        { from = 2.5 * m, model = "coin_stack" },
    } },
    { spot = at(27.03, 41.54), yaw = 315, height = 3, stages = {
        { from = 50 * k, model = "coins_25" },
        { from = 1 * m, model = "coins_1000" },
        { from = 10 * m, model = "coin_stack" },
    } },
    { spot = at(26.67, 41.32), yaw = 315, height = 0, stages = {
        { from = 250 * k, model = "coins_100" },
        { from = 5 * m, model = "coin_stack" },
    } },
    { spot = at(26.7, 41.5), yaw = 315, height = 0, stages = {
        { from = 1 * m, model = "coins_250" },
        { from = 25 * m, model = "coin_stack" },
    } },
    { spot = at(26.56, 41.57), yaw = 315, height = 0, stages = {
        { from = 5 * m, model = "coins_1000" },
        { from = 50 * m, model = "coin_stack" },
    } },
    { spot = at(26.85, 41.87), yaw = 315, height = 0, stages = {
        { from = 25 * m, model = "coin_stack" },
    } },
    { spot = at(26.27, 40.75), yaw = 270, height = 0, stages = {
        { from = 10 * k, model = "emerald" },
        { from = 250 * k, model = "ruby" },
        { from = 2.5 * m, model = "diamond" },
    } },
    { spot = at(27.22, 41.32), yaw = 270, height = 0, stages = {
        { from = 50 * k, model = "emerald" },
        { from = 5 * m, model = "ruby" },
    } },
    { spot = at(25.92, 40.79), yaw = 45, height = 195, stages = {
        { from = 7.5 * m, model = "red_halloween_mask" },
        { from = 500 * m, model = "blue_halloween_mask" },
    } },
    { spot = at(28.24, 40.8), height = 0, stages = {
        { from = 2.5 * m, model = "coin_stack" },
        { from = 25 * m, scale = 2 },
        { from = 250 * m, scale = 2.8 },
    } },
    { spot = at(28.23, 41.87), yaw = 315, height = 0, stages = {
        { from = 250 * m, model = "third_age_platebody" },
    } },

    -- Right side of the room: gold bars with a mask on top, a partyhat, a gem and
    -- a cracker on the shelves, a hatchet and coins
    { spot = at(42.2, 33.71), yaw = 180, height = 0, stages = {
        { from = 1 * m, model = "gold_bar" },
        { from = 10 * m, model = "bank_gold_bars" },
    } },
    { spot = at(42.22, 33.6), yaw = 180, height = 176, stages = {
        { from = 75 * m, model = "green_halloween_mask" },
    } },
    { spot = at(38.46, 30.97), yaw = 90, height = 448, stages = {
        { from = 25 * m, model = "white_partyhat" },
        { from = 500 * m, model = "blue_partyhat" },
    } },
    { spot = at(37.85, 30.97), yaw = 90, height = 448, stages = {
        { from = 2.5 * m, model = "sapphire" },
        { from = 25 * m, model = "diamond" },
        { from = 250 * m, model = "onyx" },
    } },
    { spot = at(39.19, 30.83), height = 736, stages = {
        { from = 150 * m, model = "christmas_cracker" },
    } },
    { spot = at(42.05, 32.85), height = 0, stages = {
        { from = 7.5 * m, model = "hero_hatchet" },
    } },
    { spot = at(39.19, 36.56), height = 0, stages = {
        { from = 25 * k, model = "coins_25" },
        { from = 250 * k, model = "coins_1000" },
        { from = 2.5 * m, model = "coin_stack" },
    } },

    -- Left front
    { spot = at(22.51, 30.91), yaw = 90, height = 736, stages = {
        { from = 500 * k, model = "explorer_hat" },
    } },
    { spot = at(24.22, 36.9), yaw = 45, height = 48, stages = {
        { from = 10 * k, model = "gold_bar" },
    } },
    { spot = at(24.39, 37.28), height = 0, stages = {
        { from = 250 * k, model = "emerald" },
        { from = 15 * m, model = "diamond" },
        { from = 50 * m, model = "dragonstone" },
    } },
    { spot = at(20.87, 30.83), height = 448, stages = {
        { from = 35 * m, model = "pumpkin" },
    } },
    { spot = at(23.45, 31.77), yaw = 315, height = 0, stages = {
        { from = 750 * m, model = "third_age_range_legs" },
    } },

    -- Around the desk: a jug on the desk's side, the first coin in front of it,
    -- an egg, gems and the crown on the floor
    { spot = at(30.91, 38.5), yaw = 45, height = 554, stages = {
        { from = 150 * m, model = "half_full_wine_jug" },
    } },
    { spot = at(29.21, 37.06), height = 0, stages = {
        { from = 1 * k, model = "coins_1" },
        { from = 10 * k, model = "coins_5" },
        { from = 25 * k, model = "coins_25" },
        { from = 50 * k, model = "coins_100" },
        { from = 100 * k, model = "coins_250" },
        { from = 250 * k, model = "coins_1000" },
        { from = 1 * m, model = "coin_stack" },
    } },
    { spot = at(27.72, 36.96), yaw = 45, height = 0, stages = {
        { from = 50 * k, model = "easter_egg" },
    } },
    { spot = at(26.89, 37.4), height = 0, stages = {
        { from = 25 * k, model = "sapphire" },
        { from = 1 * m, model = "ruby" },
        { from = 25 * m, model = "dragonstone" },
        { from = 500 * m, model = "onyx" },
    } },
    { spot = at(32.69, 36.88), yaw = 45, height = 0, stages = {
        { from = 100 * k, model = "sapphire" },
        { from = 2.5 * m, model = "ruby" },
        { from = 100 * m, model = "diamond" },
    } },
    { spot = at(33.16, 37.91), yaw = 45, height = 0, stages = {
        { from = 5 * k, model = "sapphire" },
        { from = 500 * k, model = "emerald" },
    } },
    { spot = at(31.22, 36.94), yaw = 315, height = 19, stages = {
        { from = 1 * b, model = "royal_crown" },
    } },

    -- Right of Death's chair
    { spot = at(34.32, 40.42), yaw = 45, height = 0, stages = {
        { from = 15 * m, model = "hero_mattock" },
    } },
    { spot = at(32.61, 41.5), yaw = 45, height = -12, stages = {
        { from = 350 * m, model = "scythe" },
    } },
    { spot = at(33.19, 41.68), height = 116, stages = {
        { from = 10 * m, model = "santa_hat" },
    } },
    { spot = at(31.99, 42.01), height = 0, stages = {
        { from = 50 * k, model = "coins_5" },
        { from = 500 * k, model = "coins_1000" },
        { from = 5 * m, model = "coin_stack" },
    } },
    { spot = at(31.5, 40.96), yaw = 315, height = 0, stages = {
        { from = 5 * m, model = "coin_stack" },
        { from = 50 * m, scale = 2 },
        { from = 250 * m, scale = 2.8 },
    } },

    -- Behind Death's chair: the pile that grows the most
    { spot = at(29.4, 42.2), height = -16, stages = {
        { from = 10 * m, model = "coin_stack", scale = 1.5 },
        { from = 100 * m, scale = 3 },
        { from = 500 * m, scale = 4.5 },
        { from = 750 * m, scale = 5 },
        { from = 1 * b, scale = 5.5 },
    } },

    -- Far left of the room: gold, coins and the mage robes
    { spot = at(17.83, 35.26), height = 0, stages = {
        { from = 5 * m, model = "gold_bar" },
        { from = 50 * m, model = "bank_gold_bars" },
    } },
    { spot = at(17.92, 32.83), height = 0, stages = {
        { from = 35 * m, model = "gold_bar" },
        { from = 350 * m, model = "bank_gold_bars" },
    } },
    { spot = at(18.42, 34.58), height = 0, stages = {
        { from = 500 * k, model = "coins_250" },
        { from = 5 * m, model = "coin_stack" },
    } },
    { spot = at(20.55, 36.36), height = 0, stages = {
        { from = 100 * m, model = "third_age_mage_top" },
    } },
    { spot = at(18.47, 36.01), yaw = 270, height = 0, stages = {
        { from = 1 * b, model = "third_age_mage_legs" },
    } },
}

-- How many milestones the cost has reached (0 below the first).
---@param cost number
---@return integer
function riches_milestones.reached(cost)
    local count = 0
    for index, milestone in ipairs(riches_milestones.milestones) do
        if cost >= milestone then
            count = index
        end
    end
    return count
end

local stage_fields = { "model", "scale", "height", "height_offset", "yaw", "draw_options" }

-- The riches entry for a spot at a cost, or nil before its first stage.
local function entry_at(spot, cost)
    local entry
    for _, stage in ipairs(spot.stages) do
        if cost < stage.from then
            break
        end
        entry = entry or {
            spot = spot.spot,
            scale = spot.scale,
            height = spot.height,
            height_offset = spot.height_offset,
            yaw = spot.yaw,
            draw_options = spot.draw_options,
        }
        for _, field in ipairs(stage_fields) do
            if stage[field] ~= nil then
                entry[field] = stage[field]
            end
        end
    end
    return entry
end

-- What the office holds at a death cost: an entry per spot reached so far, each
-- with the model, spot, height, yaw and scale to draw.
---@param cost number
---@return table[]
function riches_milestones.entries_at(cost)
    local entries = {}
    for _, spot in ipairs(riches_milestones.spots) do
        local entry = entry_at(spot, cost)
        if entry then
            table.insert(entries, entry)
        end
    end
    return entries
end

return riches_milestones
