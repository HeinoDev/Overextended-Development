local function displayUsedVehicle(source, component, data, vehicle)
    if
        MySQL.scalar.await('SELECT balance FROM ox_dealer_loans WHERE vehicleId = ? AND balance > 0', { vehicle.id })
    then
        return false, 'vehicle_financed'
    end
    local spawn = FindDealerSpawn(component)
    if not spawn then
        return false, 'spawn_not_found'
    end

    if not ValidDealerPrice(data.price) then
        return false, 'invalid_price'
    end
    local vehicleData = VehicleData[vehicle.model]
    if not component.vehicles[vehicleData.type] then
        return false, 'vehicle_requirements_not_met'
    end

    exports.ox_property:clearVehicleOfPassengers({ entity = vehicle.entity, seats = vehicleData.seats })

    SetEntityCoords(vehicle.entity, spawn.coords.x, spawn.coords.y, spawn.coords.z)
    SetEntityHeading(vehicle.entity, spawn.heading)

    vehicle.set('display', {
        property = component.property,
        component = component.componentId,
        slot = spawn.id,
        rotate = spawn.rotate,
        price = data.price,
    })
    vehicle.setStored('displayed')

    DisplayedVehicles[vehicle.id] = {
        property = component.property,
        component = component.componentId,
        id = vehicle.id,
        owner = vehicle.owner,
        slot = spawn.id,
        plate = vehicle.plate,
        model = vehicle.model,
        netid = vehicle.netid,
        price = data.price,
    }
    GlobalState['DisplayedVehicles'] = DisplayedVehicles

    Entity(vehicle.entity).state.frozen = true

    return true, 'vehicle_displayed'
end

local function retrieveVehicle(vehicle)
    vehicle.set('display')
    vehicle.setStored()

    DisplayedVehicles[vehicle.id] = nil
    GlobalState['DisplayedVehicles'] = DisplayedVehicles

    Entity(vehicle.entity).state.frozen = false

    return true, 'vehicle_retrieved'
end

local function moveVehicle(source, rotate, vehicle, component)
    local display = vehicle.get('display')

    if rotate then
        SetEntityHeading(vehicle.entity, GetEntityHeading(vehicle.entity) + 180)

        vehicle.set('display', {
            property = display.property,
            component = display.component,
            slot = display.slot,
            rotate = not display.rotate,
            price = display.price,
        })

        return true, 'vehicle_rotated'
    else
        local spawn = FindDealerSpawn(component)
        if not spawn then
            return false, 'spawn_not_found'
        end

        SetEntityCoords(vehicle.entity, spawn.coords.x, spawn.coords.y, spawn.coords.z)
        SetEntityHeading(vehicle.entity, spawn.heading)

        vehicle.set('display', {
            property = display.property,
            component = display.component,
            slot = spawn.id,
            rotate = spawn.rotate,
            price = display.price,
        })

        local veh = DisplayedVehicles[vehicle.id]
        veh.slot = spawn.id
        DisplayedVehicles[vehicle.id] = veh
        GlobalState['DisplayedVehicles'] = DisplayedVehicles

        return true, 'vehicle_moved'
    end
end

RegisterDealerCallback('ox_vehicledealer:vehicleYard', function(source, action, data)
    if type(data) ~= 'table' or type(data.property) ~= 'string' or type(data.componentId) ~= 'number' then
        return false, 'invalid_data'
    end
    local permitted, msg = exports.ox_property:isPermitted(source, data.property, data.componentId, 'vehicleYard')

    if not permitted or permitted > 2 then
        return false, msg or 'not_permitted'
    end

    local player = Ox.GetPlayer(source)
    local property = exports.ox_property:getPropertyData(data.property)
    local vehicle = Ox.GetVehicle(GetVehiclePedIsIn(player.ped, false))

    if not vehicle then
        return false, 'vehicle_not_found'
    end

    local displayed = DisplayedVehicles[vehicle.id]
    if
        action ~= 'display_vehicle'
        and (not displayed or displayed.property ~= data.property or displayed.component ~= data.componentId)
    then
        return false, 'vehicle_not_displayed'
    end
    if action == 'display_vehicle' and displayed then
        return false, 'vehicle_already_displayed'
    end
    if action == 'buy_vehicle' then
        return BuyVehicle(player, property, vehicle)
    end

    if permitted > 1 then
        return false, 'not_permitted'
    elseif vehicle.owner ~= player.charId then
        return false, 'not_vehicle_owner'
    end

    if action == 'retrieve_vehicle' then
        return retrieveVehicle(vehicle)
    elseif action == 'move_vehicle' then
        return moveVehicle(player.source, data.rotate, vehicle, property.components[data.componentId])
    end

    local component = property.components[data.componentId]
    if action == 'display_vehicle' then
        return displayUsedVehicle(player.source, component, data, vehicle)
    end

    return false, 'invalid_action'
end)
