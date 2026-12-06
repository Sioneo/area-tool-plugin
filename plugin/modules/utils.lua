local _M = {}

-- 检查一个坐标和有效性
-- 返回: 结果 <boolean>, 信息 <string>, 退出代码 <integer>
function _M.validateCoordinate(x, y)
    local x, y = tonumber(x), tonumber(y)
    if not (x and y) then
        return false, "Coordinate provided is not a number", 1
    end
    -- 提供的坐标不应该是小数
    if x ~= math.floor(x) or y ~= math.floor(y) then
        return false, "Coordinate provided is not an integer", 2
    end
    -- 检查是不是负数
    if x < 0 or y < 0 then
        return false, "Coordinate provided is negative", 3
    end
    -- 检查有没有大于城市大小
    if x >= City.getWidth() or y >= City.getHeight() then
        return false, "Coordinate provided is bigger than the size of current city", 4
    end
    return true, "OK", 0
end

-- 由于 City.getView() 返回的摄像机位置与实际格子位置存在偏差，使用此函数格式化坐标以避免插件不同地方坐标不一致
-- 目前的格式化行为是四舍五入
function _M.formatCoordinates(x, y)
    return math.floor(x + 0.5), math.floor(y + 0.5)
end

--- 将 JSON 字符串美化（pretty-print）
--- @param json string 原始 JSON 文本
--- @param indent string|number 缩进单位，默认两个空格；传数字表示空格数
--- @return string 美化后的 JSON
function _M.prettyJson(json, indent)
    -- 处理缩进参数
    if type(indent) == "number" then
        indent = string.rep(" ", indent)
    elseif type(indent) ~= "string" then
        indent = "  "
    end

    local out = {}          -- 输出片段
    local level = 0         -- 当前缩进层级
    local inString = false  -- 是否在字符串内
    local escaped = false   -- 上一个字符是否是未配对的转义符
    local i, n = 1, #json

    local function newline()
        out[#out + 1] = "\n"
        out[#out + 1] = string.rep(indent, level)
    end

    while i <= n do
        local c = json:sub(i, i)

        if inString then
            out[#out + 1] = c
            if escaped then
                escaped = false
            elseif c == "\\" then
                escaped = true
            elseif c == '"' then
                inString = false
            end
        else
            if c == '"' then
                inString = true
                out[#out + 1] = c
            elseif c == "{" or c == "[" then
                out[#out + 1] = c
                -- 看下一个非空白字符是否是闭合符，避免空对象/数组换行
                local j = i + 1
                while j <= n and json:sub(j, j):match("%s") do j = j + 1 end
                local nextc = json:sub(j, j)
                local close = (c == "{") and "}" or "]"
                if nextc ~= close then
                    level = level + 1
                    newline()
                end
            elseif c == "}" or c == "]" then
                -- 回退缩进，若前面不是开括号则换行
                local j = i - 1
                while j >= 1 and json:sub(j, j):match("%s") do j = j - 1 end
                local prevc = json:sub(j, j)
                local open = (c == "}") and "{" or "["
                if prevc ~= open then
                    level = level - 1
                    newline()
                end
                out[#out + 1] = c
            elseif c == "," then
                out[#out + 1] = c
                newline()
            elseif c == ":" then
                out[#out + 1] = c
                out[#out + 1] = " "
            elseif c:match("%s") then
                -- 结构外的空白丢弃，交给我们的换行/缩进控制
            else
                out[#out + 1] = c
            end
        end
        i = i + 1
    end

    return table.concat(out)
end

return _M