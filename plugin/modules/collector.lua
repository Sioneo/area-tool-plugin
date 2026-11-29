local _M = {}
local Locales = require("./locales.lua")
local Log = require("./modules/log.lua")
local Building = require("./modules/drafts/building.lua")

--[[ 收集选区内草稿数据的函数，接受 coordinates = <table> 存储有选区坐标的表 (传入完整带有 head 和 body 的表)
opts: 决定要被收集的草稿的类型，收集数据的程度等
opts = {
    buildings = <boolean>
}
]]
function _M.collectDrafts(coordinates, opts)
    if not coordinates then
        Log.warn("Received an invalid coordinates table", Log.sources.COLLECTOR)
        return
    end

    local drafts = { -- 格式 id@x.y = {}
        head = {     -- 一些元数据(选区坐标版本等)
            version = coordinates.head.version,
            totalTiles = #coordinates.body,
            tileHasBuildingCount = 0, --有建筑覆盖的格子数量
            totalBuildings = 0,
            totalPowerConsumed = 0,       -- 区域内总计耗电
            totalPowerGenerated = 0,  -- 区域内总计产电
            totalWaterConsumed = 0,       -- 区域内总计耗水
            totalWaterGenerated = 0,  -- 区域内总计产水
            totalPrice = 0,           -- 区域内总计建造价格
            buildingTypes = {         --区域内不同类型建筑的总数
                residential = {
                    ["1"] = 0,
                    ["2"] = 0,
                    ["3"] = 0
                },
                commercial = {
                    ["1"] = 0,
                    ["2"] = 0,
                    ["3"] = 0
                },
                industrial = {
                    ["1"] = 0,
                    ["2"] = 0,
                    ["3"] = 0
                },
                others = 0
            }
        },
        body = { buildings = {} }
    }

    local originX, originY = coordinates.head.origin.x, coordinates.head.origin.y
    local counter = 0
    for i = 1, #coordinates.body do
        local x, y = coordinates.body[i].x + originX, coordinates.body[i].y + originY
        Log.info(string.format("Processing tile (%s, %s)", tostring(x), tostring(y)), Log.sources.COLLECTOR)

        -- 建筑
        if Tile.isBuilding(x, y) and opts.buildings then
            Log.info("Is a building", Log.sources.COLLECTOR)
            local stats = Building.getStats(x, y)
            drafts.head.tileHasBuildingCount = drafts.head.tileHasBuildingCount + 1
            if stats then
                local key = stats.id .. "@" .. tostring(stats.x) .. "." .. tostring(stats.y)
                if not drafts.body.buildings[key] then
                    drafts.body.buildings[key] = stats
                    counter = counter + 1
                    Log.info(string.format("Draft %s added", key), Log.sources.COLLECTOR)

                    -- 收集建筑信息加入到元数据中
                    drafts.head.totalBuildings = drafts.head.totalBuildings + 1
                    if stats.power > 0 then
                        drafts.head.totalPowerGenerated = drafts.head.totalPowerGenerated + stats.power
                    else
                        drafts.head.totalPowerConsumed = drafts.head.totalPowerConsumed - stats.power -- 负负得正
                    end
                    if stats.water > 0 then
                        drafts.head.totalWaterGenerated = drafts.head.totalWaterGenerated + stats.water
                    else
                        drafts.head.totalWaterConsumed = drafts.head.totalWaterConsumed - stats.water -- 负负得正
                    end
                    drafts.head.totalPrice = drafts.head.totalPrice + stats.price -- 价格
                    
                    -- 判断建筑类型
                    if stats.isRCI and stats.level > 0 then
                        drafts.head.buildingTypes[stats.type][tostring(stats.level)] = drafts.head.buildingTypes[stats.type][tostring(stats.level)] + 1
                    else
                        drafts.head.buildingTypes.others = drafts.head.buildingTypes.others + 1-- 暂时先归类为其他
                    end
                else
                    Log.info(string.format("Draft %s already collected", key), Log.sources.COLLECTOR)
                end
            end
        end
    end
    Log.info(string.format("Collected %s building draft(s)", counter), Log.sources.COLLECTOR)
    -- Log.info(Runtime.toJson(drafts), Log.sources.COLLECTOR)

    return drafts, counter
end

return _M
