local _M = {}
local Locales = require("./locales.lua")
local Log = require("./modules/log.lua")
local Utils = require("/modules/utils.lua")
local Global = require("/global.lua")
local ITEM_HEIGHT = Global.get("ITEM_HEIGHT", 30)

local function gcd(a, b)
    while b ~= 0 do
        a, b = b, a % b
    end
    return a
end

-- 计算选区内的坐标
-- 返回：
--   origin: { x = <int>, y = <int> }   选区几何中心（整数）
--   relPoints: { {x=<int>, y=<int>}, ... }  各点相对于 origin 的坐标
-- 入参 poly 的每个元素是 { x = ..., y = ... }
-- 可选上限保护：超过 limit 就停止并返回 nil
function _M.pointsInPolygon(poly, limit)
    limit = limit or 20000
    local n = #poly

    -- 空选区
    if n == 0 then
        return nil, "empty polygon"
    end

    -- 只有一个点：原点就是它自己，相对坐标就是 (0,0)
    if n == 1 then
        local p = poly[1]
        local origin = {
            x = p.x,
            y = p.y
        }
        return origin, {{
            x = 0,
            y = 0
        }}
    end

    -- 计算包围盒
    local ymax, ymin = -math.huge, math.huge
    local xmax, xmin = -math.huge, math.huge
    for i = 1, n do
        local px, py = poly[i].x, poly[i].y
        if py > ymax then
            ymax = py
        end
        if py < ymin then
            ymin = py
        end
        if px > xmax then
            xmax = px
        end
        if px < xmin then
            xmin = px
        end
    end

    -- 几何中心（取整）
    local origin = {
        x = math.floor((xmin + xmax) / 2 + 0.5),
        y = math.floor((ymin + ymax) / 2 + 0.5)
    }
    local ox, oy = origin.x, origin.y

    local out, cnt = {}, 0

    -- 边界
    for i = 1, n do
        local x1, y1 = poly[i].x, poly[i].y
        local x2, y2 = poly[i % n + 1].x, poly[i % n + 1].y
        local dx, dy = x2 - x1, y2 - y1
        local g = gcd(math.abs(dx), math.abs(dy))
        local sx, sy = math.floor(dx / g), math.floor(dy / g)
        for _ = 1, g do
            cnt = cnt + 1
            if cnt > limit then
                return nil, "too many points"
            end
            out[cnt] = {
                x = x1 - ox,
                y = y1 - oy
            }
            x1, y1 = x1 + sx, y1 + sy
        end
    end

    -- 内部扫描
    local xs = {}
    for y = ymin, ymax do
        local m = 0
        for i = 1, n do
            local p1, p2 = poly[i], poly[i % n + 1]
            local x1, y1, x2, y2 = p1.x, p1.y, p2.x, p2.y
            if y1 ~= y2 and y >= (y1 < y2 and y1 or y2) and y < (y1 < y2 and y2 or y1) then
                m = m + 1
                xs[m] = x1 + (y - y1) * (x2 - x1) / (y2 - y1)
            end
        end
        for i = 2, m do
            local v, j = xs[i], i - 1
            while j >= 1 and xs[j] > v do
                xs[j + 1] = xs[j];
                j = j - 1
            end
            xs[j + 1] = v
        end
        for k = 1, m - 1, 2 do
            for x = math.floor(xs[k]) + 1, math.ceil(xs[k + 1]) - 1 do
                cnt = cnt + 1
                if cnt > limit then
                    return nil, "too many points"
                end
                out[cnt] = {
                    x = x - ox,
                    y = y - oy
                }
            end
        end
        for i = 1, m do
            xs[i] = nil
        end
    end

    return origin, out
end

-- 解耦出来的区域选择器模块，采取函数表设计
-- opts: 接受一个表 
--[[ 
    { parent = <GUI Object>, 
     x = <int>, y = <int>, height = <int>, width = <int>, 
     onUpdate = <function>, onLeave = <function>,
     vertices = <table> 允许传入现有顶点
    }
]]
local MAX_VERTICES = 128
function _M.createAreaSelector(opts)
    if not opts.parent then
        Log.error("No parent received!", Log.sources.AREA_SELECTOR)
        return
    end

    -- 默认值 
    local width = opts.width or 300
    local height = opts.height or 60
    local vertices = opts.vertices or {}
    local onUpdate = opts.onUpdate or function(_) end
    local onLeave = opts.onLeave or function() end

    local canvas = opts.parent:addCanvas{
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

    -- 添加新顶点按钮
    local confirmNewVertexButton = canvas:addButton{
        x = 0,
        y = 0,
        w = width / 2,
        h = ITEM_HEIGHT,
        icon = Icon.OK,
        text = Locales.getString("universe.label.confirm"),
        onClick = function()
            -- 添加新顶点
            if #vertices >= MAX_VERTICES then
                Debug.toast(string.format(Locales.getString("main.toast.max.vertex"), tostring(MAX_VERTICES)))
                return
            end
            -- 依据当前摄像机位置添加顶点坐标
            local x, y, _ = City.getView()
            x, y = Utils.formatCoordinates(x, y)
            -- 检查顶点有效性
            local isCoordinateValid, _, exitCode = Utils.validateCoordinate(x, y)
            if not isCoordinateValid then
                if exitCode == 3 or exitCode == 4 then
                    Debug.toast(
                        string.format(
                            Locales.getString("main.toast.invalid.vertex"),
                            x, y
                        )
                    )
                else
                    Debug.toast("Failed to add vertex, exit code: " .. tonumber(exitCode))
                end
                return
            end
            table.insert(vertices, {
                x = x,
                y = y
            })
            Log.info(string.format("Added new vertex (%s, %s)", x, y), Log.sources.MAIN)
            Debug.toast(string.format(Locales.getString("main.toast.new.vertex"), x, y))

            -- 回调
            onUpdate(vertices)
        end
    }

    -- 返回按钮
    local vertexBackToMainButton = canvas:addButton{
        x = width / 2,
        y = 0,
        w = width / 2,
        h = ITEM_HEIGHT,
        icon = Icon.PREVIOUS,
        text = Locales.getString("universe.label.back"),
        onClick = function()
            onLeave()
        end
    }

    local function destroy()
        -- 销毁创建的元素
        if confirmNewVertexButton then confirmNewVertexButton:delete() end
        confirmNewVertexButton = nil
        if vertexBackToMainButton then vertexBackToMainButton:delete() end
        vertexBackToMainButton = nil
        if canvas then canvas:delete() end
        canvas = nil
        vertices = nil
    end

    return {
        destroy = destroy
    }
end

return _M
