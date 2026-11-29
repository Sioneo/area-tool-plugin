local _M = {}
local Locales = require("./locales.lua")

-- 应接受 drafts.head 元数据
function _M.formatStats(stats)
    if not stats then
        return ""
    end

    local lines = {}

    local function add(key, value)
        lines[#lines + 1] = string.format("%s: %s",
            Locales.getString(key), tostring(value))
    end

    -- 百分比计算：count / total * 100，除零保护
    local function pct(count, total)
        count = count or 0
        total = total or 0
        if total <= 0 then
            return 0
        end
        return count / total * 100
    end

    -- 带百分比的显示：数量 (xx.x%)
    local function withPct(count, total)
        return string.format("%d (%.1f%%)", count or 0, pct(count, total))
    end

    -- 建成占比
    local total = stats.totalTiles or 0
    local built = stats.tileHasBuildingCount or 0
    local ratio = pct(built, total)

    -- 总体统计
    add("main.area.stats.total.tiles", stats.totalTiles)
    add("main.area.stats.tile.has.building.count",
        string.format("%s (%.1f%%)", tostring(built), ratio))
    add("main.area.stats.total.buildings", stats.totalBuildings)
    add("main.area.stats.total.power.consumed", stats.totalPowerConsumed)
    add("main.area.stats.total.power.generated", stats.totalPowerGenerated)
    add("main.area.stats.total.water.consumed", stats.totalWaterConsumed)
    add("main.area.stats.total.water.generated", stats.totalWaterGenerated)
    add("main.area.stats.total.price", stats.totalPrice)

    -- 建筑类型分布（每个等级显示 数量 (占比)）
    local bt = stats.buildingTypes
    if bt then
        local totalBuildings = stats.totalBuildings or 0

        local function addLevels(labelKey, levels)
            if not levels then return end
            for _, level in ipairs({"1", "2", "3"}) do
                local count = levels[level]
                if count then
                    add("universe.label." .. labelKey .. ".level." .. level,
                        withPct(count, totalBuildings))
                end
            end
        end

        addLevels("residential", bt.residential)
        addLevels("commercial",  bt.commercial)
        addLevels("industrial",  bt.industrial)
        add("universe.label.others", withPct(bt.others or 0, totalBuildings))
    end

    return table.concat(lines, "\n")
end

return _M