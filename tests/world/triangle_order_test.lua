local triangle_order = require("src/world/triangle_order")
local assert_helpers = require("tests/helpers/assert")

local function point(x, y, z)
    return { x = x, y = y, z = z }
end

-- Two triangles facing each other: one at z = 0, one at z = 10.
local positions = {
    point(0, 0, 0), point(1, 0, 0), point(0, 1, 0),
    point(0, 0, 10), point(1, 0, 10), point(0, 1, 10),
}
local near_first = { 0, 1, 2, 3, 4, 5 }

local function assert_list(actual, expected)
    assert_helpers.equal(#actual, #expected)
    for i = 1, #expected do
        assert_helpers.equal(actual[i], expected[i])
    end
end

local tests = {}

function tests.draws_the_far_triangle_first()
    local sorted = triangle_order.far_to_near(positions, near_first, point(0, 0, -5))

    assert_list(sorted, { 3, 4, 5, 0, 1, 2 })
end

function tests.follows_the_viewer_to_the_other_side()
    local sorted = triangle_order.far_to_near(positions, near_first, point(0, 0, 20))

    assert_list(sorted, { 0, 1, 2, 3, 4, 5 })
end

function tests.keeps_each_triangle_wound_as_it_was()
    local tris = { 2, 0, 1, 5, 3, 4 }

    local sorted = triangle_order.far_to_near(positions, tris, point(0, 0, -5))

    assert_list(sorted, { 5, 3, 4, 2, 0, 1 })
end

function tests.leaves_the_given_list_alone()
    local tris = { 0, 1, 2, 3, 4, 5 }

    triangle_order.far_to_near(positions, tris, point(0, 0, -5))

    assert_list(tris, { 0, 1, 2, 3, 4, 5 })
end

function tests.returns_nothing_for_no_triangles()
    assert_list(triangle_order.far_to_near(positions, {}, point(0, 0, 0)), {})
end

-- One triangle per part, with its z given, so a part's place in the order shows
-- where it is.
local function part_at(z, colour)
    return {
        shapePositions = { point(0, 0, z), point(1, 0, z), point(0, 1, z) },
        shapeRGBA = { colour, colour, colour },
        shapeTris = { 0, 1, 2 },
    }
end

-- The z of each drawn triangle, in drawing order, over all the new parts.
local function drawn_z(new_parts)
    local zs = {}
    for _, part in ipairs(new_parts) do
        for first = 1, #part.shapeTris, 3 do
            table.insert(zs, part.shapePositions[part.shapeTris[first] + 1].z)
        end
    end
    return zs
end

function tests.orders_triangles_across_parts()
    local parts = { part_at(0, 1), part_at(20, 2), part_at(10, 3) }

    local new_parts = triangle_order.parts_far_to_near(parts, point(0, 0, -5), 128)

    assert_list(drawn_z(new_parts), { 20, 10, 0 })
end

function tests.mixes_parts_of_different_models()
    -- A far triangle at the end of one part, a near one at the start of another:
    -- the far one has to be drawn first either way.
    local plinth = {
        shapePositions = { point(0, 0, 0), point(1, 0, 0), point(0, 1, 0), point(0, 0, 30), point(1, 0, 30), point(0, 1, 30) },
        shapeRGBA = { 1, 1, 1, 2, 2, 2 },
        shapeTris = { 0, 1, 2, 3, 4, 5 },
    }
    local pile = part_at(15, 3)

    local new_parts = triangle_order.parts_far_to_near({ plinth, pile }, point(0, 0, -5), 128)

    assert_list(drawn_z(new_parts), { 30, 15, 0 })
end

function tests.cuts_the_order_into_parts_of_at_most_max_triangles()
    local parts = {}
    for z = 1, 5 do
        table.insert(parts, part_at(z, z))
    end

    local new_parts = triangle_order.parts_far_to_near(parts, point(0, 0, -5), 2)

    assert_helpers.equal(#new_parts, 3)
    assert_helpers.equal(#new_parts[1].shapeTris, 6)
    assert_helpers.equal(#new_parts[2].shapeTris, 6)
    assert_helpers.equal(#new_parts[3].shapeTris, 3)
    assert_list(drawn_z(new_parts), { 5, 4, 3, 2, 1 })
end

function tests.gives_each_new_part_only_its_own_positions_and_colours()
    local new_parts = triangle_order.parts_far_to_near({ part_at(0, 7), part_at(10, 8) }, point(0, 0, -5), 1)

    for index, colour in ipairs({ 8, 7 }) do
        local part = new_parts[index]
        assert_helpers.equal(#part.shapePositions, 3)
        assert_list(part.shapeRGBA, { colour, colour, colour })
        assert_list(part.shapeTris, { 0, 1, 2 })
    end
end

function tests.shares_positions_between_triangles_of_the_same_old_part()
    -- Two triangles sharing an edge (positions 1 and 2) end up in one new part
    -- with 4 positions, not 6.
    local quad = {
        shapePositions = { point(0, 0, 0), point(1, 0, 0), point(0, 1, 0), point(1, 1, 1) },
        shapeRGBA = { 1, 2, 3, 4 },
        shapeTris = { 0, 1, 2, 1, 3, 2 },
    }

    local new_parts = triangle_order.parts_far_to_near({ quad }, point(0, 0, -5), 128)

    assert_helpers.equal(#new_parts, 1)
    assert_helpers.equal(#new_parts[1].shapePositions, 4)
    assert_helpers.equal(#new_parts[1].shapeRGBA, 4)
end

function tests.colours_white_where_a_part_has_none()
    local part = part_at(0, 5)
    part.shapeRGBA = {}

    local new_parts = triangle_order.parts_far_to_near({ part }, point(0, 0, -5), 128)

    assert_list(new_parts[1].shapeRGBA, { 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF })
end

function tests.returns_no_parts_for_no_triangles()
    assert_helpers.equal(#triangle_order.parts_far_to_near({}, point(0, 0, 0), 128), 0)
end

return tests
