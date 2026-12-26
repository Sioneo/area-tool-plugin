local flags = {
    isInCity = false
}
local Log = require("./modules/log.lua")
local Global = require("/global.lua")
local Locales = require("./locales.lua")
local Area = require("/modules/libarea.lua")
local AreaStatFormatter = require("./modules/area-stats-formatter.lua")
local Collector = require("./modules/collector.lua")
local Duplicator = require("/modules/duplicator.lua")
local Utils = require("/modules/utils.lua")
local Help = require("/modules/help.lua")
local DEBUG_MODE = Global.get("DEBUG_MODE", false)
local ITEM_HEIGHT = Global.get("ITEM_HEIGHT", 30)
if DEBUG_MODE then
    Log.info("Debug mode is on", Log.sources.MAIN)
end
local ctx
-- 初始化上下文
local function initCtx()
    ctx = {
        root = nil,
        canvas = {
            base = nil,
            main = nil
        },
        vertices = {}, -- 暂存添加的顶点坐标
        areaCoordinates = {
            head = {
                origin = {
                    x = nil,
                    y = nil
                },
                -- 记录选区坐标的版本，每次 refreshSelectedCoordinates() 递增 1,
                -- 可以在需要使用坐标的地方用来快速校验选区是否为最新
                version = 0
            },
            body = {}
        }, -- 计算出的选区的坐标
        -- body 内存储的是相对于 head.origin 的相对坐标

        -- 区域选择器的实例
        areaSelector = nil,

        -- 收集到的草稿信息
        drafts = {
            head = { version = 0 },
            body = {
                buildings = {},
                trees = {},
                pipes = {},
                wires = {},
                roads = {},
                roadDecos = {},
                zones = {},
                fences = {},
                grounds = {}
            }
        }
    }
    Log.info("Context initialized", Log.sources.MAIN)
end
initCtx()

-- 刷新（计算）选区内坐标的函数
-- 可以接受外部传入的现成坐标
local function refreshSelectedCoordinates(newOrigin, newCoordinates)
    if newOrigin and newCoordinates then
        ctx.areaCoordinates.head.origin, ctx.areaCoordinates.body = newOrigin, newCoordinates
    else
        -- 否则就从上下文顶点取数值
        ctx.areaCoordinates.head.origin, ctx.areaCoordinates.body = Area.pointsInPolygon(ctx.vertices)
    end
    ctx.areaCoordinates.head.version = ctx.areaCoordinates.head.version + 1
end

-- 校验 ctx.drafts.head.version 草稿信息选区版本 和 ctx.areaCoordinates.head.version 目前选区版本 是否一致的辅助函数
local function isDraftsVersionLatest()
    return ctx.drafts.head.version == ctx.areaCoordinates.head.version
end

-- 阶段 (Stage) 控制
StageCtl = {
    current = "NOT_IN_TOOL",
    stages = {
        ["NOT_IN_TOOL"] = {
            callback = {
                default = function()
                    Area.setDrawCamera(false)
                end
            }
        },
        ["MAIN"] = {
            callback = {
                default = function()
                    if ctx.canvas.main then ctx.canvas.main:setVisible(true) end
                    Area.setDrawCamera(false)
                end
            }
        },
        ["NEW_VERTEX"] = {
            callback = {
                default = function()
                    ctx.canvas.main:setVisible(false)
                    Area.setDrawCamera(true)
                end
            }
        },
        ["DUPLICATE_AREA"] = {
            callback = {
                default = function()
                    ctx.canvas.main:setVisible(false)
                    Area.setDrawCamera(false)
                end
            }
        }
    }
}
function StageCtl.switch(target)
    if not StageCtl.stages[target] then
        Log.warn("Attempted to switch to a non existing stage", Log.sources.STAGE_CTL)
        return false
    end

    StageCtl.current = target
    Log.info("Switched to stage " .. target, Log.sources.STAGE_CTL)

    -- 运行回调函数
    -- Log.info("Running callback functions...", Log.sources.STAGE_CTL)
    for _, func in pairs(StageCtl.stages[StageCtl.current].callback) do
        -- Log.info(string.format("Running callback function %s...", tostring(name)), Log.sources.STAGE_CTL)
        func()
        -- Log.info(string.format("Running callback function %s... done", tostring(name)), Log.sources.STAGE_CTL)
    end
    return true
end

function StageCtl.getCurrent()
    return StageCtl.current
end

-- 收集选区内的草稿数据
local function collectLatestDrafts()
    if not isDraftsVersionLatest() then
        Log.info("Different Coordinates version, collecting new drafts", Log.sources.MAIN)
        ctx.drafts = Collector.collectDrafts(ctx.areaCoordinates, {
            buildings = true,
            trees = true,
            pipes = true,
            wires = true,
            fences = true,
            grounds = true,
            roads = true,
            roadDecos = true,
            zones = true
        })
    else
        Log.info("Same Coordinates version, using previous data", Log.sources.MAIN)
    end
end

local function showMainUi()
    ctx.root = GUI.getRoot() -- 每次创建 UI 都获取最新 root
    -- Log.info("ctx.root updated", Log.sources.MAIN)
    local clientWidth, clientHeight = ctx.root:getClientWidth(), ctx.root:getClientHeight()
    local BACKGROUND_WIDTH, BACKGROUND_HEIGHT = 300, ITEM_HEIGHT * 3
    local EDGE_PADDING = 20

    local canvasCoordinate = {
        x = clientWidth - (BACKGROUND_WIDTH + EDGE_PADDING),
        y = clientHeight - (BACKGROUND_HEIGHT + EDGE_PADDING)
    }

    -- 创建基座画布
    if ctx.canvas.base then
        ctx.canvas.base:delete()
        ctx.canvas.base = nil
    end
    ctx.canvas.base = ctx.root:addCanvas {
        x = canvasCoordinate.x,
        y = canvasCoordinate.y,
        w = BACKGROUND_WIDTH,
        h = BACKGROUND_HEIGHT
    }

    if ctx.canvas.main then
        ctx.canvas.main:delete()
        ctx.canvas.main = nil
    end
    -- 创建主画布
    ctx.canvas.main = ctx.canvas.base:addCanvas {
        x = 0,
        y = 0,
        w = BACKGROUND_WIDTH,
        h = BACKGROUND_HEIGHT,
        onDraw = function(self, x, y, width, height)
            Drawing.reset()
            Drawing.drawNinePatch(NinePatch.INDICATOR, x, y, width, height)
            Drawing.reset()

            -- For debugging
            -- if not flagOnDrawLog then
            --     Log.info(string.format("Main canvas onDraw() - x = (%s), y = (%s), width = (%s), height = (%s)", x, y,
            --         width, height), Log.sources.MAIN)
            --     flagOnDrawLog = true
            -- end
        end
    }
    -- Log.info(string.format("Main canvas is created at (%s, %s)", tostring(canvasCoordinate.x), tostring(canvasCoordinate.y)), Log.sources.MAIN)
    ctx.canvas.main:setTouchThrough(true)
    -- Log.info("Main canvas is mounted to context", Log.sources.MAIN)

    -- 添加新顶点按钮
    local newVertexButton = ctx.canvas.main:addButton {
        x = 0,
        y = 0,
        w = BACKGROUND_WIDTH / 2,
        h = ITEM_HEIGHT,
        icon = Icon.PLUS,
        text = Locales.getString("main.label.add.a.vertex"),
        onClick = function()
            -- 检查是否存在旧的，如果有就先销毁
            if ctx.areaSelector and not ctx.areaSelector:isDestroyed() then
                ctx.areaSelector:destroy()
                ctx.areaSelector = nil
            end
            ctx.areaSelector = Area.new {
                name = "selector",
                parent = ctx.canvas.base,
                x = 0,
                y = 0,
                height = ITEM_HEIGHT,
                width = BACKGROUND_WIDTH,
                vertices = ctx.vertices,
                isDrawPolygon = true,
                onUpdate = function(vertices, cameraCoordinate, _, exitCode)
                    ctx.vertices = vertices
                    refreshSelectedCoordinates(ctx.areaSelector:getPolygon())

                    if exitCode == Area.exitCodes.COORD_NEGATIVE or exitCode == Area.exitCodes.COORD_TOO_BIG then
                        Debug.toast(
                            string.format(
                                Locales.getString("main.toast.invalid.vertex"),
                                cameraCoordinate.x, cameraCoordinate.y
                            )
                        )
                    elseif exitCode == Area.exitCodes.VERTEX_TOO_MANY then
                        Debug.toast(
                            string.format(
                                Locales.getString("main.toast.max.vertex"),
                                #vertices
                            )
                        )
                    elseif exitCode == Area.exitCodes.OK then
                        Debug.toast(
                            string.format(
                                Locales.getString("main.toast.new.vertex"),
                                cameraCoordinate.x, cameraCoordinate.y
                            )
                        )
                    end
                end,
                onLeave = function()
                    ctx.areaSelector:destroy()
                    StageCtl.switch("MAIN")
                end
            }
            if ctx.areaSelector then
                StageCtl.switch("NEW_VERTEX")
            end
        end
    }

    -- 顶点列表按钮
    local vertexListButton = ctx.canvas.main:addButton {
        x = BACKGROUND_WIDTH / 2,
        y = 0,
        w = BACKGROUND_WIDTH / 2,
        h = ITEM_HEIGHT,
        icon = Icon.MAP,
        text = Locales.getString("main.label.vertex.list"),
        onClick = function()
            local dialog = GUI.createDialog {
                w = clientWidth / 2,
                h = clientHeight - 20,
                title = Locales.getString("main.dialog.title.vertex.list"),
                actions = {
                    {
                        icon = Icon.OK,
                        text = Locales.getString("universe.label.ok")
                    }
                }
            }

            local function buildList()
                local vertexListBox = dialog.content:addListBox {
                    x = 10,
                    y = 10,
                    width = -10,
                    height = -10
                }
                for i = 1, #ctx.vertices do
                    local entry = vertexListBox:addCanvas {
                        h = ITEM_HEIGHT
                    }
                    entry:addLabel {
                        text = string.format("(%s, %s)", tostring(ctx.vertices[i].x), tostring(ctx.vertices[i].y)),
                        width = -30
                    }
                    entry:addButton {
                        x = -35,
                        width = ITEM_HEIGHT,
                        icon = Icon.CANCEL,
                        onClick = function()
                            local x, y = ctx.vertices[i].x, ctx.vertices[i].y -- 暂存一下给后面 toast 用
                            table.remove(ctx.vertices, i)
                            refreshSelectedCoordinates()                      -- 刷新选区

                            -- 重新构建列表
                            vertexListBox:delete()
                            buildList()

                            Debug.toast(string.format(Locales.getString("main.toast.remove.vertex"), x, y))
                        end
                    }
                end
            end
            buildList()
        end
    }

    -- 查看统计数据按钮
    local viewStatButton = ctx.canvas.main:addButton {
        w = BACKGROUND_WIDTH / 2,
        h = ITEM_HEIGHT,
        x = 0,
        y = ITEM_HEIGHT,
        text = Locales.getString("main.label.view.stats"),
        icon = Icon.ZONES,
        onClick = function()
            collectLatestDrafts()
            local text = AreaStatFormatter.formatStats(ctx.drafts.head)

            GUI.createDialog {
                title = Locales.getString("main.dialog.title.area.stats"),
                text = text,
                height = clientHeight - 40,
                width = clientWidth / 2,
                actions = {
                    {
                        icon = Icon.OK,
                        text = Locales.getString("universe.label.ok")
                    }
                }
            }
        end
    }

    -- 复制按钮
    local duplicateButton = ctx.canvas.main:addButton {
        w = BACKGROUND_WIDTH / 2,
        h = ITEM_HEIGHT,
        x = BACKGROUND_WIDTH / 2,
        y = ITEM_HEIGHT,
        text = Locales.getString("main.label.copy.area"),
        icon = Icon.COPY,
        onClick = function()
            StageCtl.switch("DUPLICATE_AREA")
            collectLatestDrafts()

            local msg
            ctx.areaDuplicator, msg = Duplicator.createDuplicator {
                drafts = ctx.drafts.body,
                parent = ctx.canvas.base,
                x = 0,
                y = 0,
                height = BACKGROUND_HEIGHT,
                width = BACKGROUND_WIDTH,
                onDuplicate = function()
                end,
                onLeave = function(status)
                    ctx.areaDuplicator.destroy()
                    if status == "normal" or not status then
                        StageCtl.switch("MAIN")
                    elseif status == "abnormal" then
                        StageCtl.switch("NOT_IN_TOOL")
                        Log.warn("Probably abnormal tool leave occured, duplicator exited under improper stage",
                            Log.sources.MAIN)
                    end
                end
            }
            -- 检查是否创建成功
            if not ctx.areaDuplicator then
                Log.error("Failed to create area duplicator! Info: " .. msg, Log.sources.MAIN)
            end
        end
    }

    local helpButton = ctx.canvas.main:addButton {
        w = BACKGROUND_WIDTH / 2,
        h = ITEM_HEIGHT,
        x = BACKGROUND_WIDTH / 2,
        y = ITEM_HEIGHT * 2,
        text = Locales.getString("universe.label.help"),
        icon = Icon.ABOUT,
        onClick = function()
            Help.show(Help.entries.MAIN)
        end
    }
end

-- function script:tap(x, y, _, _)
--     if StageCtl.getCurrent ~= "NOT_IN_TOOL" then
--
--     end
-- end

function script:update()
    if StageCtl.getCurrent() == "NEW_VERTEX" then
        Area.draw()
    end
    if #ctx.areaCoordinates.body > 0 and StageCtl.getCurrent() ~= "NOT_IN_TOOL" then
        -- 主阶段时绘制选区 原本新顶点阶段的绘制交给 libarea 进行
        if StageCtl.getCurrent() == "MAIN" then
            Area.drawPolygon(ctx.vertices, ctx.areaCoordinates.head.origin, ctx.areaCoordinates.body)
        elseif StageCtl.getCurrent() == "DUPLICATE_AREA" then
            -- 区域复制模式下，以当前摄像机位置为原点绘制复制目标位置
            local cameraX, cameraY, _ = City.getView()
            cameraX, cameraY = Utils.formatCoordinates(cameraX, cameraY)
            Area.drawPolygon(nil, { x = cameraX, y = cameraY }, ctx.areaCoordinates.body)
        end
    end
end

function script:event(_, _, _, event)
    if event == Script.EVENT_TOOL_ENTER then
        initCtx() -- 初始化上下文
        StageCtl.switch("MAIN")
        showMainUi()
    elseif event == Script.EVENT_TOOL_LEAVE then
        ctx.canvas.base:delete()
        if ctx.areaSelector then ctx.areaSelector:destroy() end
        initCtx() -- 通过初始化清除残留数据
        StageCtl.switch("NOT_IN_TOOL")
    end
end

-- Debug
--[[
local function drawDebugInfo()
    if not Global.get("DEBUG_MODE", false) then
        return
    end

    local x = 50
    local y = 100
    local deltaY = 20

    Drawing.reset()

    local entries = { function()
        return string.format("当前阶段: %s", tostring(StageCtl.getCurrent()))
    end, function()
        return string.format("顶点数据版本: %s", tostring(ctx.areaCoordinates.head.version))
    end, function()
        return string.format("草稿数据版本: %s", tostring(ctx.drafts.head.version))
    end, function()
        local x, y
        if flags.isInCity then
            x, y, _ = City.getView()
            x, y = Utils.formatCoordinates(x, y)
        end
        return string.format("格式化后的相机位置: (%s, %s)", x or "?", y or "?")
    end, function()
        return string.format("收集到的建筑草稿计数: %s", #ctx.drafts.body.buildings or "?")
    end, function()
        return string.format("选区原点(几何中心): (%s, %s)", ctx.areaCoordinates.head.origin.x or "?",
            ctx.areaCoordinates.head.origin.y or "?")
    end }

    Drawing.setColor(0, 0, 0)
    Drawing.drawNinePatch(NinePatch.INDICATOR, x - 10, y - 10, 230, deltaY * #entries + 20)
    Drawing.setColor(255, 255, 255)
    for i = 1, #entries do
        Drawing.drawText(entries[i]() or "?", x, y + deltaY * (i - 1))
    end

    Drawing.reset()
end

-- For debugging
function script:overlay()
    drawDebugInfo()
end

]] --

function script:enterCity()
    flags.isInCity = true
end

function script:leaveCity()
    flags.isInCity = false
end
