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

-- A triangle in the z = 0 plane, wound counter-clockwise seen from +z.
local function flat_part()
    return {
        shapePositions = { point(0, 0, 0), point(1, 0, 0), point(0, 1, 0) },
        shapeRGBA = { 1, 1, 1 },
        shapeTris = { 0, 1, 2 },
    }
end

local function triangle_count(new_parts)
    local count = 0
    for _, part in ipairs(new_parts) do
        count = count + #part.shapeTris / 3
    end
    return count
end

function tests.keeps_every_triangle_without_a_facing()
    assert_helpers.equal(triangle_count(triangle_order.parts_far_to_near({ flat_part() }, point(0, 0, -5), 128)), 1)
end

function tests.keeps_a_triangle_facing_the_viewer_the_given_way()
    local seen_from_front = triangle_order.parts_far_to_near({ flat_part() }, point(0, 0, 5), 128, 1)
    local seen_from_back = triangle_order.parts_far_to_near({ flat_part() }, point(0, 0, -5), 128, 1)

    assert_helpers.equal(triangle_count(seen_from_front), 1)
    assert_helpers.equal(triangle_count(seen_from_back), 0)
end

function tests.the_other_facing_keeps_the_other_side()
    local seen_from_front = triangle_order.parts_far_to_near({ flat_part() }, point(0, 0, 5), 128, -1)
    local seen_from_back = triangle_order.parts_far_to_near({ flat_part() }, point(0, 0, -5), 128, -1)

    assert_helpers.equal(triangle_count(seen_from_front), 0)
    assert_helpers.equal(triangle_count(seen_from_back), 1)
end

function tests.leaves_out_a_triangle_seen_edge_on()
    assert_helpers.equal(triangle_count(triangle_order.parts_far_to_near({ flat_part() }, point(5, 5, 0), 128, 1)), 0)
end

-- The colour of each drawn triangle's second corner, in drawing order: a way to
-- name triangles in the piece tests.
local function drawn_names(new_parts)
    local names = {}
    for _, part in ipairs(new_parts) do
        for first = 1, #part.shapeTris, 3 do
            table.insert(names, part.shapeRGBA[part.shapeTris[first + 1] + 1])
        end
    end
    return names
end

local function piece_count(pieces)
    return #pieces.middles
end

function tests.finds_separate_triangles_as_separate_pieces()
    local pieces = triangle_order.find_pieces({ part_at(0, 1), part_at(10, 2) })

    assert_helpers.equal(piece_count(pieces), 2)
end

function tests.joins_triangles_sharing_corners_into_one_piece()
    local quad = {
        shapePositions = { point(0, 0, 0), point(1, 0, 0), point(0, 1, 0), point(1, 1, 0) },
        shapeRGBA = { 1, 1, 1, 1 },
        shapeTris = { 0, 1, 2, 1, 3, 2 },
    }

    assert_helpers.equal(piece_count(triangle_order.find_pieces({ quad })), 1)
end

function tests.joins_corners_nudged_apart_by_the_export()
    -- Two triangles whose shared edge is 0.01 apart, like split corners.
    local part = {
        shapePositions = { point(0, 0, 0), point(10, 0, 0), point(0, 10, 0), point(10.01, 0, 0), point(0, 10.01, 0), point(10, 10, 0) },
        shapeRGBA = { 1, 1, 1, 1, 1, 1 },
        shapeTris = { 0, 1, 2, 3, 5, 4 },
    }

    assert_helpers.equal(piece_count(triangle_order.find_pieces({ part })), 1)
end

function tests.joins_a_piece_split_over_parts()
    local first_half = {
        shapePositions = { point(0, 0, 0), point(1, 0, 0), point(0, 1, 0) },
        shapeRGBA = { 1, 1, 1 },
        shapeTris = { 0, 1, 2 },
    }
    local second_half = {
        shapePositions = { point(1, 0, 0), point(1, 1, 0), point(0, 1, 0) },
        shapeRGBA = { 1, 1, 1 },
        shapeTris = { 0, 1, 2 },
    }

    assert_helpers.equal(piece_count(triangle_order.find_pieces({ first_half, second_half })), 1)
end

-- Seen from above (y = 100): a lone triangle A at y = 10, and a piece B of two
-- triangles: B1 lying further away than A, B2 standing up close. Alone, B1 sorts
-- before A; as a piece, B is nearer than A, so all of B comes after A.
local function stacked_scene()
    local a = {
        shapePositions = { point(-1, 10, 0), point(1, 10, 0), point(0, 10, 1) },
        shapeRGBA = { 1, 1, 1 },
        shapeTris = { 0, 1, 2 },
    }
    local b = {
        shapePositions = { point(60, 20, 0), point(61, 20, 0), point(60, 20, 1), point(60, 80, 0), point(61, 80, 0) },
        shapeRGBA = { 2, 3, 3, 4, 4 },
        shapeTris = { 0, 1, 2, 0, 3, 4 },
    }
    return { a, b }
end

function tests.without_pieces_sorts_single_triangles()
    local new_parts = triangle_order.parts_far_to_near(stacked_scene(), point(0, 100, 0), 128)

    -- B1 (named 3), A (1), B2 (4)
    assert_list(drawn_names(new_parts), { 3, 1, 4 })
end

function tests.with_pieces_draws_the_nearer_piece_whole_after_the_further_one()
    local parts = stacked_scene()
    local pieces = triangle_order.find_pieces(parts)

    local new_parts = triangle_order.parts_far_to_near(parts, point(0, 100, 0), 128, nil, pieces)

    -- A, then B1 and B2 in their own order
    assert_list(drawn_names(new_parts), { 1, 3, 4 })
end

return tests
