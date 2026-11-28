local function register()
    local resource = GetCurrentResourceName()
    local ok, err = exports['sd-phone']:addCustomApp({
        identifier = 'heino_wishlist',
        name = 'Ønskeskyen',
        description = 'Alle dine ønsker samlet ét sted. Del glæden med dine venner.',
        developer = 'Heino',
        defaultApp = true,
        ui = resource .. '/' .. GetResourceMetadata(resource, 'ui_page', 0),
        icon = ('https://cfx-nui-%s/ui/dist/icon.svg'):format(resource)
    })
    if not ok then print(('[heino_wishlist] Registration failed: %s'):format(err or 'unknown')) end
end

CreateThread(function()
    while GetResourceState('sd-phone') ~= 'started' do Wait(500) end
    Wait(1000)
    register()
end)

AddEventHandler('onResourceStart', function(resource)
    if resource ~= 'sd-phone' then return end
    Wait(1000)
    register()
end)

RegisterNUICallback('wishlist', function(data, cb)
    local ok, result = pcall(lib.callback.await, 'heino_wishlist:request', false, data)
    cb(ok and result or { error = 'Kunne ikke kontakte serveren. Prøv igen.' })
end)

RegisterNetEvent('heino_wishlist:shared', function()
    exports['sd-phone']:sendCustomAppMessage('heino_wishlist', { type = 'wishlistShared' })
    lib.notify({ title = 'Ønskeskyen', description = 'Du har modtaget en ønskeliste. Find den under Venner.', type = 'success' })
end)

RegisterNUICallback('clipboard', function(data, cb)
    if type(data) ~= 'table' or type(data.value) ~= 'string' or #data.value > 1000 then
        cb({ ok = false })
        return
    end
    local ok = pcall(lib.setClipboard, data.value)
    cb({ ok = ok })
end)
