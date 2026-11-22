local flags = {
    isInCity = false
}
local DEBUG_MODE = true
local ITEM_HEIGHT = 30
local MAX_VERTEXS = 128
local Log = require("./modules/log.lua")
local Locales = require("./locales.lua")
local Area = require("./modules/area.lua")
if DEBUG_MODE then
    Log.info("Debug mode is on", Log.sources.MAIN)
end
local ctx
-- 初始化上下文
local function initCtx()
    ctx = {
        root = nil,
        canvas = {
            main = nil,
            newVertex = nil
        },
        vertices = {}, -- 暂存添加的顶点坐标
        areaCoordinates = {
            head = {
                origin = {
                    x = nil,
                    y = nil
                }
            },
            body = {}
        }, -- 计算出的选区的坐标
        -- body 内存储的是相对于 head.origin 的相对坐标

        drafts = {} -- 收集到的草稿信息
    }
    Log.info("Context initialized", Log.sources.MAIN)
end
initCtx()

-- 刷新（计算）选区内坐标的函数
local function refreshSelectedCoordinates()
    ctx.areaCoordinates.head.origin, ctx.areaCoordinates.body = Area.pointsInPolygon(ctx.vertices)
end

-- 用于画布的辅助函数表
local CanvasCtl = {
    -- 隐藏全部画布的辅助函数
    hideAll = function()
        for key, value in pairs(ctx.canvas) do
            if value then
                value:setVisible(false)
            else
                Log.warn(string.format("Tried to hide a non existing canvas (nil) %s", key), Log.sources.MAIN)
            end
        end
        Log.info("Hid all canvas", Log.sources.CANVAS_CTL)
    end,
    -- 将全部画布从上下文 ctx 去挂载
    unmountAll = function(self)
        for key, _ in pairs(ctx.canvas) do
            ctx.canvas[key] = nil
        end
        Log.info("Unmounted all canvas", Log.sources.CANVAS_CTL)
    end,
    -- 将全部画布删除
    deleteAll = function(self)
        for key, value in pairs(ctx.canvas) do
            if value then
                value:delete()
                ctx.canvas[key] = nil -- 顺便去挂载以避免有残骸
            end
        end
        Log.info("Deleted all canvas", Log.sources.CANVAS_CTL)
    end
}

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
                    CanvasCtl.hideAll()
                    if ctx.canvas.main then
                        ctx.canvas.main:setVisible(true)
                    end
                end
            }
        },
        ["NEW_VERTEX"] = {
            callback = {
                default = function()
                    CanvasCtl.hideAll()
                    if ctx.canvas.newVertex then
                        ctx.canvas.newVertex:setVisible(true)
                    end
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
    Log.info("Running callback functions...", Log.sources.STAGE_CTL)
    for name, func in pairs(StageCtl.stages[StageCtl.current].callback) do
        Log.info(string.format("Running callback function %s...", tostring(name)), Log.sources.STAGE_CTL)
        func()
        Log.info(string.format("Running callback function %s... done", tostring(name)), Log.sources.STAGE_CTL)
    end
    return true
end
function StageCtl.getCurrent()
    return StageCtl.current
end

local function showMainUi()
    ctx.root = GUI.getRoot() -- 每次创建 UI 都获取最新 root
    Log.info("ctx.root updated", Log.sources.MAIN)
    local clientWidth, clientHeight = ctx.root:getClientWidth(), ctx.root:getClientHeight()
    local BACKGROUND_WIDTH, BACKGROUND_HEIGHT = 300, ITEM_HEIGHT * 2
    local EDGE_PADDING = 20

    local canvasCoordinate = {
        x = clientWidth - (BACKGROUND_WIDTH + EDGE_PADDING),
        y = clientHeight - (BACKGROUND_HEIGHT + EDGE_PADDING)
    }

    -- 创建主画布

    -- For debugging
    -- local flagOnDrawLog = false 
    -- Log.info(string.format("flagOnDrawLog: %s", tostring(flagOnDrawLog)), Log.sources.MAIN)
    ctx.canvas.main = ctx.root:addCanvas{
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
    local newVertexButton = ctx.canvas.main:addButton{
        x = 0,
        y = 0,
        w = BACKGROUND_WIDTH / 2,
        h = ITEM_HEIGHT,
        icon = Icon.OK,
        text = Locales.getString("main.LABEL_ADD_A_VERTEX"),
        onClick = function()
            StageCtl.switch("NEW_VERTEX")
        end
    }

    -- 顶点列表按钮
    local vertexListButton = ctx.canvas.main:addButton{
        x = BACKGROUND_WIDTH / 2,
        y = 0,
        w = BACKGROUND_WIDTH / 2,
        h = ITEM_HEIGHT,
        icon = Icon.MAP,
        text = Locales.getString("main.LABEL_VERTEX_LIST"),
        onClick = function()
            local dialog = GUI.createDialog {
                w = clientWidth / 3,
                h = clientHeight,
                title = Locales.getString("main.DIALOG_TITLE_VERTEX_LIST")
            }

            local function buildList()
                local vertexListBox = dialog.content:addListBox{
                    x = 10,
                    y = 10,
                    width = -10,
                    height = -10
                }
                for i = 1, #ctx.vertices do
                    local entry = vertexListBox:addCanvas{
                        h = ITEM_HEIGHT
                    }
                    local label = entry:addLabel{
                        text = string.format("(%s, %s)", tostring(ctx.vertices[i].x), tostring(ctx.vertices[i].y)),
                        width = -30
                    }
                    local cmd = entry:addButton{
                        x = -35,
                        width = ITEM_HEIGHT,
                        icon = Icon.CANCEL,
                        onClick = function()
                            local x, y = ctx.vertices[i].x, ctx.vertices[i].y -- 暂存一下给后面 toast 用
                            table.remove(ctx.vertices, i)
                            refreshSelectedCoordinates() -- 刷新选区

                            -- 重新构建列表
                            vertexListBox:delete()
                            buildList()

                            Debug.toast(string.format(Locales.getString("main.TOAST_REMOVE_VERTEX"), x, y))
                        end
                    }
                end
            end
            buildList()
        end
    }

    -- 新顶点画布
    ctx.canvas.newVertex = ctx.root:addCanvas{
        x = canvasCoordinate.x,
        y = canvasCoordinate.y,
        w = BACKGROUND_WIDTH,
        h = BACKGROUND_HEIGHT,
        onDraw = function(self, x, y, width, height)
            Drawing.reset()
            Drawing.drawNinePatch(NinePatch.INDICATOR, x, y, width, height)
            Drawing.reset()
        end
    }
    ctx.canvas.newVertex:setTouchThrough(true)
    ctx.canvas.newVertex:setVisible(false) -- 隐藏

    -- 添加新顶点按钮
    local confirmNewVertexButton = ctx.canvas.newVertex:addButton{
        x = 0,
        y = 0,
        w = BACKGROUND_WIDTH / 2,
        h = ITEM_HEIGHT,
        icon = Icon.OK,
        text = Locales.getString("universe.LABEL_CONFIRM"),
        onClick = function()
            -- 添加新顶点
            if #ctx.vertices >= MAX_VERTEXS then
                Debug.toast(string.format(Locales.getString("main.TOAST_MAX_VERTEX"), tostring(MAX_VERTEXS)))
                return
            end
            local x, y, _ = City.getView()
            x, y = Area.formatCoordinates(x, y)
            table.insert(ctx.vertices, {
                x = x,
                y = y
            })
            Log.info(string.format("Added new vertex (%s, %s)", x, y), Log.sources.MAIN)
            Debug.toast(string.format(Locales.getString("main.TOAST_NEW_VERTEX"), x, y))

            -- 计算选区内的坐标
            refreshSelectedCoordinates()
        end
    }

    -- 返回按钮
    local vertexBackToMainButton = ctx.canvas.newVertex:addButton{
        x = BACKGROUND_WIDTH / 2,
        y = 0,
        w = BACKGROUND_WIDTH / 2,
        h = ITEM_HEIGHT,
        icon = Icon.PREVIOUS,
        text = Locales.getString("universe.LABEL_BACK"),
        onClick = function()
            StageCtl.switch("MAIN")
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
        CanvasCtl.deleteAll() -- 退出工具时删除全部画布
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

    local entries = {function()
        return string.format("StageCtl.current: %s", tostring(StageCtl.getCurrent()))
    end, function()
        return string.format("ctx.root: %s", ctx.root and "VALID" or "NULL")
    end, function()
        return string.format("ctx.canvas.main: %s", ctx.canvas.main and "VALID" or "NULL")
    end, function()
        return string.format("ctx.canvas.newVertex: %s", ctx.canvas.newVertex and "VALID" or "NULL")
    end, function()
        return string.format("ctx.vertices: %s", tostring(Runtime.toJson(ctx.vertices)) or "?")
    end, function()
        local x, y
        if flags.isInCity then
            x, y, _ = City.getView()
        end
        return string.format("相机位置: (%s, %s)", x or "?", y or "?")
    end, function()
        local x, y
        if flags.isInCity then
            x, y, _ = City.getView()
            x, y = Area.formatCoordinates(x, y)
        end
        return string.format("格式化后的相机位置: (%s, %s)", x or "?", y or "?")
    end, function()
        return string.format("选区坐标计数: %s", #ctx.areaCoordinates.body or "?")
    end, function()
        return string.format("选区原点(几何中心): (%s, %s)", ctx.areaCoordinates.head.origin.x or "?",
            ctx.areaCoordinates.head.origin.y or "?")
    end}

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
