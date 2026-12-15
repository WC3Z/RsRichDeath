-- Run from the repository root: lua tests/run.lua
package.path = "./?.lua;" .. package.path

local test_files = {
    "tests/database/db_test",
    "tests/database/account_storage_test",
    "tests/tracker/death_cost_listener_test",
    "tests/interface/content_view_test",
    "tests/world/triangle_order_test",
    "tests/world/riches_milestones_test",
    "tests/world/riches_placer_test",
}

-- Test files for local dev tools that aren't in the repo.
local optional_test_files = {
    ["tests/world/riches_placer_test"] = true,
}

local function exists(module_name)
    local file = io.open(module_name .. ".lua")
    if file then
        file:close()
    end
    return file ~= nil
end

local passed, failed = 0, 0
for _, module_name in ipairs(test_files) do
    if optional_test_files[module_name] and not exists(module_name) then
        print("skipped " .. module_name .. " (not here)")
        goto continue
    end
    for test_name, test in pairs(require(module_name)) do
        local ok, err = pcall(test)
        if ok then
            passed = passed + 1
        else
            failed = failed + 1
            print("FAIL " .. module_name .. " > " .. test_name .. "\n    " .. tostring(err))
        end
    end
    ::continue::
end

print(passed .. " passed, " .. failed .. " failed")
if failed > 0 then
    os.exit(1)
end
