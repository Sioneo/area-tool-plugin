local _M = {}
local Log = require("/modules/log.lua")
local Locales = require("/locales.lua")
local Utils = require("/modules/utils.lua")
local Global = require("/global.lua")
local ITEM_HEIGHT = Global.get("ITEM_HEIGHT", 30)

local buildOptions = {
    buildings = true,
    trees = true,
    pipes = true,
    wires = true,
    fences = true,
    grounds = true,
    roads = true,
    roadDecos = true,
    zones = true
}
local overrideOptions = {
    buildings = false,
    trees = false,
    pipes = false,
    wires = false,
    fences = false,
    grounds = false,
    roads = false,
    roadDecos = false,
    zones = false
}
local optDialogData = {
    buildings = { text = "universe.label.buildings", icon = Icon.ZONES },
    trees = { text = "universe.label.trees", icon = Icon.TREE },
    pipes = { text = "universe.label.pipes", icon = Icon.WATER },
    wires = { text = "universe.label.wires", icon = Icon.ENERGY },
    fences = { text = "universe.label.fences", icon = Icon.FENCE },
    grounds = { text = "universe.label.grounds", icon = Icon.LAND },
    roads = { text = "universe.label.roads", icon = Icon.ROAD },
    roadDecos = { text = "universe.label.roaddecos", icon = Icon.ROAD_DECORATION },
    zones = { text = "universe.label.zones", icon = Icon.ZONES}
}
-- 建造模块
local function build(x, y, drafts, opts)
    -- Log.info(Runtime.toJson(drafts), Log.sources.DUPLICATOR)
    local isCoordinateValid, checkInfo = Utils.validateCoordinate(x, y)
    if not isCoordinateValid then
        return false, checkInfo
    end

    local counter = { buildings = 0, trees = 0, pipes = 0, wires = 0, roads = 0, roadDecos = 0, zones = 0, fences = 0, grounds = 0, total = 0 }
    local function count(key)
        counter[key] = counter[key] + 1
        counter.total = counter.total + 1
    end

    -- 建造区域
    if opts.zones then
        for _, zone in pairs(drafts.zones) do
            local buildX = x + zone.relativeX
            local buildY = y + zone.relativeY
            if Utils.validateCoordinate(buildX, buildY) and
                (not Tile.getZoneDraft(buildX, buildY) or overrideOptions.zones)
            then
                if Builder.buildZone(
                        Draft.getDraft(zone.id),
                        buildX, buildY
                    )
                then
                    count("zones")
                end
            end
        end
    end

    -- 建造建筑
    if opts.buildings then
        for _, building in pairs(drafts.buildings) do
            local buildX = x + building.relativeX
            local buildY = y + building.relativeY
            if Utils.validateCoordinate(buildX, buildY) and
                (not Tile.isBuilding(buildX, buildY) or overrideOptions.buildings)
            then
                if Builder.buildBuilding(
                        Draft.getDraft(building.id),
                        buildX, buildY, building.frame
                    )
                then
                    count("buildings")
                end
            end
        end
    end

    -- 种树
    if opts.trees then
        for _, tree in pairs(drafts.trees) do
            local buildX = x + tree.relativeX
            local buildY = y + tree.relativeY
            if Utils.validateCoordinate(buildX, buildY) and
                (not Tile.isTree(buildX, buildY) or overrideOptions.trees)
            then
                if Builder.buildTree(
                        Draft.getDraft(tree.id),
                        buildX, buildY, tree.frame
                    )
                then
                    count("trees")
                end
            end
        end
    end

    -- 电线
    if opts.wires then
        for _, wire in pairs(drafts.wires) do
            local buildX = x + wire.relativeX
            local buildY = y + wire.relativeY
            if Utils.validateCoordinate(buildX, buildY) and
                (not Tile.isWire(buildX, buildY, wire.level) or overrideOptions.wires)
            then
                if Builder.buildWire(
                        Draft.getDraft(wire.id),
                        buildX, buildY
                    )
                then
                    count("wires")
                end
            end
        end
    end

    -- 水管
    if opts.pipes then
        for _, pipe in pairs(drafts.pipes) do
            local buildX = x + pipe.relativeX
            local buildY = y + pipe.relativeY
            if Utils.validateCoordinate(buildX, buildY) and
                (not Tile.isPipe(buildX, buildY) or overrideOptions.pipes)
            then
                if Builder.buildPipe(
                        Draft.getDraft(pipe.id),
                        buildX, buildY
                    )
                then
                    count("pipes")
                end
            end
        end
    end

    -- 栅栏
    if opts.fences then
        for _, fence in pairs(drafts.fences) do
            local buildX = x + fence.relativeX
            local buildY = y + fence.relativeY
            if Utils.validateCoordinate(buildX, buildY) and
                (not Tile.hasFence(buildX, buildY, fence.edge) or overrideOptions.fences)
            then
                if Builder.buildFence(
                        Draft.getDraft(fence.id),
                        buildX, buildY, fence.edge
                    )
                then
                    count("fences")
                end
            end
        end
    end

    -- 道路
    if opts.roads then
        local dirVec = {
            [1] = { dx = 1, dy = 0 },  -- SE
            [2] = { dx = 0, dy = 1 },  -- NE
            [4] = { dx = -1, dy = 0 }, -- NW
            [8] = { dx = 0, dy = -1 }  -- SW
        }

        local function roadKey(rx, ry, level)
            return string.format("road@%d.%d:%d", rx, ry, level)
        end

        local function getSlopeDirMask(road)
            if road.slopeDirRaw and dirVec[road.slopeDirRaw] then
                return road.slopeDirRaw
            end
            if road.slopeDirection == "SE" then return 1
            elseif road.slopeDirection == "NE" then return 2
            elseif road.slopeDirection == "NW" then return 4
            elseif road.slopeDirection == "SW" then return 8
            end
            return 0
        end

        local function restoreRoadState(road, bx, by)
            if not Tile.isRoad(bx, by, road.level) then
                Log.warn(
                    string.format("restoreRoadState skipped: no road at (%d, %d, %d) id=%s",
                        bx, by, road.level, tostring(road.id)),
                    Log.sources.DUPLICATOR
                )
                return
            end
            if road.frame ~= nil then
                Tile.setRoadOneWayAlignment(bx, by, road.level, road.frame)
            elseif road.alignment ~= nil then
                Tile.setRoadAlignment(bx, by, road.level, road.alignment)
            end
            if (road.level > 0 or road.isSlope) and road.bridgeType ~= nil then
                Tile.setRoadBridgeType(bx, by, road.level, road.bridgeType)
            end
            if road.level > 0 and road.pile ~= nil then
                Tile.setRoadPile(bx, by, road.level, road.pile)
            end
        end

        -- 寻找立交桥延伸轴（不依赖单行道方向，双向路也能正确识别）
        local function getBridgeAxes(alignment)
            local axes = {}
            alignment = alignment or 0
            local hasEW = (alignment == 0) or (alignment == 1) or (alignment == 4) or (alignment == 5)
            local hasNS = (alignment == 2) or (alignment == 8) or (alignment == 10)
            if hasEW then
                table.insert(axes, { dx = 1, dy = 0 })
            end
            if hasNS then
                table.insert(axes, { dx = 0, dy = 1 })
            end
            -- 十字或T字交叉口等未覆盖情况，两轴都作为候选
            if #axes == 0 then
                table.insert(axes, { dx = 1, dy = 0 })
                table.insert(axes, { dx = 0, dy = 1 })
            elseif #axes == 1 then
                if axes[1].dx == 1 then
                    table.insert(axes, { dx = 0, dy = 1 })
                else
                    table.insert(axes, { dx = 1, dy = 0 })
                end
            end
            return axes
        end

        -- 在指定轴上向两侧寻找可用作桥墩的端点（没有其他层可见道路，或已有同层道路）
        local function findBridgeSpan(bx, by, level, dx, dy, maxRadius)
            local function isAnchorValid(tx, ty)
                if not Utils.validateCoordinate(tx, ty) then
                    return nil
                end
                if Tile.isRoad(tx, ty, level) then
                    return true
                end
                return not Tile.hasRoad(tx, ty)
            end

            local neg, pos
            for k = 1, maxRadius do
                local status = isAnchorValid(bx - k * dx, by - k * dy)
                if status == nil then break end
                if status == true then
                    neg = k
                    break
                end
            end
            for k = 1, maxRadius do
                local status = isAnchorValid(bx + k * dx, by + k * dy)
                if status == nil then break end
                if status == true then
                    pos = k
                    break
                end
            end

            if neg and pos then
                return bx - neg * dx, by - neg * dy, bx + pos * dx, by + pos * dy
            end
            return nil
        end

        -- 1. 拆分平路与斜坡，并按层级从低到高排序
        local flatRoads = {}
        local slopeRoads = {}
        local allRoads = {}

        for key, road in pairs(drafts.roads) do
            table.insert(allRoads, road)
            if road.isSlope then
                table.insert(slopeRoads, road)
            else
                table.insert(flatRoads, road)
            end
        end

        local function byLevelAsc(a, b)
            if a.level ~= b.level then
                return a.level < b.level
            end
            if a.relativeX ~= b.relativeX then
                return a.relativeX < b.relativeX
            end
            return a.relativeY < b.relativeY
        end

        table.sort(flatRoads, byLevelAsc)
        table.sort(slopeRoads, byLevelAsc)

        -- 2. 先建造所有非斜坡道路（底层 -> 高架）
        local pendingBridges = {}
        for _, road in ipairs(flatRoads) do
            local buildX = x + road.relativeX
            local buildY = y + road.relativeY

            if Utils.validateCoordinate(buildX, buildY) and not Tile.isRoad(buildX, buildY, road.level) then
                local draft = Draft.getDraft(road.id)
                if draft then
                    if road.level <= 0 or not Tile.hasRoad(buildX, buildY) then
                        if Builder.buildRoad(draft, buildX, buildY, buildX, buildY, road.level, road.level) then
                            count("roads")
                        else
                            Log.warn(
                                string.format("Road build failed at (%d, %d, %d) id=%s",
                                    buildX, buildY, road.level, tostring(road.id)),
                                Log.sources.DUPLICATOR
                            )
                        end
                    else
                        -- 下方已有道路的高架桥，留到第二小步按轴跨桥建造
                        table.insert(pendingBridges, road)
                    end
                end
            end
        end

        local srcRoadAt = {}
        for _, r in ipairs(allRoads) do
            srcRoadAt[string.format("%d.%d:%d", r.relativeX, r.relativeY, r.level)] = true
        end

        local tempAnchors = {}
        local tempAnchorSeen = {}

        local function describeTileRoads(tx, ty)
            local list = {}
            for lvl = -2, 6 do
                if Tile.isRoad(tx, ty, lvl) then
                    table.insert(list, string.format("%d(bt=%s,sl=%s)",
                        lvl, tostring(Tile.getRoadBridgeType(tx, ty, lvl)), tostring(Tile.isRoadSlope(tx, ty, lvl))))
                end
            end
            return #list > 0 and table.concat(list, ",") or "none"
        end

        for _, road in ipairs(pendingBridges) do
            local buildX = x + road.relativeX
            local buildY = y + road.relativeY
            if Utils.validateCoordinate(buildX, buildY) and not Tile.isRoad(buildX, buildY, road.level) then
                local draft = Draft.getDraft(road.id)
                if draft then
                    local built = false
                    for _, axis in ipairs(getBridgeAxes(road.alignment)) do
                        local sx, sy, tx, ty = findBridgeSpan(buildX, buildY, road.level, axis.dx, axis.dy, 16)
                        if sx then
                            local existed = {}
                            local steps = math.max(math.abs(tx - sx), math.abs(ty - sy))
                            local stepX = steps > 0 and (tx - sx) / steps or 0
                            local stepY = steps > 0 and (ty - sy) / steps or 0
                            for s = 0, steps do
                                local px, py = sx + s * stepX, sy + s * stepY
                                existed[px .. "." .. py] = Tile.isRoad(px, py, road.level)
                            end

                            if Builder.buildRoad(draft, sx, sy, tx, ty, road.level, road.level) then
                                -- 记录本次跨桥临时生成的锚点格（原选区该位置同层无道路），避免挡住后续斜坡
                                for s = 0, steps do
                                    local px, py = sx + s * stepX, sy + s * stepY
                                    local relKey = string.format("%d.%d:%d", px - x, py - y, road.level)
                                    local aKey = string.format("%d.%d:%d", px, py, road.level)
                                    if not existed[px .. "." .. py] and not srcRoadAt[relKey] and not tempAnchorSeen[aKey] then
                                        tempAnchorSeen[aKey] = true
                                        table.insert(tempAnchors, { x = px, y = py, level = road.level })
                                    end
                                end
                                Log.info(
                                    string.format("Bridge span built for (%d, %d, %d): (%d, %d) -> (%d, %d)",
                                        buildX, buildY, road.level, sx, sy, tx, ty),
                                    Log.sources.DUPLICATOR
                                )
                                count("roads")
                                built = true
                                break
                            end
                        end
                    end
                    if not built then
                        Log.warn(
                            string.format("Bridge build failed over existing road at (%d, %d, %d) id=%s",
                                buildX, buildY, road.level, tostring(road.id)),
                            Log.sources.DUPLICATOR
                        )
                    end
                end
            end
        end

        -- 清理跨桥时临时生成的非选区锚点格（先给相邻正式桥面临时加桩，防止引擎连锁删除）
        if #tempAnchors > 0 then
            for _, a in ipairs(tempAnchors) do
                for _, v in pairs(dirVec) do
                    local nx, ny = a.x + v.dx, a.y + v.dy
                    if Utils.validateCoordinate(nx, ny) and Tile.isRoad(nx, ny, a.level) then
                        local nRelKey = string.format("%d.%d:%d", nx - x, ny - y, a.level)
                        if srcRoadAt[nRelKey] then
                            Tile.setRoadPile(nx, ny, a.level, true)
                        end
                    end
                end
            end
            for _, a in ipairs(tempAnchors) do
                local hasHigher = false
                for lvl = a.level + 1, 16 do
                    if Tile.isRoad(a.x, a.y, lvl) then
                        hasHigher = true
                        break
                    end
                end
                if not hasHigher and Tile.isRoad(a.x, a.y, a.level) then
                    Builder.remove(a.x, a.y)
                    Log.info(
                        string.format("Removed temp bridge anchor (%d, %d, %d)", a.x, a.y, a.level),
                        Log.sources.DUPLICATOR
                    )
                end
            end
        end

        -- 3. 建造斜坡（仅依据 slopeDirRaw / dLevel 追踪连续斜坡链，按“高处 -> 低处”单次调用）
        local visitedSlopes = {}
        for _, road in ipairs(slopeRoads) do
            local startKey = roadKey(road.x, road.y, road.level)
            if not visitedSlopes[startKey] then
                local mask = getSlopeDirMask(road)
                local vec = dirVec[mask]
                if not vec then
                    visitedSlopes[startKey] = true
                    Log.warn(
                        string.format("Slope skipped due to unknown slope direction at (%d, %d, %d)",
                            road.x, road.y, road.level),
                        Log.sources.DUPLICATOR
                    )
                else
                    -- 先往反方向（下坡）找到链条最底端
                    local lowRoad = road
                    while true do
                        local prevKey = roadKey(lowRoad.x - vec.dx, lowRoad.y - vec.dy, lowRoad.level - 1)
                        local prevRoad = drafts.roads[prevKey]
                        if prevRoad and prevRoad.isSlope and getSlopeDirMask(prevRoad) == mask then
                            lowRoad = prevRoad
                        else
                            break
                        end
                    end

                    -- 再往正方向（上坡）收集整条连续斜坡
                    local chain = {}
                    local curr = lowRoad
                    while curr do
                        local k = roadKey(curr.x, curr.y, curr.level)
                        if visitedSlopes[k] then break end
                        visitedSlopes[k] = true
                        table.insert(chain, curr)

                        local nextKey = roadKey(curr.x + vec.dx, curr.y + vec.dy, curr.level + 1)
                        local nextRoad = drafts.roads[nextKey]
                        if nextRoad and nextRoad.isSlope and getSlopeDirMask(nextRoad) == mask then
                            curr = nextRoad
                        else
                            curr = nil
                        end
                    end

                    if #chain > 0 then
                        local first = chain[1]
                        local last = chain[#chain]
                        local lowX = x + first.relativeX
                        local lowY = y + first.relativeY
                        local topX = x + last.relativeX + vec.dx
                        local topY = y + last.relativeY + vec.dy
                        local lowLevel = first.level
                        local topLevel = last.level + 1
                        local draft = Draft.getDraft(first.id)

                        if draft and Utils.validateCoordinate(lowX, lowY) and Utils.validateCoordinate(topX, topY) then
                            local beforeLow = describeTileRoads(lowX, lowY)
                            local beforeTop = describeTileRoads(topX, topY)
                            -- TheoTown LineBuilder 从高处往低处建 (i4 = 0) 可精确覆盖所有斜坡格 + 顶端落点
                            if Builder.buildRoad(draft, topX, topY, lowX, lowY, topLevel, lowLevel) then
                                local afterLow = describeTileRoads(lowX, lowY)
                                local afterTop = describeTileRoads(topX, topY)
                                if not Tile.isRoad(lowX, lowY, lowLevel) then
                                    Log.warn(
                                        string.format("Slope shifted! low=(%d,%d,%d) before=[%s] after=[%s] | top=(%d,%d,%d) before=[%s] after=[%s]",
                                            lowX, lowY, lowLevel, beforeLow, afterLow,
                                            topX, topY, topLevel, beforeTop, afterTop),
                                        Log.sources.DUPLICATOR
                                    )
                                end
                                local srcTopKey = roadKey(last.x + vec.dx, last.y + vec.dy, topLevel)
                                if not drafts.roads[srcTopKey] and topLevel > 0 then
                                    -- 顶端落点未在选区内时，继承斜坡自身的桥型与桥墩，避免变成默认钢架桥
                                    if Tile.isRoad(topX, topY, topLevel) then
                                        if last.bridgeType ~= nil then
                                            Tile.setRoadBridgeType(topX, topY, topLevel, last.bridgeType)
                                        end
                                        if last.level > 0 and last.pile ~= nil then
                                            Tile.setRoadPile(topX, topY, topLevel, last.pile)
                                        end
                                    end
                                    Log.info(
                                        string.format("Slope top (%d, %d, %d) was not in drafts.roads, inherited bridgeType=%s",
                                            topX, topY, topLevel, tostring(last.bridgeType)),
                                        Log.sources.DUPLICATOR
                                    )
                                end
                                for _ = 1, #chain do
                                    count("roads")
                                end
                                Log.info(
                                    string.format("Slope chain built (%d tiles): (%d, %d, %d) -> (%d, %d, %d)",
                                        #chain, topX, topY, topLevel, lowX, lowY, lowLevel),
                                    Log.sources.DUPLICATOR
                                )
                            else
                                Log.error(
                                    string.format("Slope chain FAILED (%d tiles): (%d, %d, %d) -> (%d, %d, %d) id=%s",
                                        #chain, topX, topY, topLevel, lowX, lowY, lowLevel, tostring(first.id)),
                                    Log.sources.DUPLICATOR
                                )
                            end
                        else
                            Log.warn(
                                string.format("Slope chain skipped (invalid coords or missing draft): (%d, %d, %d) -> (%d, %d, %d)",
                                    topX, topY, topLevel, lowX, lowY, lowLevel),
                                Log.sources.DUPLICATOR
                            )
                        end
                    end
                end
            end
        end

        -- 4. 所有道路建成后，统一恢复朝向/单行道 frame 与桥墩/桥型
        for _, road in ipairs(allRoads) do
            local buildX = x + road.relativeX
            local buildY = y + road.relativeY
            if Utils.validateCoordinate(buildX, buildY) then
                restoreRoadState(road, buildX, buildY)
            end
        end
    end

    -- 道路装饰（必须在 setRoadOneWayAlignment / setRoadAlignment 之后建造，否则不匹配的装饰会被引擎自动清除）
    if opts.roadDecos then
        local sortedDecos = {}
        for _, roadDeco in pairs(drafts.roadDecos) do
            table.insert(sortedDecos, roadDeco)
        end
        table.sort(sortedDecos, function(a, b)
            if a.level ~= b.level then return a.level < b.level end
            if a.relativeX ~= b.relativeX then return a.relativeX < b.relativeX end
            if a.relativeY ~= b.relativeY then return a.relativeY < b.relativeY end
            return (a.index or 0) < (b.index or 0)
        end)

        for _, roadDeco in ipairs(sortedDecos) do
            local buildX = x + roadDeco.relativeX
            local buildY = y + roadDeco.relativeY
            if Utils.validateCoordinate(buildX, buildY) and Tile.isRoad(buildX, buildY, roadDeco.level) then
                local draft = Draft.getDraft(roadDeco.id)
                if draft and Builder.buildRoadDeco(draft, buildX, buildY, roadDeco.level, roadDeco.index) then
                    count("roadDecos")
                end
            end
        end
    end

    local counterText = "Built drafts: "
    for key, value in pairs(counter) do
        counterText = counterText .. key .. " " .. value .. "; "
    end

    Log.info(counterText, Log.sources.DUPLICATOR)
    return true, "OK"
end

-- 复制器模块
--[[
opts = {
    parent = <GUI Object>,
    x = <int>, y = <int>, height = <int>, width = <int>,
    drafts = <table>, (接受 body 段)
    onDuplicate() = <function>, onLeave = <function>
}
--]]
function _M.createDuplicator(opts)
    if not opts.parent then
        Log.error("No parent received!", Log.sources.DUPLICATOR)
        return
    end

    -- 默认值
    local width = opts.width or 300
    local height = opts.height or 60
    local drafts = opts.drafts or {}
    local onDuplicate = opts.onDuplicate or function(_) end
    local onLeave = opts.onLeave or function(_) end

    local canvas = opts.parent:addCanvas {
        x = opts.x or 0,
        y = opts.y or 0,
        w = width,
        h = height,
        onDraw = function(self, x, y, width, height)
            Drawing.reset()
            Drawing.drawNinePatch(NinePatch.INDICATOR, x, y, width, height)
            Drawing.reset()
        end
    }
    canvas:setTouchThrough(true)

    local duplicateButton = canvas:addButton {
        x = 0,
        y = 0,
        width = width / 2,
        height = ITEM_HEIGHT,
        icon = Icon.BUILD,
        text = Locales.getString("main.label.duplicate.here"),
        onClick = function()
            if StageCtl.getCurrent() == "NOT_IN_TOOL" then
                onLeave("abnormal")
                return
            end
            local x, y, _ = City.getView()
            x, y = Utils.formatCoordinates(x, y)
            local exitStatus = build(x, y, drafts, buildOptions)
            onDuplicate(exitStatus)
        end
    }

    local backButton = canvas:addButton {
        x = width / 2,
        y = 0,
        width = width / 2,
        height = ITEM_HEIGHT,
        icon = Icon.PREVIOUS,
        text = Locales.getString("universe.label.back"),
        onClick = function()
            if StageCtl.getCurrent() == "NOT_IN_TOOL" then
                onLeave("abnormal")
            else
                onLeave("normal")
            end
        end
    }

    -- 建造选项按钮
    local buildOptionsButton = canvas:addButton {
        x = 0,
        y = ITEM_HEIGHT,
        width = width / 2,
        height = ITEM_HEIGHT,
        icon = Icon.SETTINGS,
        text = Locales.getString("main.dialog.title.duplicator.build.options"),
        onClick = function()
            if StageCtl.getCurrent() == "NOT_IN_TOOL" then
                onLeave("abnormal")
                return
            end

            local dialog = GUI.createDialog {
                w = GUI.getRoot():getClientWidth() / 2,
                h = GUI.getRoot():getClientHeight() - 20,
                title = Locales.getString("main.dialog.title.duplicator.build.options"),
                actions = {
                    {
                        icon = Icon.OK,
                        text = Locales.getString("universe.label.ok")
                    }
                }
            }

            local function buildList()
                local listbox = dialog.content:addListBox {
                    x = 10,
                    y = 10,
                    width = -10,
                    height = -10
                }

                for key, value in pairs(buildOptions) do
                    local entry = listbox:addCanvas {
                        h = ITEM_HEIGHT
                    }

                    entry:addIcon { icon = optDialogData[key].icon, width = ITEM_HEIGHT, height = ITEM_HEIGHT }
                    entry:addLabel {
                        text = Locales.getString(optDialogData[key].text),
                        x = ITEM_HEIGHT + 5,
                        width = -60
                    }
                    local buttonIcon, buttonText
                    if value then
                        buttonIcon = Icon.OK
                        buttonText = Locales.getString("universe.label.on")
                    else
                        buttonIcon = Icon.CANCEL
                        buttonText = Locales.getString("universe.label.off")
                    end
                    entry:addButton {
                        icon = buttonIcon,
                        text = buttonText,
                        x = -65,
                        width = 60,
                        onClick = function()
                            buildOptions[key] = not value
                            listbox:delete()
                            buildList()
                        end
                    }
                end
            end
            buildList()
        end
    }

    -- 覆盖按钮
    local overrideOptionsButton = canvas:addButton {
        x = width / 2,
        y = ITEM_HEIGHT,
        width = width / 2,
        height = ITEM_HEIGHT,
        icon = Icon.SETTINGS,
        text = Locales.getString("main.dialog.title.duplicator.override.options"),
        onClick = function()
            if StageCtl.getCurrent() == "NOT_IN_TOOL" then
                onLeave("abnormal")
                return
            end

            local dialog = GUI.createDialog {
                w = GUI.getRoot():getClientWidth() / 2,
                h = GUI.getRoot():getClientHeight() - 20,
                title = Locales.getString("main.dialog.title.duplicator.override.options"),
                actions = {
                    {
                        icon = Icon.OK,
                        text = Locales.getString("universe.label.ok")
                    }
                }
            }

            local function buildList()
                local listbox = dialog.content:addListBox {
                    x = 10,
                    y = 10,
                    width = -10,
                    height = -10
                }

                for key, value in pairs(overrideOptions) do
                    local entry = listbox:addCanvas {
                        h = ITEM_HEIGHT
                    }

                    entry:addIcon { icon = optDialogData[key].icon, width = ITEM_HEIGHT, height = ITEM_HEIGHT }
                    entry:addLabel {
                        text = Locales.getString(optDialogData[key].text),
                        x = ITEM_HEIGHT + 5,
                        width = -60
                    }
                    local buttonIcon, buttonText
                    if value then
                        buttonIcon = Icon.OK
                        buttonText = Locales.getString("universe.label.on")
                    else
                        buttonIcon = Icon.CANCEL
                        buttonText = Locales.getString("universe.label.off")
                    end
                    entry:addButton {
                        icon = buttonIcon,
                        text = buttonText,
                        x = -65,
                        width = 60,
                        onClick = function()
                            overrideOptions[key] = not value
                            listbox:delete()
                            buildList()
                        end
                    }
                end
            end
            buildList()
        end
    }

    local function destroy()
        if duplicateButton then duplicateButton:delete() end
        duplicateButton = nil
        if backButton then backButton:delete() end
        backButton = nil
        if buildOptionsButton then buildOptionsButton:delete() end
        buildOptionsButton = nil
        if overrideOptionsButton then overrideOptionsButton:delete() end
        overrideOptionsButton = nil
        if canvas then canvas:delete() end
        canvas = nil
        drafts = nil
    end

    return {
        destroy = destroy
    }
end

return _M
