local _M = {}
local Log = require("./modules/log.lua")
local Building = require("./modules/drafts/building.lua")
local Tree = require("./modules/drafts/tree.lua")
local Conduit = require("/modules/drafts/conduit.lua")
local Fence = require("/modules/drafts/fence.lua")
local Road = require("/modules/drafts/road.lua")
local Zone = require("/modules/drafts/zone.lua")

local ROAD_LEVELS = { -2, -1, 0, 1, 2, 3, 4, 5, 6 } -- 收集地下隧道到常见高架层级

--[[ 收集选区内草稿数据的函数，接受 coordinates = <table> 存储有选区坐标的表 (传入完整带有 head 和 body 的表)
opts: 决定要被收集的草稿的类型，收集数据的程度等
opts = {
    buildings = <boolean>,
    trees = <boolean>,
    wires = <boolean>,
    pipe = <boolean>,
    roads = <boolean>,
    roadDecos = <boolean>,
    zones = <boolean>,
    fences = <boolean>,
    grounds = <boolean>
}
]]
function _M.collectDrafts(coordinates, opts)
    if not coordinates then
        Log.warn("Received an invalid coordinates table", Log.sources.COLLECTOR)
        return
    end

    -- 保留原有 opts 开关控制（由调用方传入 roads / roadDecos）

    local drafts = { -- 格式 id@x.y = {}
        head = {     -- 一些元数据(选区坐标版本等)
            version = coordinates.head.version,
            totalTiles = #coordinates.body,
            tileHasBuildingCount = 0, --有建筑覆盖的格子数量
            totalBuildings = 0,
            totalTrees = 0,
            totalPowerConsumed = 0,  -- 区域内总计耗电
            totalPowerGenerated = 0, -- 区域内总计产电
            totalWaterConsumed = 0,  -- 区域内总计耗水
            totalWaterGenerated = 0, -- 区域内总计产水
            totalPrice = 0,          -- 区域内总计建造价格
            totalPipes = 0,
            totalWires = 0,
            buildingTypes = { --区域内不同类型建筑的总数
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
        body = {
            buildings = {},
            trees = {},
            pipes = {},
            wires = {},
            roads = {},
            roadDecos = {},
            zones = {},
            fences = {}
        }
    }

    local originX, originY = coordinates.head.origin.x, coordinates.head.origin.y
    local counter = { buildings = 0, trees = 0, pipes = 0, wires = 0, roads = 0, roadDecos = 0, zones = 0, fences = 0, grounds = 0, total = 0 }
    local function count(key)
        if counter[key] then
            counter[key] = counter[key] + 1
            counter.total = counter.total + 1
        end
    end
    for i = 1, #coordinates.body do
        local x, y = coordinates.body[i].x + originX, coordinates.body[i].y + originY
        -- Log.info(string.format("Processing tile (%s, %s)", tostring(x), tostring(y)), Log.sources.COLLECTOR)

        -- 区域
        if opts.zones then
            local zone, _ = Zone.get(x, y, { relativeOrigin = { x = originX, y = originY } })
            
            if not zone then
                goto skip -- 跳过，因为游戏没有提供判断一个格子是否有区域的接口，因此返回值为假属于正常情况
            end

            local key = zone.id .. "@" .. tostring(zone.x) .. "." .. tostring(zone.y)

            if not drafts.body.zones[key] then
                drafts.body.zones[key] = zone
                count("zones")
            end
        end

        ::skip::
        -- 建筑
        if Tile.isBuilding(x, y) and opts.buildings then
            -- Log.info("Is a building", Log.sources.COLLECTOR)
            local stats, getInfo = Building.get(x, y, { relativeOrigin = { x = originX, y = originY } })

            if not stats then
                Log.warn(string.format("Failed to collect a building at (%s, %s), info: %s", x, y, getInfo),
                    Log.sources.COLLECTOR)
            else
                local key = stats.id .. "@" .. tostring(stats.x) .. "." .. tostring(stats.y)
                drafts.head.tileHasBuildingCount = drafts.head.tileHasBuildingCount + 1

                if not drafts.body.buildings[key] then
                    drafts.body.buildings[key] = stats
                    count("buildings")
                    -- Log.info(string.format("Draft(Building) %s is added", key), Log.sources.COLLECTOR)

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
                    drafts.head.totalPrice = drafts.head.totalPrice + stats.price                     -- 价格

                    -- 判断建筑类型
                    if stats.isRCI and stats.level > 0 then
                        drafts.head.buildingTypes[stats.type][tostring(stats.level)] = drafts.head.buildingTypes
                            [stats.type]
                            [tostring(stats.level)] + 1
                    else
                        drafts.head.buildingTypes.others = drafts.head.buildingTypes.others + 1 -- 暂时先归类为其他
                    end
                else
                    -- Log.info(string.format("Draft(Building) %s is already collected", key), Log.sources.COLLECTOR)
                end
            end
        end

        -- 树
        if Tile.isTree(x, y) and opts.trees then
            -- Log.info("Is a tree", Log.sources.COLLECTOR)
            local stats, getInfo = Tree.get(x, y, { relativeOrigin = { x = originX, y = originY } })

            if not stats then
                Log.warn(string.format("Failed to collect a tree at (%s, %s), info: %s", x, y, getInfo),
                    Log.sources.COLLECTOR)
            else
                local key = stats.id .. "@" .. tostring(x) .. "." .. tostring(y)
                if not drafts.body.trees[key] then
                    drafts.body.trees[key] = stats
                    drafts.head.totalTrees = drafts.head.totalTrees + 1
                    count("trees")
                    -- Log.info(string.format("Draft(Tree) %s is added", key), Log.sources.COLLECTOR)
                else
                    -- Log.info(string.format("Draft(Tree) %s is already collected", key), Log.sources.COLLECTOR)
                end
            end
        end

        -- 电线
        if Tile.isWire(x, y) and opts.wires then
            local stats, getInfo = Conduit.getWire(x, y, { relativeOrigin = { x = originX, y = originY } })

            if not stats then
                Log.warn(string.format("Failed to collect a wire at (%s, %s), info: %s", x, y, getInfo),
                    Log.sources.COLLECTOR)
            else
                for i = 1, #stats do
                    local key = stats[i].id ..
                    "@" .. tostring(x) .. "." .. tostring(y) .. ":" .. tostring(stats[i].level)
                    if not drafts.body.wires[key] then
                        drafts.body.wires[key] = stats[i]
                        drafts.head.totalWires = drafts.head.totalWires + 1
                        count("wires")
                        -- Log.info(string.format("Draft(Wire) %s is added", key), Log.sources.COLLECTOR)
                    else
                        -- Log.info(string.format("Draft(Wire) %s is already collected", key), Log.sources.COLLECTOR)
                    end
                end
            end
        end

        -- 水管
        if Tile.isPipe(x, y) and opts.pipes then
            local stats, getInfo = Conduit.getPipe(x, y, { relativeOrigin = { x = originX, y = originY } })

            if not stats then
                Log.warn(string.format("Failed to collect a pipe at (%s, %s), info: %s", x, y, getInfo),
                    Log.sources.COLLECTOR)
            else
                local key = stats.id .. "@" .. tostring(x) .. "." .. tostring(y)
                if not drafts.body.pipes[key] then
                    drafts.body.pipes[key] = stats
                    drafts.head.totalPipes = drafts.head.totalPipes + 1
                    count("pipes")
                    -- Log.info(string.format("Draft(Pipe) %s is added", key), Log.sources.COLLECTOR)
                else
                    -- Log.info(string.format("Draft(Pipe) %s is already collected", key), Log.sources.COLLECTOR)
                end
            end
        end

        -- 栅栏
        if opts.fences then
            local stats, getInfo = Fence.get(x, y, { relativeOrigin = { x = originX, y = originY } })

            if not stats then
                Log.warn(string.format("Failed to collect fences at (%s, %s), info: %s", x, y, getInfo),
                    Log.sources.COLLECTOR)
            else
                if #stats > 0 then
                    for i = 1, #stats do
                        local key = stats[i].id .. "@" .. tostring(x) .. "." .. tostring(y) .. ":" .. tostring(i)
                        if not drafts.body.fences[key] then
                            drafts.body.fences[key] = stats[i]
                            count("fences") -- 实际上这个计数不准确，因为有些栅栏会被重复计算，因此数值仅供调试使用
                            -- Log.info(string.format("Draft(Fence) %s is added", key), Log.sources.COLLECTOR)
                        else
                            -- Log.info(string.format("Draft(Fence) %s is already collected", key), Log.sources.COLLECTOR)
                        end
                    end
                end
            end
        end

        -- 道路
        if Tile.hasRoad(x, y) and opts.roads then
            local stats, getInfo = Road.getRoad(x, y,
                { relativeOrigin = { x = originX, y = originY }, levels = ROAD_LEVELS })

            if not stats then
                Log.warn(string.format("Failed to collect roads at (%s, %s), info: %s", x, y, getInfo),
                    Log.sources.COLLECTOR)
            else
                if #stats > 0 then
                    for i = 1, #stats do
                        -- 由于同一坐标同一层上不可能有 2 个道路，因此键名不使用 id 进行区分
                        local key = "road@" .. tostring(x) .. "." .. tostring(y) .. ":" .. tostring(stats[i].level)
                        if not drafts.body.roads[key] then
                            drafts.body.roads[key] = stats[i]
                            count("roads")
                            -- Log.info(string.format("Draft(Road) %s is added", key), Log.sources.COLLECTOR)
                        else
                            -- Log.info(string.format("Draft(Road) %s is already collected", key), Log.sources.COLLECTOR)
                        end
                    end
                end
            end
        end

        -- 道路装饰
        if Tile.hasRoad(x, y) and opts.roadDecos then
            local stats, getInfo = Road.getRoadDeco(x, y,
                { relativeOrigin = { x = originX, y = originY }, levels = ROAD_LEVELS })

            if not stats then
                Log.warn(string.format("Failed to collect roads at (%s, %s), info: %s", x, y, getInfo),
                    Log.sources.COLLECTOR)
            else
                if #stats > 0 then
                    for i = 1, #stats do
                        local key = stats[i].id ..
                            "@" .. tostring(x) .. "." .. tostring(y) ..
                            ":" .. tostring(stats[i].level) ..
                            "#" .. tostring(stats[i].index or i)
                        if not drafts.body.roadDecos[key] then
                            drafts.body.roadDecos[key] = stats[i]
                            count("roadDecos")
                            -- Log.info(string.format("Draft(Road Deco) %s is added", key), Log.sources.COLLECTOR)
                        else
                            -- Log.info(string.format("Draft(Road Deco) %s is already collected", key), Log.sources.COLLECTOR)
                        end
                    end
                end
            end
        end
    end

    local counterText = "Collected drafts: "
    for key, value in pairs(counter) do
        counterText = counterText .. key .. " " .. value .. "; "
    end

    Log.info(counterText, Log.sources.COLLECTOR)
    -- Log.info(Runtime.toJson(drafts.body.roads), Log.sources.COLLECTOR)

    return drafts, counter
end

return _M
