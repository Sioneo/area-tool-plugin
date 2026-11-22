local _M = {}

_M.sources = {
    MAIN = "Main",
    CANVAS_CTL = "Main:CanvasCtl",
    STAGE_CTL = "Main:Stage"
}

function _M.info(msg, source)
    msg = msg or "?"
    source = source or "?"
    msg = string.format("[Jiuru's ADT][%s][Info] %s", source, msg)
    Debug.log(msg)
end

function _M.warn(msg, source)
    msg = msg or "?"
    source = source or "?"
    msg = string.format("[Jiuru's ADT][%s][Warning] %s", source, msg)
    Debug.log(msg)
end

function _M.error(msg, source)
    msg = msg or "?"
    source = source or "?"
    msg = string.format("[Jiuru's ADT][%s][Error] %s", source, msg)
    Debug.log(msg)
end

return _M