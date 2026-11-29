local _M = {}

-- 返回某一位置建筑的详细信息
function _M.getStats(x, y)
    local building = Tile.getBuilding(x, y)
    if not building then
        return false, string.format("There is not a building at (%s, %s)", tostring(x), tostring(y))
    end

    local draft = Tile.getBuildingDraft(x, y)

    return {
        id = building:getId(),
        -- name = building:getName(),
        width = building:getWidth(),
        height = building:getHeight(),
        x = building:getX(),
        y = building:getY(),
        level = draft:getLevel(),
        ["monthly price"] = draft:getMonthlyPrice(),
        power = draft:getPower(),
        price = draft:getPrice(),
        title = draft:getTitle(),
        text = draft:getText(),
        type = draft:getType(),
        water = draft:getWater(),
        isRCI = draft:isRCI()
    }
end

return _M