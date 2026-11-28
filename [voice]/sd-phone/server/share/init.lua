local core = require 'server.share.core'
local callable = require 'shared.callable'

RegisterNetEvent('sd-phone:server:phone:setOpen', function(open)
    core.setOpen(source, open and true or false)
end)

AddEventHandler('playerDropped', function()
    core.clear(source)
end)

lib.callback.register('sd-phone:server:share:nearby', function(src)
    return { success = true, data = { targets = core.nearby(src) } }
end)

lib.callback.register('sd-phone:server:airshare:respond', function(src, payload)
    if type(payload) ~= 'table' then payload = {} end
    return core.respond(src, payload.id, payload.accept == true)
end)

exports('getNearbyShareTargets', core.nearby)
exports('requestAirShare', core.request)
exports('registerAirShareHandler', function(kind, handler)
    local resource = GetInvokingResource()
    if type(kind) ~= 'string' or not callable.is(handler) then return false end
    core.registerHandler(kind, function(src, payload)
        if GetResourceState(resource) ~= 'started' then return false end
        return handler(src, payload)
    end)
    return true
end)
