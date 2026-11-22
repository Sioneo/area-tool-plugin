local _M = {}

local function gcd(a, b) while b ~= 0 do a, b = b, a % b end return a end

-- 由于 City.getView() 返回的摄像机位置与实际格子位置存在偏差，使用此函数格式化坐标以避免插件不同地方坐标不一致
-- 目前的格式化行为是四舍五入
function _M.formatCoordinates(x, y)
    return math.floor(x + 0.5), math.floor(y + 0.5)
end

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
        local origin = { x = p.x, y = p.y }
        return origin, { { x = 0, y = 0 } }
    end

    -- 计算包围盒
    local ymax, ymin = -math.huge, math.huge
    local xmax, xmin = -math.huge, math.huge
    for i = 1, n do
        local px, py = poly[i].x, poly[i].y
        if py > ymax then ymax = py end
        if py < ymin then ymin = py end
        if px > xmax then xmax = px end
        if px < xmin then xmin = px end
    end

    -- 几何中心（取整）
    local origin = {
        x = math.floor((xmin + xmax) / 2 + 0.5),
        y = math.floor((ymin + ymax) / 2 + 0.5),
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
            if cnt > limit then return nil, "too many points" end
            out[cnt] = { x = x1 - ox, y = y1 - oy }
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
            while j >= 1 and xs[j] > v do xs[j + 1] = xs[j]; j = j - 1 end
            xs[j + 1] = v
        end
        for k = 1, m - 1, 2 do
            for x = math.floor(xs[k]) + 1, math.ceil(xs[k + 1]) - 1 do
                cnt = cnt + 1
                if cnt > limit then return nil, "too many points" end
                out[cnt] = { x = x - ox, y = y - oy }
            end
        end
        for i = 1, m do xs[i] = nil end
    end

    return origin, out
end

return _M