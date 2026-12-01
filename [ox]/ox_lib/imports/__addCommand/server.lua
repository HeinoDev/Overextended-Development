--[[
    https://github.com/overextended/ox_lib

    This file is licensed under LGPL-3.0 or higher <https://www.gnu.org/licenses/lgpl-3.0.en.html>

    Copyright © 2025 Linden <https://github.com/thelindat>
]]

---@deprecated
---@param group string | string[] | false
---@param name string | string[]
---@param callback function
---@param parameters table
function lib.__addCommand(group, name, callback, parameters, help)
    local params = {}

    if parameters then
        for i = 1, #parameters do
            local arg, argType = string.strsplit(':', parameters[i])
            local optional = false

            if argType and argType:sub(1, 1) == '?' then
                argType = argType:sub(2)
                optional = true
            end

            if arg == 'target' and argType == 'number' then
                argType = 'playerId'
            end

            params[i] = {
                name = arg,
                type = argType or 'string',
                optional = optional
            }
        end
    end

    lib.addCommand(name, {
        help = help,
        params = params,
        restricted = group or false
    }, callback)
end

return lib.__addCommand
