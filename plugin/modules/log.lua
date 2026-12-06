local _M = {}

_M.sources = {
    MAIN = "Main",
    CANVAS_CTL = "Main:CanvasCtl",
    STAGE_CTL = "Main:Stage",
    AREA_SELECTOR = "Area Selector",
    BUILDING_DROPPER = "Building Dropper",
    ROAD_DROPPER = "Road Dropper",
    COLLECTOR = "Collector",
    DUPLICATOR = "Duplicator"
}

function _M.info(msg, source)
    if not DEBUG_MODE then return end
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