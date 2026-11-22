local _M = {}

function _M.splitPath(pathStr)
    local t = {}
    for key in string.gmatch(pathStr, "[^%.]+") do
        t[#t + 1] = key
    end
    return t
end

return _M