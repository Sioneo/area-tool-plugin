-- 本插件的全局变量管理器
local Log = require("/modules/log.lua")
local _M = {}

local variables = {
    DEBUG_MODE = false,
    ITEM_HEIGHT = 30
}

function _M.get(name, fallback)
    if variables[name] ~= nil then
        return variables[name]
    else
        Log.warn(
        string.format("Trying to get an undeclared global variable \"%s\", returned fallback value %s", name, fallback),
            Log.sources.GLOBAL)
        return fallback
    end
end

return _M
