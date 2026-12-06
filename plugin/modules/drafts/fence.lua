local _M = {}
local Utils = require("/modules/utils.lua")

--[[
  opts: 接受一个表 {
    relativeOrigin = { x = <integer>, y = <integer> } 相对原点
  }
]] --
function _M.get(x, y, opts)
    local x, y = tonumber(x), tonumber(y)
    local isCoordinateValid, checkInfo = Utils.validateCoordinate(x, y)
    if not isCoordinateValid then
        return false, checkInfo
    end

    -- 计算相对坐标
    local relativePosition = { x = nil, y = nil }
    if opts and opts.relativeOrigin then
        relativePosition.x = x - opts.relativeOrigin.x
        relativePosition.y = y - opts.relativeOrigin.y
    end

    local data = {}
    -- 收集 4 个边界的栅栏
    for i = 0, 3 do
        local fence = Tile.getFenceDraft(x, y, i)
        if fence then
            table.insert(data, {
                id = fence:getId(),
                x = x,
                y = y,
                relativeX = relativePosition.x,
                relativeY = relativePosition.y,
                edge = i
            })
        end
    end

    return data, "OK"
end

return _M
