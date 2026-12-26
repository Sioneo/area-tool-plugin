local _M = {}
local Global

local function isDebugModeEnabled()
    Global = Global or require("/global.lua")
    return Global.get("DEBUG_MODE", false)
end

_M.sources = {
    MAIN = "Main",
    CANVAS_CTL = "Main:CanvasCtl",
    STAGE_CTL = "Main:Stage",
    AREA_SELECTOR = "Area Selector",
    BUILDING_DROPPER = "Building Dropper",
    ROAD_DROPPER = "Road Dropper",
    COLLECTOR = "Collector",
    DUPLICATOR = "Duplicator",
    GLOBAL = "GlobalMgr",
    HELP = "Help"
}

function _M.info(msg, source)
    if not isDebugModeEnabled() then return end
    msg = msg or "?"
    source = source or "?"
    msg = string.format("[JAT][%s][Info] %s", source, msg)
    Debug.log(msg)
end

function _M.warn(msg, source)
    msg = msg or "?"
    source = source or "?"
    msg = string.format("[JAT][%s][Warning] %s", source, msg)
    Debug.log(msg)
end

function _M.error(msg, source)
    msg = msg or "?"
    source = source or "?"
    msg = string.format("[JAT][%s][Error] %s", source, msg)
    Debug.log(msg)
end

return _M
