lib.locale()

local function notify(message, success)
    lib.notify({ description = locale(message), type = success and 'success' or 'error' })
end

local function openGarage(id, garage)
    if cache.vehicle then
        local ok, message = lib.callback.await('ox_garage:store', false, id, lib.getVehicleProperties(cache.vehicle))
        return notify(message, ok)
    end

    local vehicles, message = lib.callback.await('ox_garage:list', false, id)
    if not vehicles then return notify(message) end
    if #vehicles == 0 then return notify('no_vehicles') end

    local options = {}
    for _, vehicle in ipairs(vehicles) do
        options[#options + 1] = {
            title = ('%s - %s'):format(vehicle.plate, vehicle.model),
            onSelect = function()
                local ok, result = lib.callback.await('ox_garage:retrieve', false, id, vehicle.id)
                notify(result, ok)
            end,
        }
    end
    lib.registerContext({ id = 'ox_garage', title = locale(garage.label), options = options })
    lib.showContext('ox_garage')
end

for id, garage in pairs(Garages) do
    local zone = lib.zones.poly({
        points = garage.zone.points,
        thickness = garage.zone.thickness,
        onEnter = function() lib.showTextUI(locale('open_garage', locale(garage.label))) end,
        inside = function()
            if IsControlJustReleased(0, 38) then openGarage(id, garage) end
        end,
        onExit = function() lib.hideTextUI() end,
    })

    if garage.blip ~= false then
        local settings = garage.blip or {}
        local coords = settings.coords or zone.coords
        local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
        SetBlipSprite(blip, settings.sprite or GarageBlip.sprite)
        SetBlipColour(blip, settings.colour or GarageBlip.colour)
        SetBlipScale(blip, settings.scale or GarageBlip.scale)
        local shortRange = settings.shortRange
        if shortRange == nil then shortRange = GarageBlip.shortRange end
        SetBlipAsShortRange(blip, shortRange)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentString(locale(settings.label or GarageBlip.label))
        EndTextCommandSetBlipName(blip)
    end
end
