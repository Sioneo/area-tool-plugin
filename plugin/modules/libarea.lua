-- LibArea by Jiuru, Version 1.0
local Area = {}
Area.__index = Area
local names = Array() -- 记录了已经使用了的名字 (self.name)
-- 将要绘制的顶点和选区的坐标
local drawing = {
    list = Array(), -- 存放了将要被绘制选区的名字 (self.name)
    vertices = {},
    origins = {},
    coordinates = {}
}
local isDrawCamera = false                                  -- 是否绘制相机位置
local isIgnoreMaxVertices, isIgnoreMaxPoints = false, false -- 是否忽略 MAX_VERTICES 和 MAX_POINTS 设置的上限

local Locales = {}
-- 内部本地化
local strings = {
    LABEL_CONFIRM = "Confirm[zh]确认",
    LABEL_BACK = "Back[zh]返回"
}
function Locales.getString(key, fallback)
    local raw = strings[key]
    if not raw then return fallback or "??" end
    return TheoTown.translateInline(raw) or fallback or "??"
end

-- 添加新顶点坐标验证的时候使用的退出码的常量表
Area.exitCodes = {
    OK = 0,
    COORD_NOT_NUMBER = 1,
    COORD_NOT_INTEGER = 2,
    COORD_NEGATIVE = 3,
    COORD_TOO_BIG = 4,
    VERTEX_TOO_MANY = 5
}
local Utils = {}
function Utils.validateCoordinate(x, y)
    local x, y = tonumber(x), tonumber(y)
    if not (x and y) then
        return false, "Coordinate provided is not a number", Area.exitCodes.COORD_NOT_NUMBER
    end
    -- 提供的坐标不应该是小数
    if x ~= math.floor(x) or y ~= math.floor(y) then
        return false, "Coordinate provided is not an integer", Area.exitCodes.COORD_NOT_INTEGER
    end
    -- 检查是不是负数
    if x < 0 or y < 0 then
        return false, "Coordinate provided is negative", Area.exitCodes.COORD_NEGATIVE
    end
    -- 检查有没有大于城市大小
    if x >= City.getWidth() or y >= City.getHeight() then
        return false, "Coordinate provided is bigger than the size of current city", Area.exitCodes.COORD_TOO_BIG
    end
    return true, "OK", Area.exitCodes.OK
end

function Utils.formatCoordinates(x, y)
    return math.floor(x + 0.5), math.floor(y + 0.5)
end

-- 辅助函数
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
-- 可选上限保护：超过 MAX_POINTS 就停止并返回 nil
local MAX_POINTS = 65536
function Area.pointsInPolygon(poly)
    local n = #poly

    -- 空选区
    if n == 0 then
        return {}, {}, "empty polygon"
    end

    -- 只有一个点：原点就是它自己，相对坐标就是 (0,0)
    if n == 1 then
        local p = poly[1]
        local origin = {
            x = p.x,
            y = p.y
        }
        return origin, { {
            x = 0,
            y = 0
        } }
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
            if cnt > MAX_POINTS and (not isIgnoreMaxPoints) then
                return nil, nil, "too many points"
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
                if cnt > MAX_POINTS and (not isIgnoreMaxPoints) then
                    return nil, nil, "too many points"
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

    return origin, out, "OK"
end

local MAX_VERTICES = 128
local function buildGUI(opts)
    if not opts.parent then
        return nil, "No parent received!"
    end

    -- 默认值
    local width = opts.width or 300
    local height = opts.height or 60
    local vertices = opts.vertices or {}
    local onUpdate = opts.onUpdate or function(_, _, _, _) end
    local onLeave = opts.onLeave or function() end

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

    -- 添加新顶点按钮
    local confirmNewVertexButton = canvas:addButton {
        x = 0,
        y = 0,
        w = width / 2,
        h = height,
        icon = Icon.OK,
        text = Locales.getString("LABEL_CONFIRM"),
        onClick = function()
            local isCoordinateValid = false
            local info, exitCode

            -- 依据当前摄像机位置添加顶点坐标
            local x, y, _ = City.getView()
            x, y = Utils.formatCoordinates(x, y)

            -- 检查是否达到上限
            if #vertices >= MAX_VERTICES and (not isIgnoreMaxVertices) then
                info = "Max vertices"
                exitCode = Area.exitCodes.VERTEX_TOO_MANY
                goto callback
            end

            -- 检查顶点有效性
            isCoordinateValid, info, exitCode = Utils.validateCoordinate(x, y)
            if not isCoordinateValid then
                goto callback
            end

            table.insert(vertices, {
                x = x,
                y = y
            })
            info = "OK"

            -- 回调
            ::callback::
            onUpdate(vertices, { x = x, y = y }, info, exitCode)
        end
    }

    -- 返回按钮
    local vertexBackToMainButton = canvas:addButton {
        x = width / 2,
        y = 0,
        w = width / 2,
        h = height,
        icon = Icon.PREVIOUS,
        text = Locales.getString("LABEL_BACK"),
        onClick = function()
            onLeave()
        end
    }

    local function show()
        canvas:setVisible(true)
    end

    local function hide()
        canvas:setVisible(false)
    end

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
        show = show,
        hide = hide,
        destroy = destroy
    }, "OK"
end

-- 以上为辅助函数

--[[ opts 接受 {
        parent = <GUI Object>, name = <string>
        x = <integer>, y = <integger>, width = <integer>, height = <integer>,
        vertices = <table>, onUpdate = <function>, onLeave = <function>,
        isDrawPolygon = <boolean>
    }
]] --
function Area.new(opts)
    if not opts then
        return nil, "No opts received!"
    end
    local name = opts.name

    if not name then
        return nil, "No name received!"
    end
    if names:contains(name) then
        return nil, string.format("\"%s\" already exists!")
    end
    if not opts.parent then
        return nil, "No parent received!"
    end

    -- 开始构建新实例
    local vertices = opts.vertices or {}
    -- 构建 metatable
    local self = setmetatable({
        name = name,
        _isDestroyed = false,
        _isDrawPolygon = opts.isDrawPolygon or false,
        _vertices = vertices,
        _origin = { x = 0, y = 0 },
        _coordinates = {}
    }, Area)

    -- 构建 GUI 界面
    local gui, err = buildGUI {
        parent = opts.parent,
        x = opts.x or 0,
        y = opts.y or 0,
        width = opts.width or 300,
        height = opts.height or 60,
        vertices = vertices,
        onUpdate = function(vertices, cameraCoordinate, info, exitCode)
            self._vertices = vertices
            local origin, coords = Area.pointsInPolygon(vertices)
            if origin and coords then
                self._origin, self._coordinates = origin, coords
                self:updateDrawing()
            else
                self:resetDrawing() -- 获取到异常数值时重置绘制选区
            end
            if opts.onUpdate then
                opts.onUpdate(vertices, cameraCoordinate, info, exitCode)
            end
        end,
        onLeave = opts.onLeave or function() end
    }
    if not gui then
        return nil, err
    end
    names:add(name)
    self._gui = gui

    -- 如果传入了顶点就自动计算一次选区
    local origin, coords = Area.pointsInPolygon(vertices)
    if origin and coords then
        self._origin, self._coordinates = origin, coords
        self:updateDrawing()
    else
        self._origin, self._coordinates = { x = 0, y = 0 }, {} -- 有异常时直接赋值安全值
    end

    -- 构建时检查 self._isDrawPolygon, 如果为真就自动挂载
    if self._isDrawPolygon then
        self:mountDrawing()
    end


    return self, "OK"
end

-- 返回是否已经摧毁
function Area:isDestroyed()
    return self._isDestroyed
end

-- 显示 UI 界面
function Area:show()
    if not self._gui or self._isDestroyed then
        return false
    end
    self._gui.show()
    return true
end

-- 隐藏 UI 界面
function Area:hide()
    if not self._gui or self._isDestroyed then
        return false
    end
    self._gui.hide()
    return true
end

-- 返回顶点
function Area:getVertices()
    return self._vertices
end

-- 返回坐标原点
function Area:getOrigin()
    return self._origin
end

-- 返回坐标
function Area:getCoordinates()
    return self._coordinates
end

-- 返回选区(坐标原点 + 坐标)
function Area:getPolygon()
    return self._origin, self._coordinates
end

-- 摧毁当前选择器
function Area:destroy()
    if not self._gui or self._isDestroyed then
        return false
    end
    self:unmountDrawing()
    names:remove(self.name)
    self._gui.destroy()
    self._gui = nil
    self._isDestroyed = true
    return true
end

-- 将选区挂载到绘制列表中
function Area:mountDrawing()
    drawing.list:add(self.name)
    self:updateDrawing()
end

-- 更新绘制列表中的的选区
function Area:updateDrawing()
    if not drawing.list:contains(self.name) then return end
    drawing.vertices[self.name] = self._vertices
    drawing.coordinates[self.name] = self._coordinates
    drawing.origins[self.name] = self._origin
end

-- 重置绘制列表中的选区
function Area:resetDrawing()
    if not drawing.list:contains(self.name) then return end
    drawing.vertices[self.name] = {}
    drawing.coordinates[self.name] = {}
    drawing.origins[self.name] = { x = 0, y = 0 }
end

-- 将选区从绘制列表中去挂载
function Area:unmountDrawing()
    drawing.list:remove(self.name)
    drawing.vertices[self.name] = nil
    drawing.coordinates[self.name] = nil
    drawing.origins[self.name] = nil
end

-- 设置是否绘制选区
function Area:setDrawPolygon(state)
    local state = (state or false) and true
    self._isDrawPolygon = state

    if state then
        -- 把选区数据挂载上去，实时绘制
        self:mountDrawing()
    else
        -- 去挂载
        self:unmountDrawing()
    end
end

-- 以下设置的是全局状态
-- 设置是否绘制摄像机位置
function Area.setDrawCamera(state)
    isDrawCamera = (state or false) and true
end

-- 设置是否忽略定点数设置
function Area.setIgnoreMaxVertices(state)
    isIgnoreMaxVertices = (state or false) and true
end

-- 设置是否忽略选区坐标数限制
function Area.setIgnoreMaxPoints(state)
    isIgnoreMaxPoints = (state or false) and true
end

-- 以下是自管理的选区绘制逻辑
-- 选区绘制会重复从 drawing.coordinates 中遍历，并绘制其中提供的坐标
-- 这个方法只会绘制区域选择阶段的选区，如果想要一直绘制选区的话，使用手动提供选区坐标的 Area.drawPolygon()
function Area.draw()
    Drawing.reset()
    -- 绘制相机位置
    if isDrawCamera then
        local x, y, _ = City.getView()
        x, y = Utils.formatCoordinates(x, y)
        local isValid, _, _ = Utils.validateCoordinate(x, y)
        if isValid then
            Drawing.setTile(x, y)
            Drawing.drawTileFrame(Icon.TOOLMARK + 21)
        end
    end
    -- 绘制选区
    if not next(drawing.coordinates) then goto vertices end -- 没有的选区的直接去画顶点
    for name, polygon in pairs(drawing.coordinates) do
        local origin = drawing.origins[name]
        if not origin then goto continue end
        for i = 1, #polygon do
            local x = origin.x + polygon[i].x
            local y = origin.y + polygon[i].y
            local isValid, _, _ = Utils.validateCoordinate(x, y)
            if isValid then
                Drawing.setTile(x, y)
                Drawing.drawTileFrame(Icon.TOOLMARK + 19)
            end
        end
        ::continue::
    end

    ::vertices::                                     -- 绘制顶点
    if not next(drawing.vertices) then goto done end -- 空表直接 return
    for _, vertices in pairs(drawing.vertices) do
        for i = 1, #vertices do
            local x, y = vertices[i].x, vertices[i].y
            local isValid, _, _ = Utils.validateCoordinate(x, y)
            if isValid then
                Drawing.setTile(x, y)
                Drawing.drawTileFrame(Icon.TOOLMARK + 17)
            end
        end
    end

    ::done::
    Drawing.reset()
end

-- 提供普遍的选区绘制服务，而不是仅限于实例的
function Area.drawPolygon(vertices, origin, coordinates, isDrawCam)
    Drawing.reset()
    -- 绘制相机位置
    if isDrawCam then
        local x, y, _ = City.getView()
        x, y = Utils.formatCoordinates(x, y)
        local isValid, _, _ = Utils.validateCoordinate(x, y)
        if isValid then
            Drawing.setTile(x, y)
            Drawing.drawTileFrame(Icon.TOOLMARK + 21)
        end
    end
    -- 绘制选区
    if not (origin and coordinates) then goto vertices end
    for i = 1, #coordinates do
        local x = origin.x + coordinates[i].x
        local y = origin.y + coordinates[i].y
        local isValid, _, _ = Utils.validateCoordinate(x, y)
        if isValid then
            Drawing.setTile(x, y)
            Drawing.drawTileFrame(Icon.TOOLMARK + 19)
        end
    end

    ::vertices:: -- 绘制顶点
    if vertices then
        for i = 1, #vertices do
            local x, y = vertices[i].x, vertices[i].y
            local isValid, _, _ = Utils.validateCoordinate(x, y)
            if isValid then
                Drawing.setTile(x, y)
                Drawing.drawTileFrame(Icon.TOOLMARK + 17)
            end
        end
    end

    Drawing.reset()
end

return Area
