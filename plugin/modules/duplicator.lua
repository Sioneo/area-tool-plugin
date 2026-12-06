local _M = {}
local Log = require("/modules/log.lua")
local Locales = require("/locales.lua")
local Utils = require("/modules/utils.lua")

local buildOptions = {
    buildings = true,
    trees = true,
    pipes = true,
    wires = true,
    fences = true,
    grounds = true,
    roads = true,
    roadDecos = true
}
local overrideOptions = {
    buildings = false,
    trees = false,
    pipes = false,
    wires = false,
    fences = false,
    grounds = false,
    roads = false,
    roadDecos = false
}
local optDialogData = {
    buildings = { text = "universe.label.buildings", icon = Icon.ZONES },
    trees = { text = "universe.label.trees", icon = Icon.TREE },
    pipes = { text = "universe.label.pipes", icon = Icon.WATER },
    wires = { text = "universe.label.wires", icon = Icon.ENERGY },
    fences = { text = "universe.label.fences", icon = Icon.FENCE },
    grounds = { text = "universe.label.grounds", icon = Icon.LAND },
    roads = { text = "universe.label.roads", icon = Icon.ROAD },
    roadDecos = { text = "universe.label.roaddecos", icon = Icon.ROAD_DECORATION }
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
        for key, road in pairs(drafts.roads) do
            local buildX = x + road.relativeX
            local buildY = y + road.relativeY

            Log.info(string.format("Addressing %s (%d, %d, %d)", key, buildX, buildY, road.level), Log.sources
                .DUPLICATOR)


            local deltaX, deltaY = 0, 0 -- 道路正方向，例如东北方向的为 deltaX = 0, deltaY = 1
            -- 建造斜坡的原理是，根据斜坡的方向往反方向退一格，然后再从那格往前建造一个向上的斜坡
            if road.direction == "SE" then
                deltaX = 1
            elseif road.direction == "NE" then
                deltaY = 1
            elseif road.direction == "NW" then
                deltaX = -1
            elseif road.direction == "SW" then
                deltaY = -1
            end

            -- 不是斜坡
            if not road.isSlope then
                if Utils.validateCoordinate(buildX, buildY) and
                    (not Tile.isRoad(buildX, buildY, road.level) or overrideOptions.roads)
                then
                    -- 这个选择器逻辑是，当一个要建造的 level > 0 的道路下方已经存在道路时，无法直接建造，需要借助桥梁
                    if road.level == 0 or not Tile.hasRoad(buildX, buildY) then
                        if Builder.buildRoad(
                                Draft.getDraft(road.id),
                                buildX, buildY, buildX, buildY,
                                road.level, road.level
                            )
                        then
                            Tile.setRoadAlignment(buildX, buildY, road.level, road.alignment)
                            if road.level > 0 then
                                Tile.setRoadBridgeType(buildX, buildY, road.level, road.bridgeType)
                                Tile.setRoadPile(buildX, buildY, road.level, road.pile)
                            end
                            count("roads")
                        end
                    elseif road.level > 0 and Tile.hasRoad(buildX, buildY) then
                        if Builder.buildRoad(
                                Draft.getDraft(road.id),
                                buildX - deltaX, buildY - deltaY,
                                buildX + deltaX, buildY + deltaY,
                                road.level, road.level, true -- true 显式指明建造桥梁
                            )
                        then
                            Tile.setRoadAlignment(buildX, buildY, road.level, road.alignment)
                            if road.level > 0 then
                                Tile.setRoadBridgeType(buildX, buildY, road.level, road.bridgeType)
                                Tile.setRoadPile(buildX, buildY, road.level, road.pile)
                            end
                            count("roads")
                        end
                    end
                end
            else -- 斜坡
                local function delta(direction, x, y, num)
                    if direction == "SE" then
                        x = x + num
                    elseif direction == "NE" then
                        y = y + num
                    elseif direction == "NW" then
                        x = x - num
                    elseif direction == "SW" then
                        y = y - num
                    end

                    return x, y
                end

                -- !!!!!!! 非常重要！！！！！由于我编写以下代码的时候脑子完全是一团浆糊，因此下面的逻辑一定迫切十分需要优化
                local deltaStartLevel, deltaEndLevel = 0, 0
                local slopeType

                -- 判断是上坡还是下坡
                if road.direction == road.slopeDirection then
                    -- 上坡
                    slopeType = "up"
                    deltaEndLevel = 1
                    -- 判断是不是连续斜坡，上坡的话从上往下找
                    local targetX, targetY, targetLevel
                    ::slope::
                    targetX = road.x + deltaX
                    targetY = road.y + deltaY
                    targetLevel = road.level + deltaEndLevel
                    Log.info(
                        string.format(
                            "Searching for %s slopes from (%d, %d, %d) to (%d, %d, %d) | deltaX = %d, deltaY = %d, deltaEndLevel = %d",
                            slopeType,
                            road.x, road.y, road.level,
                            targetX, targetY, targetLevel,
                            deltaX, deltaY, deltaEndLevel
                        ),
                        Log.sources.DUPLICATOR
                    )

                    -- 如果发现目标处压根没有道路，说明查找已经结束，直接 goto
                    if not Tile.isRoad(targetX, targetY, targetLevel) then
                        Log.info(
                            string.format(
                                "(%d, %d, %d) is NOT a slope, exiting(Not a road)...",
                                targetX, targetY, targetLevel
                            ),
                            Log.sources.DUPLICATOR
                        )
                        goto done
                    end

                    if drafts.roads[
                        string.format("road@%d.%d:%d", targetX, targetY, targetLevel)
                        ].isSlope
                    then
                        -- 根据不同方向自增/自减 deltaX/deltaY
                        deltaX, deltaY = delta(road.direction, deltaX, deltaY, 1)
                        deltaEndLevel = deltaEndLevel + 1

                        Log.info(
                            string.format(
                                "(%d, %d, %d) IS a slope",
                                targetX, targetY, targetLevel
                            ),
                            Log.sources.DUPLICATOR
                        )

                        goto slope
                    else
                        Log.info(
                            string.format(
                                "(%d, %d, %d) is NOT a slope, exiting(Not a slope)...",
                                targetX, targetY, targetLevel
                            ),
                            Log.sources.DUPLICATOR
                        )
                        -- 因为斜坡结束，把先前加的 deltaX / deltaY 减回来
                        deltaX, deltaY = delta(road.direction, deltaX, deltaY, -1)
                    end
                    ::done::
                else
                    -- 下坡
                    slopeType = "down"
                    deltaStartLevel = 1

                    local targetX, targetY, targetLevel
                    -- 判断是不是连续斜坡，下坡从下往上找
                    ::slope::
                    targetX = road.x + deltaX
                    targetY = road.y + deltaY
                    targetLevel = road.level - deltaStartLevel
                    Log.info(
                        string.format(
                            "Searching for %s slopes from (%d, %d, %d) to (%d, %d, %d) | deltaX = %d, deltaY = %d, deltaStartLevel = %d",
                            slopeType,
                            road.x, road.y, road.level,
                            targetX, targetY, targetLevel,
                            deltaX, deltaY, deltaStartLevel
                        ),
                        Log.sources.DUPLICATOR
                    )

                    -- 如果发现目标处压根没有道路，说明查找已经结束，直接 goto
                    if not Tile.isRoad(targetX, targetY, targetLevel) then
                        Log.info(
                            string.format(
                                "(%d, %d, %d) is NOT a slope, exiting(Not a road)...",
                                targetX, targetY, targetLevel
                            ),
                            Log.sources.DUPLICATOR
                        )
                        goto done
                    end

                    if drafts.roads[
                        string.format("road@%d.%d:%d", targetX, targetY, targetLevel)
                        ].isSlope
                    then
                        -- 根据不同方向自增/自减 deltaX/deltaY
                        deltaX, deltaY = delta(road.direction, deltaX, deltaY, 1)
                        deltaStartLevel = deltaStartLevel + 1

                        Log.info(
                            string.format(
                                "(%d, %d, %d) IS a slope",
                                targetX, targetY, targetLevel
                            ),
                            Log.sources.DUPLICATOR
                        )

                        goto slope
                    else
                        Log.info(
                            string.format(
                                "(%d, %d, %d) is NOT a slope, exiting(Not a slope)...",
                                targetX, targetY, targetLevel
                            ),
                            Log.sources.DUPLICATOR
                        )
                        -- 因为斜坡结束，把先前加的 deltaX / deltaY 减回来
                         deltaX, deltaY = delta(road.direction, deltaX, deltaY, -1)
                    end
                    ::done::
                end

                -- 斜坡建造环节
                local isFirstCoordValid, firstCoordInfo = Utils.validateCoordinate(buildX - deltaX, buildY - deltaY)
                local isSecondCoordValid, secondCoordInfo = Utils.validateCoordinate(buildX + deltaX, buildY + deltaY)
                if isFirstCoordValid and isSecondCoordValid then
                    Log.info("Starting build... Slope type is " .. slopeType, Log.sources.DUPLICATOR)
                    -- 需要根据实际建造方向来判断末尾道路建造方向，末尾往前一个表示进入平路
                    local buildEndX, buildEndY = buildX, buildY
                    if road.direction == "SE" then
                        buildEndX = buildEndX + 1
                    elseif road.direction == "NE" then
                        buildEndY = buildEndY + 1
                    elseif road.direction == "NW" then
                        buildEndX = buildEndX - 1
                    elseif road.direction == "SW" then
                        buildEndY = buildEndY - 1
                    end
                    -- 上坡正着建
                    if slopeType == "up" then
                        if Builder.buildRoad(
                                Draft.getDraft(road.id),
                                buildX - deltaX, buildY - deltaY,
                                buildEndX, buildEndY,
                                road.level + deltaStartLevel, road.level + deltaEndLevel)
                        then
                            Log.info(
                                string.format(
                                    "Slope build: From (%d, %d, %d) to (%d, %d, %d) | deltaX: %d, deltaY: %d, deltaStartLevel: %d, deltaEndLevel: %d",
                                    buildX - deltaX, buildY - deltaY, road.level + deltaStartLevel,
                                    buildEndX, buildEndY, road.level + deltaEndLevel,
                                    deltaX, deltaY, deltaStartLevel, deltaEndLevel
                                ),
                                Log.sources.DUPLICATOR
                            )
                            count("roads")
                        else
                            Log.error(
                                string.format(
                                    "Slope build FAILED: From (%d, %d, %d) to (%d, %d, %d) | deltaX: %d, deltaY: %d, deltaStartLevel: %d, deltaEndLevel: %d",
                                    buildX - deltaX, buildY - deltaY, road.level + deltaStartLevel,
                                    buildEndX, buildEndY, road.level + deltaEndLevel,
                                    deltaX, deltaY, deltaStartLevel, deltaEndLevel
                                ),
                                Log.sources.DUPLICATOR
                            )
                        end
                        -- 下坡倒着建（其实就是从下往上建）
                    elseif slopeType == "down" then
                        if Builder.buildRoad(
                                Draft.getDraft(road.id),
                                buildX + deltaX, buildY + deltaY,
                                -buildEndX, -buildEndY,
                                road.level + deltaEndLevel, road.level + deltaStartLevel)
                        then
                            Log.info(
                                string.format(
                                    "Slope build: From (%d, %d, %d) to (%d, %d, %d) | deltaX: %d, deltaY: %d, deltaStartLevel: %d, deltaEndLevel: %d",
                                    buildX + deltaX, buildY + deltaY, road.level + deltaEndLevel,
                                    -buildEndX, -buildEndY, road.level + deltaStartLevel,
                                    deltaX, deltaY, deltaStartLevel, deltaEndLevel
                                ),
                                Log.sources.DUPLICATOR
                            )
                            count("roads")
                        else
                            Log.error(
                                string.format(
                                    "Slope build FAILED: From (%d, %d, %d) to (%d, %d, %d) | deltaX: %d, deltaY: %d, deltaStartLevel: %d, deltaEndLevel: %d",
                                    buildX + deltaX, buildY + deltaY, road.level + deltaEndLevel,
                                    -buildEndX, -buildEndY, road.level + deltaStartLevel,
                                    deltaX, deltaY, deltaStartLevel, deltaEndLevel
                                ),
                                Log.sources.DUPLICATOR
                            )
                        end
                    else
                        Log.warn("Unknown slope type " .. slopeType, Log.sources.DUPLICATOR)
                    end
                else
                    Log.warn(string.format("Invalid Coordinates! Info: (1) %s | (2) %s", firstCoordInfo, secondCoordInfo))
                end
            end
        end
    end

    -- 道路装饰
    if opts.roadDecos then
        for _, roadDeco in pairs(drafts.roadDecos) do
            local buildX = x + roadDeco.relativeX
            local buildY = y + roadDeco.relativeY
            if Utils.validateCoordinate(buildX, buildY) and
                (not Tile.isRoadDeco(buildX, buildY, roadDeco.level) or overrideOptions.roadDecos)
            then
                if Builder.buildRoadDeco(
                        Draft.getDraft(roadDeco.id),
                        buildX, buildY, roadDeco.level, roadDeco.index
                    )
                then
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
