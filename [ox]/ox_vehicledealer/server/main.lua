DisplayedVehicles = {}

VehicleData = setmetatable({}, {
    __index = function(self, index)
        local data = Ox.GetVehicleData(index)

        if data then
            data = {
                name = data.name,
                type = data.type,
                seats = data.seats,
                price = data.price,
                class = data.class,
                weapons = data.weapons,
            }

            self[index] = data
            return data
        end
    end,
})

AddEventHandler('onServerResourceStart', function(resource)
    if resource ~= cache.resource then
        return
    end

    while not GlobalState.ox_properties do
        Wait(100)
    end
    local vehicles = MySQL.query.await(
        'SELECT id, model, JSON_QUERY(data, "$.display") as display FROM vehicles WHERE stored = "displayed"'
    )
    if not vehicles then
        return
    end

    for i = 1, #vehicles do
        local vehicle = vehicles[i]
        local display = vehicle.display and json.decode(vehicle.display)

        if display then
            local component = exports.ox_property:getPropertyData(display.property, display.component)
            if not component or not component.spawns or not component.spawns[display.slot] then
                goto continue
            end
            local heading = component.spawns[display.slot].w + (display.rotate and 180 or 0)

            local veh = Ox.SpawnVehicle(vehicle.id, component.spawns[display.slot].xyz, heading)

            if veh then
                veh.setStored('displayed')

                DisplayedVehicles[veh.id] = {
                    property = display.property,
                    component = display.component,
                    id = veh.id,
                    owner = veh.owner,
                    slot = display.slot,
                    plate = veh.plate,
                    model = veh.model,
                    netid = veh.netid,
                    price = display.price,
                }

                Entity(veh.entity).state.frozen = true
            end
        end
        ::continue::
    end

    GlobalState['DisplayedVehicles'] = DisplayedVehicles
end)

function BuyVehicle(player, property, vehicle)
    vehicle = vehicle or Ox.GetVehicle(GetVehiclePedIsIn(player.ped, false))
    if not vehicle then
        return false, 'vehicle_not_found'
    end
    local displayData = DisplayedVehicles[vehicle.id]

    if not displayData or displayData.property ~= property.id or not ValidDealerPrice(displayData.price) then
        return false, 'vehicle_not_displayed'
    end

    if
        MySQL.scalar.await('SELECT balance FROM ox_dealer_loans WHERE vehicleId = ? AND balance > 0', { vehicle.id })
    then
        return false, 'vehicle_financed'
    end
    if vehicle.owner ~= player.charId then
        local response, msg =
            exports.ox_property:transaction(player.source, ('%s Purchase'):format(VehicleData[vehicle.model].name), {
                amount = displayData.price,
                from = { name = player.name, identifier = player.charId },
                to = { name = property.groupName or property.ownerName, identifier = vehicle.owner },
            })

        if not response then
            return false, msg
        end
    end

    vehicle.set('display')
    vehicle.setStored()
    vehicle.setOwner(player.charId)

    DisplayedVehicles[vehicle.id] = nil
    GlobalState['DisplayedVehicles'] = DisplayedVehicles

    Entity(vehicle.entity).state.frozen = false

    return true, 'vehicle_purchased'
end

function ValidDealerPrice(price)
    return type(price) == 'number' and price == price and price > 0 and price < 1000000000 and price % 1 == 0
end

function FindDealerSpawn(component)
    for index, spawn in ipairs(component.spawns or {}) do
        local clear = true
        for _, entity in ipairs(GetAllVehicles()) do
            if #(GetEntityCoords(entity) - spawn.xyz) < 3.0 then
                clear = false
                break
            end
        end
        if clear then
            return { id = index, coords = spawn.xyz, heading = spawn.w }
        end
    end
end

DealerBusy = {}
function RegisterDealerCallback(name, callback)
    lib.callback.register(name, function(source, action, data)
        if type(data) ~= 'table' or type(data.property) ~= 'string' then
            return false, 'invalid_data'
        end
        if DealerBusy[data.property] then
            return false, 'dealer_busy'
        end
        if data.price ~= nil then
            data.price = tonumber(data.price)
            if not ValidDealerPrice(data.price) then
                return false, 'invalid_price'
            end
        end
        DealerBusy[data.property] = true
        local result = table.pack(pcall(callback, source, action, data))
        DealerBusy[data.property] = nil
        if not result[1] then
            print(('[%s] %s'):format(name, result[2]))
            return false, 'dealer_error'
        end
        return table.unpack(result, 2, result.n)
    end)
end
