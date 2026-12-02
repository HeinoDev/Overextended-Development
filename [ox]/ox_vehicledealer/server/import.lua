local function import(player, restrictions, data)
    if type(data.model) ~= 'string' then return false, 'model_not_found' end
    local vehicleData = VehicleData[data.model]
    if not vehicleData then
        return false, 'model_not_found'
    elseif not restrictions.type[vehicleData.type] or not restrictions.class[vehicleData.class] or (restrictions.weapons ~= nil and restrictions.weapons ~= vehicleData.weapons) or ImportBlacklist[data.model] then
        return false, 'vehicle_not_available'
    end

    local response, msg = exports.ox_property:transaction(player.source, ('%s Import'):format(vehicleData.name), {
        amount = vehicleData.price,
        from = {name = player.name, identifier = player.charId},
        to = {}
    })

    if not response then
        return false, msg
    end

    local created, vehicle = pcall(Ox.CreateVehicle, {
        model = data.model,
        owner = player.charId,
        properties = {
            color1 = data.color1,
            color2 = data.color2,
            livery = data.livery,
            modRoofLivery = data.roofLivery,
            dirtLevel = 0.0
        },
    }, GetEntityCoords(player.ped), GetEntityHeading(player.ped))

    if not created or not vehicle then
        local account = player.getAccount()
        if account then account.addBalance({ amount = vehicleData.price, message = 'Failed vehicle import refund' }) end
        return false, 'vehicle_failed_to_create'
    end

    for i = 1, 50 do
        Wait(0)
        SetPedIntoVehicle(player.ped, vehicle.entity, -1)

        if GetVehiclePedIsIn(player.ped, false) == vehicle.entity then
            break
        end
    end

    return true, 'vehicle_purchased'
end

RegisterDealerCallback('ox_vehicledealer:import', function(source, action, data)
    if type(data) ~= 'table' or type(data.property) ~= 'string' or type(data.componentId) ~= 'number' then return false, 'invalid_data' end
    local permitted, msg = exports.ox_property:isPermitted(source, data.property, data.componentId, 'import')

    if not permitted or permitted > 1 then
        return false, msg or 'not_permitted'
    end

    local player = Ox.GetPlayer(source)
    local component = exports.ox_property:getPropertyData(data.property, data.componentId)
    if not player or not component or not component.restrictions then return false, 'component_mismatch' end
    if action == 'import' then
        return import(player, component.restrictions, data)
    end

    return false, 'invalid_action'
end)
