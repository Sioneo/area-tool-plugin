local inTool = false
local Building = require("../modules/drafts/building.lua")
local Log = require("../modules/log.lua")
local Locales = require("../locales.lua")

function script:tap(x, y, _, _)
    if not inTool then return end
    local stats = Building.getStats(x, y)
    if not stats then
        Log.warn("Got an invalid building statistic", Log.sources.BUILDING_DROPPER)
        return
    end

    local root = GUI.getRoot()
    local text = ""
    for key, value in pairs(stats) do
        text = text .. (tostring(key) .. ": " .. tostring(value) .. "\n")
    end
    GUI.createDialog {
        h = root:getClientHeight() - 40,
        w = root:getClientWidth() / 2,
        title = Locales.getString("building.dropper.dialog.title"),
        text = text,
        actions = {
            {
                icon = Icon.OK,
                text = Locales.getString("universe.label.ok")
            }
        }
    }
end

function script:event(_, _, _, event)
    if event == Script.EVENT_TOOL_ENTER then
        inTool = true
    elseif event == Script.EVENT_TOOL_LEAVE then
        inTool = false
    end
end
