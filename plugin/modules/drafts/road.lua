local _M = {}
local Utils = require("/modules/utils.lua")

_M.directions = {
    SE = 1,
    NE = 2,
    NW = 4,
    SW = 8
}

_M.directionMap = {
    [1] = "SE",
    [2] = "NE",
    [4] = "NW",
    [8] = "SW"
}

--[[
  opts: 接受一个表 {
    relativeOrigin = { x = <integer>, y = <integer> }, 相对原点
    levels = { <integer>,  <integer>, ...} 将要收集的道路的层级
  }
]] --
function _M.getRoad(x, y, opts)
    local x, y = tonumber(x), tonumber(y)
    local isCoordinateValid, checkInfo = Utils.validateCoordinate(x, y)
    if not isCoordinateValid then
        return false, checkInfo
    end

    if not opts or not opts.levels then
        return false, "No levels received"
    end

    -- 计算相对坐标
    local relativePosition = { x = nil, y = nil }
    if opts and opts.relativeOrigin then
        relativePosition.x = x - opts.relativeOrigin.x
        relativePosition.y = y - opts.relativeOrigin.y
    end

    local data = {}
    for i = 1, #opts.levels do
        local level = tonumber(opts.levels[i])
        if not Tile.isRoad(x, y, level) then
            goto continue -- 如果没有道路到就进入下一个循环
        end

        local road = Tile.getRoadDraft(x, y, level)
        if not road then goto continue end
        local frame = Tile.getRoadFrame(x, y, level)
        local alignment = Tile.getRoadAlign(x, y, level)
        local slopeDirRaw = Tile.getRoadSlopeDirection(x, y, level) or 0
        local bridgeType = Tile.getRoadBridgeType(x, y, level) or 0
        local pile = false

        if level > 0 then
            pile = Tile.isRoadPile(x, y, level) or false
        end

        table.insert(data, {
            id = road:getId(),
            frame = frame,
            alignment = alignment,
            level = level,
            bridgeType = bridgeType,
            direction = _M.directionMap[Tile.getRoadDirection(x, y, level)],
            isSlope = Tile.isRoadSlope(x, y, level),
            slopeDirRaw = slopeDirRaw,
            slopeDirection = _M.directionMap[slopeDirRaw],
            pile = pile,
            x = x,
            y = y,
            relativeX = relativePosition.x,
            relativeY = relativePosition.y
        })

        ::continue::
    end

    return data, "OK"
end

--[[
  opts: 接受一个表 {
    relativeOrigin = { x = <integer>, y = <integer> }, 相对原点
    levels = { <integer>,  <integer>, ...} 将要收集的道路的层级
  }
]] --
function _M.getRoadDeco(x, y, opts)
    local x, y = tonumber(x), tonumber(y)
    local isCoordinateValid, checkInfo = Utils.validateCoordinate(x, y)
    if not isCoordinateValid then
        return false, checkInfo
    end

    if not opts or not opts.levels then
        return false, "No levels received"
    end

    -- 计算相对坐标
    local relativePosition = { x = nil, y = nil }
    if opts and opts.relativeOrigin then
        relativePosition.x = x - opts.relativeOrigin.x
        relativePosition.y = y - opts.relativeOrigin.y
    end

    local data = {}
    for i = 1, #opts.levels do
        local level = tonumber(opts.levels[i])
        if not Tile.isRoadDeco(x, y, level) then
            goto continue -- 如果没有道路到就进入下一个循环
        end

        for j = 1, Tile.countRoadDecos(x, y, level) do
            local roadDeco = Tile.getRoadDeco(x, y, level, j)
            if not roadDeco then goto continue end
            table.insert(data, {
                id = roadDeco:getId(),
                level = level,
                index = j,
                x = x,
                y = y,
                relativeX = relativePosition.x,
                relativeY = relativePosition.y
            })
        end

        ::continue::
    end

    return data, "OK"
end

return _M
