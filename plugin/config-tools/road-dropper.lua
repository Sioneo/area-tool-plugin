local inTool = false
local Road = require("../modules/drafts/road.lua")
local Log = require("../modules/log.lua")
local Locales = require("../locales.lua")
local Utils = require("/modules/utils.lua")
local ROAD_LEVELS = { 0, 1, 2, 3, 4, 5, 6 }

function script:tap(x, y, _, _)
    if not inTool then return end

    local drafts = { roads = {}, roadDecos = {}}

    -- 道路
    if Tile.hasRoad(x, y) then
        local stats, getInfo = Road.getRoad(x, y, { levels = ROAD_LEVELS })

        if not stats then
            Log.warn(string.format("Failed to collect roads at (%s, %s), info: %s", x, y, getInfo),
                Log.sources.ROAD_DROPPER)
        else
            if #stats > 0 then
                for i = 1, #stats do
                    local key = stats[i].id ..
                        "@" .. tostring(x) .. "." .. tostring(y) .. ":" .. tostring(stats[i].level)
                    drafts.roads[key] = stats[i]
                end
            end
        end
    end

    -- 道路装饰
    if Tile.hasRoad(x, y) then
        local stats, getInfo = Road.getRoadDeco(x, y, { levels = ROAD_LEVELS })

        if not stats then
            Log.warn(string.format("Failed to collect roads at (%s, %s), info: %s", x, y, getInfo),
                Log.sources.ROAD_DROPPER)
        else
            if #stats > 0 then
                for i = 1, #stats do
                    local key = stats[i].id ..
                        "@" .. tostring(x) .. "." .. tostring(y) .. ":" .. tostring(stats[i].level)
                        drafts.roadDecos[key] = stats[i]
                end
            end
        end
    end


    local root = GUI.getRoot()
    local text = Utils.prettyJson(Runtime.toJson(drafts), 2)
    GUI.createDialog {
        h = root:getClientHeight() - 40,
        w = root:getClientWidth() / 2,
        title = Locales.getString("road.dropper.dialog.title"),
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
