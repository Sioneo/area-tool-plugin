local Utils = require("/modules/utils.lua")
local _M = {}

--[[
  opts: 接受一个表 {
    relativeOrigin = { x = <integer>, y = <integer> } 相对原点
  }
]]--
function _M.get(x, y, opts)
    local x, y = tonumber(x), tonumber(y)
    local isCoordinateValid, checkInfo = Utils.validateCoordinate(x, y)
    if not isCoordinateValid then
        return false, checkInfo
    end
    local tree = Tile.getTreeDraft(x, y)

    -- 计算相对坐标
    local relativePosition = { x = nil, y = nil }
    if opts and opts.relativeOrigin then
        relativePosition.x = x - opts.relativeOrigin.x 
        relativePosition.y = y - opts.relativeOrigin.y
    end

    if not tree then
        return false, string.format("There is not a tree at (%s, %s)", tostring(x), tostring(y))
    end

    return {
        id = tree:getId(),
        frame = Tile.getTreeFrame(x, y),
        relativeX = relativePosition.x,
        relativeY = relativePosition.y,
        x = x,
        y = y
    }, "OK"
end

return _M