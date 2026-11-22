local Utils = require("./modules/utils.lua")

local _M = {}
_M.strings = {
    main = {
        LABEL_ADD_A_VERTEX = "Add vertices[zh]添加顶点[zh-HK]添加頂點[zh-TW]添加頂點",
        LABEL_VERTEX_LIST = "Vertex List[zh]顶点列表[zh-HK]頂點列表[zh-TW]頂點列表",
        TOAST_NEW_VERTEX = "Added new vertex (%s, %s)[zh]添加了新的顶点 (%s, %s)",
        TOAST_MAX_VERTEX = "The vertex count has reached its limit (%s)[zh]顶点数量达到上限 (%s)",
        TOAST_REMOVE_VERTEX = "Removed vertex (%s, %s)[zh]移除了顶点 (%s, %s)",
        DIALOG_TITLE_VERTEX_LIST = "Vertices[zh]顶点列表[zh-HK]頂點列表[zh-TW]頂點列表"
    },
    universe = {
        LABEL_OK = "OK[zh]好[zh-HK]好[zh-TW]好",
        LABEL_CONFIRM = "Confirm[zh]确定[zh-HK]確定[zh-TW]確定",
        LABEL_BACK = "Back[zh]返回[zh-HK]返回[zh-TW]返回"
    }
}
-- path: 形如 devtool.LABEL_ADD_A_VERTEX
function _M.getString(path, fallback)
    local pathTable = Utils.splitPath(path)
    local value = _M.strings
    for i = 1, #pathTable do
        if type(value) ~= "table" then
            value = nil
            break
        end
        value = value[pathTable[i]]
    end
    if value == nil then
        return fallback
    end
    return TheoTown.translateInline(value)
end

return _M
