local Utils = require("/modules/utils.lua")
local _M = {}

-- 返回某一位置建筑的详细信息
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
    local building = Tile.getBuilding(x, y)
    if not building then
        return false, string.format("There is not a building at (%s, %s)", tostring(x), tostring(y))
    end

    local absolutePosition = { x = building:getX(), y = building:getY() }
    local relativePosition = { x = nil, y = nil }
    -- 计算相对坐标
    if opts and opts.relativeOrigin then
        relativePosition.x = absolutePosition.x - opts.relativeOrigin.x 
        relativePosition.y = absolutePosition.y - opts.relativeOrigin.y
    end

    local draft = Tile.getBuildingDraft(x, y)

    return {
        id = building:getId(),
        -- name = building:getName(),
        width = building:getWidth(),
        height = building:getHeight(),
        x = absolutePosition.x,
        y = absolutePosition.y,
        relativeX = relativePosition.x,
        relativeY = relativePosition.y,
        frame = building:getFrame(),
        level = draft:getLevel(),
        ["monthly price"] = draft:getMonthlyPrice(),
        power = draft:getPower(),
        price = draft:getPrice(),
        title = draft:getTitle(),
        text = draft:getText(),
        type = draft:getType(),
        water = draft:getWater(),
        isRCI = draft:isRCI()
    }, "OK"
end

return _M