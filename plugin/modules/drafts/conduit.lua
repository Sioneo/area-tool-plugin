local _M = {}
local Utils = require("/modules/utils.lua")

--[[
  opts: 接受一个表 {
    relativeOrigin = { x = <integer>, y = <integer> } 相对原点
  }
]] --
function _M.getWire(x, y, opts)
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

    for level = -1, 1 do
        if Tile.isWire(x, y, level) then
            local wire = Tile.getWireDraft(x, y, level)
            if not wire then goto continue end
            table.insert(data, {
                id = wire:getId(),
                level = level,
                relativeX = relativePosition.x,
                relativeY = relativePosition.y,
                x = x,
                y = y
            })
        end
        ::continue::
    end

    return data, "OK"
end

function _M.getPipe(x, y, opts)
    local x, y = tonumber(x), tonumber(y)
    local isCoordinateValid, checkInfo = Utils.validateCoordinate(x, y)
    if not isCoordinateValid then
        return false, checkInfo
    end

    local pipe = Tile.getPipeDraft(x, y)

    -- 计算相对坐标
    local relativePosition = { x = nil, y = nil }
    if opts and opts.relativeOrigin then
        relativePosition.x = x - opts.relativeOrigin.x
        relativePosition.y = y - opts.relativeOrigin.y
    end

    if not pipe then
        return false, string.format("There is not a pipe at (%s, %s)", tostring(x), tostring(y))
    end

    return {
        id = pipe:getId(),
        relativeX = relativePosition.x,
        relativeY = relativePosition.y,
        x = x,
        y = y
    }, "OK"
end

return _M
