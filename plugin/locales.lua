local Utils = require("./modules/utils.lua")
local NAMESPACE = "jiuru36.area.tool.locales."

local _M = {}
-- path: 形如 universe.label.ok
function _M.getString(path, fallback)
    return TheoTown.translate(NAMESPACE .. path) or fallback or "???"
end


return _M