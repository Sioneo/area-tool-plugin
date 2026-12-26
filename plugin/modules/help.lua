local _M = {}
local Locales = require("/locales.lua")
local Log = require("/modules/log.lua")

local texts = {
    main = {
        title = "universe.label.help",
        text = "help.main.text"
    }
}

_M.entries = {
    MAIN = "main"
}

function _M.show(name)
    if not texts[name] then
        Log.warn("Failed to show help dialog as a invalid name is provided.", Log.sources.HELP)
        return false
    end

    GUI.createDialog{
        width = GUI.getRoot():getClientWidth() * 0.8,
        height = GUI.getRoot():getClientHeight() - 40,
        title = Locales.getString(texts[name].title),
        text = Locales.getString(texts[name].text),
        actions ={
            {
                text = Locales.getString("universe.label.ok"),
                icon = Icon.OK
            }
        }
    }
end

return _M