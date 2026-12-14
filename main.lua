ExecuteConsoleCommand("ppr Rich-Death")
ExecuteConsoleCommand("ppe Rich-Death chatAccess")
ExecuteConsoleCommand("ppe Rich-Death trackingAccess")

local account_storage = require("src/database/account_storage")
local content_view = require("src/interface/content_view")
local death_cost_listener = require("src/tracker/death_cost_listener")
local riches_test = require("src/world/riches_test")
-- Dev only: not in the repo or release builds.
local has_riches_placer, riches_placer = pcall(require, "src/world/riches_placer")

account_storage.start()
content_view.start()
death_cost_listener.start()
riches_test.start()
if has_riches_placer then
    riches_placer.start()
end

-- TODO - investrigate ui.Interfaces:GetComponent(id.Component.DEATH__RECLAIM_COST).content

function PluginShutdown()
    if has_riches_placer then
        riches_placer.stop()
    end
    riches_test.stop()
    content_view.stop()
    death_cost_listener.stop()
    account_storage.stop()
end