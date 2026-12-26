local _M = {}
local Utils = require("/modules/utils.lua")

-- 返回某一个格子的区域信息
--[[
  opts: 接受一个表 {
    relativeOrigin = { x = <integer>, y = <integer> } 相对原点
  }
]] --
function _M.get(x, y, opts)
    local x, y = tonumber(x), tonumber(y);
    local isCoordinateValid, checkInfo = Utils.validateCoordinate(x, y)
    if not isCoordinateValid then
        return false, checkInfo
    end

    local zone = Tile.getZoneDraft(x, y)

    -- 计算相对坐标
    local relativePosition = { x = nil, y = nil }
    if opts and opts.relativeOrigin then
        relativePosition.x = x - opts.relativeOrigin.x
        relativePosition.y = y - opts.relativeOrigin.y
    end

    if not zone then
        return false, string.format("There is not a zone at (%d, %d)", x, y)
    end

    return {
        id = zone:getId(),
        relativeX = relativePosition.x,
        relativeY = relativePosition.y,
        x = x,
        y = y
    }, "OK"
end

return _M
