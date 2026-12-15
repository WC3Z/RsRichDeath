local riches_milestones = require("src/world/riches_milestones")
local assert_helpers = require("tests/helpers/assert")

local milestones = riches_milestones.milestones

local gems = { sapphire = true, emerald = true, ruby = true, diamond = true, dragonstone = true, onyx = true }
local hats = {
    red_partyhat = true, yellow_partyhat = true, blue_partyhat = true, green_partyhat = true,
    purple_partyhat = true, white_partyhat = true, santa_hat = true,
    red_halloween_mask = true, green_halloween_mask = true, blue_halloween_mask = true,
}

local function is_milestone(cost)
    for _, milestone in ipairs(milestones) do
        if milestone == cost then
            return true
        end
    end
    return false
end

-- The models shown at a cost, as "model@x,z scale" so changes in size count too.
local function layout_at(cost)
    local layout = {}
    for _, entry in ipairs(riches_milestones.entries_at(cost)) do
        table.insert(layout, string.format("%s@%s,%s %s", entry.model, entry.spot.x, entry.spot.z, entry.scale or 1))
    end
    table.sort(layout)
    return table.concat(layout, ";")
end

local tests = {}

function tests.reached_is_0_below_the_first_milestone()
    assert_helpers.equal(riches_milestones.reached(999), 0)
end

function tests.reached_counts_the_milestones_at_or_below_the_cost()
    assert_helpers.equal(riches_milestones.reached(1000), 1)
    assert_helpers.equal(riches_milestones.reached(30000), 4)
    assert_helpers.equal(riches_milestones.reached(5e9), #milestones)
end

function tests.milestones_go_up()
    for index = 2, #milestones do
        if milestones[index] <= milestones[index - 1] then
            error("milestone " .. index .. " isn't above the one before")
        end
    end
end

function tests.nothing_is_shown_before_the_first_milestone()
    assert_helpers.equal(#riches_milestones.entries_at(999), 0)
end

function tests.every_spot_is_shown_at_the_last_milestone()
    assert_helpers.equal(#riches_milestones.entries_at(milestones[#milestones]), #riches_milestones.spots)
end

function tests.every_stage_starts_at_a_milestone_after_the_one_before()
    for index, spot in ipairs(riches_milestones.spots) do
        local previous = 0
        for _, stage in ipairs(spot.stages) do
            if not is_milestone(stage.from) then
                error("spot " .. index .. " has a stage from " .. stage.from .. ", which isn't a milestone")
            end
            if stage.from <= previous then
                error("spot " .. index .. " has stages out of order")
            end
            previous = stage.from
        end
    end
end

function tests.every_spot_starts_with_a_model()
    for index, spot in ipairs(riches_milestones.spots) do
        if not spot.stages[1].model then
            error("spot " .. index .. "'s first stage has no model")
        end
    end
end

function tests.every_model_is_in_src_models()
    for _, spot in ipairs(riches_milestones.spots) do
        for _, stage in ipairs(spot.stages) do
            if stage.model then
                local file = io.open("src/models/" .. stage.model .. ".lua")
                if not file then
                    error("no src/models/" .. stage.model .. ".lua")
                end
                file:close()
            end
        end
    end
end

function tests.a_later_stage_keeps_the_fields_it_does_not_set()
    local entries = riches_milestones.entries_at(milestones[#milestones])
    for _, entry in ipairs(entries) do
        if entry.model == "red_partyhat" then
            assert_helpers.equal(entry.height_offset, -20)
            return
        end
    end
    error("no red partyhat at the last milestone")
end

function tests.a_stage_only_changing_the_scale_keeps_the_model()
    local entries = riches_milestones.entries_at(milestones[#milestones])
    for _, entry in ipairs(entries) do
        if entry.scale == 5.5 then
            assert_helpers.equal(entry.model, "coin_stack")
            return
        end
    end
    error("no pile at scale 5.5 at the last milestone")
end

function tests.every_milestone_changes_the_office()
    local before = layout_at(0)
    for _, milestone in ipairs(milestones) do
        local now = layout_at(milestone)
        if now == before then
            error("nothing changes at " .. milestone .. " gp")
        end
        before = now
    end
end

-- With two or more of a kind shown, they're never all the same model.
local function check_variety(kind, name)
    for _, milestone in ipairs(milestones) do
        local shown, different = 0, {}
        local count_different = 0
        for _, entry in ipairs(riches_milestones.entries_at(milestone)) do
            if kind[entry.model] then
                shown = shown + 1
                if not different[entry.model] then
                    different[entry.model] = true
                    count_different = count_different + 1
                end
            end
        end
        if shown >= 2 and count_different < 2 then
            error("all " .. name .. " are the same at " .. milestone .. " gp")
        end
    end
end

function tests.the_gems_shown_are_never_all_the_same()
    check_variety(gems, "gems")
end

function tests.the_hats_shown_are_never_all_the_same()
    check_variety(hats, "hats")
end

return tests
