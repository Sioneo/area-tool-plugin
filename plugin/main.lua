local flags = {
    isInCity = false
}
local DEBUG_MODE = true
local ITEM_HEIGHT = 30
local Log = require("./modules/log.lua")
local Locales = require("./locales.lua")
local Area = require("./modules/area.lua")
local AreaStatFormatter = require("./modules/area-stats-formatter.lua")
local Collector = require("./modules/collector.lua")
if DEBUG_MODE then
    Log.info("Debug mode is on", Log.sources.MAIN)
end
local ctx
-- 初始化上下文
local function initCtx()
    ctx = {
        root = nil,
        canvas = {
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

        drafts = { head = { version = 0 }, body = { buildings = {} } } -- 收集到的草稿信息
    }
    Log.info("Context initialized", Log.sources.MAIN)
end
initCtx()

-- 刷新（计算）选区内坐标的函数
local function refreshSelectedCoordinates()
    ctx.areaCoordinates.head.origin, ctx.areaCoordinates.body = Area.pointsInPolygon(ctx.vertices)
    ctx.areaCoordinates.head.version = ctx.areaCoordinates.head.version + 1
end

-- 校验 ctx.drafts.head.version 草稿信息选区版本 和 ctx.areaCoordinates.head.version 目前选区版本 是否一致的辅助函数
local function isDraftsVersionLatest()
    return ctx.drafts.head.version == ctx.areaCoordinates.head.version
end

-- 阶段 (Stage) 控制
local StageCtl = {
    current = "NOT_IN_TOOL",
    stages = {
        ["NOT_IN_TOOL"] = {
            callback = {}
        },
        ["MAIN"] = {
            callback = {
                default = function()
                    if ctx.canvas.main then ctx.canvas.main:setVisible(true) end
                end
            }
        },
        ["NEW_VERTEX"] = {
            callback = {
                default = function()
                    ctx.canvas.main:setVisible(false)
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
    for name, func in pairs(StageCtl.stages[StageCtl.current].callback) do
        -- Log.info(string.format("Running callback function %s...", tostring(name)), Log.sources.STAGE_CTL)
        func()
        -- Log.info(string.format("Running callback function %s... done", tostring(name)), Log.sources.STAGE_CTL)
    end
    return true
end

function StageCtl.getCurrent()
    return StageCtl.current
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

    -- 创建主画布

    -- For debugging
    -- local flagOnDrawLog = false
    -- Log.info(string.format("flagOnDrawLog: %s", tostring(flagOnDrawLog)), Log.sources.MAIN)
    ctx.canvas.main = ctx.root:addCanvas {
        x = canvasCoordinate.x,
        y = canvasCoordinate.y,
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
        icon = Icon.OK,
        text = Locales.getString("main.label.add.a.vertex"),
        onClick = function()
            StageCtl.switch("NEW_VERTEX")
            local areaSelector
            areaSelector = Area.createAreaSelector {
                parent = ctx.root,
                x = canvasCoordinate.x,
                y = canvasCoordinate.y,
                height = BACKGROUND_HEIGHT,
                width = BACKGROUND_WIDTH,
                vertices = ctx.vertices,
                onUpdate = function(vertices)
                    ctx.vertices = vertices
                    refreshSelectedCoordinates()
                end,
                onLeave = function()
                    areaSelector.destroy()
                    StageCtl.switch("MAIN")
                end
            }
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
                w = clientWidth / 3,
                h = clientHeight,
                title = Locales.getString("main.dialog.title.vertex.list")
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
                    local label = entry:addLabel {
                        text = string.format("(%s, %s)", tostring(ctx.vertices[i].x), tostring(ctx.vertices[i].y)),
                        width = -30
                    }
                    local cmd = entry:addButton {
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
        icon = Icon.DENSITY,
        onClick = function()
            if not isDraftsVersionLatest() then
                Log.info("Different Coordinates version, collecting new drafts", Log.sources.MAIN)
                ctx.drafts = Collector.collectDrafts(ctx.areaCoordinates, {
                    buildings = true
                })
            else
                Log.info("Same Coordinates version, using previous data", Log.sources.MAIN)
            end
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

    local helpButton = ctx.canvas.main:addButton {
        w = BACKGROUND_WIDTH / 2,
        h = ITEM_HEIGHT,
        x = BACKGROUND_WIDTH / 2,
        y = ITEM_HEIGHT,
        text = Locales.getString("universe.label.help"),
        icon = Icon.ABOUT,
        onClick = function()
        end
    }
end

-- function script:tap(x, y, _, _)
--     if StageCtl.getCurrent ~= "NOT_IN_TOOL" then
--
--     end
-- end

function script:update()
    -- 在添加新顶点时高亮显示摄像机位置
    if StageCtl.getCurrent() == "NEW_VERTEX" then
        local x, y, _ = City.getView()
        x, y = Area.formatCoordinates(x, y)
        Drawing.setTile(x, y)
        Drawing.drawTileFrame(Icon.TOOLMARK + 21)
    end
    if #ctx.areaCoordinates.body > 0 and StageCtl.getCurrent() ~= "NOT_IN_TOOL" then
        -- 绘制选区
        for i = 1, #ctx.areaCoordinates.body do
            Drawing.setTile(ctx.areaCoordinates.head.origin.x + ctx.areaCoordinates.body[i].x,
                ctx.areaCoordinates.head.origin.y + ctx.areaCoordinates.body[i].y)
            Drawing.drawTileFrame(Icon.TOOLMARK + 19)
        end
        -- 绘制顶点
        for i = 1, #ctx.vertices do
            Drawing.setTile(ctx.vertices[i].x, ctx.vertices[i].y)
            Drawing.drawTileFrame(Icon.TOOLMARK + 17)
        end
    end
end

function script:event(_, _, _, event)
    if event == Script.EVENT_TOOL_ENTER then
        StageCtl.switch("MAIN")
        initCtx() -- 初始化上下文
        showMainUi()
    elseif event == Script.EVENT_TOOL_LEAVE then
        ctx.canvas.main:delete()
        initCtx() -- 通过初始化清除残留数据
        StageCtl.switch("NOT_IN_TOOL")
    end
end

-- Debug
local function drawDebugInfo()
    if not DEBUG_MODE then
        return
    end

    local x = 50
    local y = 100
    local deltaY = 20

    Drawing.reset()

    local entries = { function()
        return string.format("StageCtl.current: %s", tostring(StageCtl.getCurrent()))
    end, function()
        return string.format("ctx.root: %s", ctx.root and "VALID" or "NULL")
    end, function()
        return string.format("ctx.canvas.main: %s", ctx.canvas.main and "VALID" or "NULL")
    end, function()
        return string.format("ctx.areaCoordinates.head.version: %s", tostring(ctx.areaCoordinates.head.version))
    end, function()
        return string.format("ctx.drafts.head.version: %s", tostring(ctx.drafts.head.version))
    end, function()
        local x, y
        if flags.isInCity then
            x, y, _ = City.getView()
            x, y = Area.formatCoordinates(x, y)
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

function script:enterCity()
    flags.isInCity = true
end

function script:leaveCity()
    flags.isInCity = false
end

-- For debugging
function script:overlay()
    drawDebugInfo()
end
