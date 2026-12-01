RegisterCommand('garagecreator', function(source)
    if source > 0 then TriggerClientEvent('ox_garage:creator', source) end
end, true)

local busy, occupied, zones = {}, {}, {}

for id, garage in pairs(Garages) do
    zones[id] = lib.zones.poly(garage.zone)
end

local function access(source, id)
    local garage = type(id) == 'string' and Garages[id]
    local player = Ox.GetPlayer(source)
    if not garage or not player or not player.charId or not player.ped or player.ped == 0 then return end
    if GetPlayerRoutingBucket(source) ~= 0 or not zones[id]:contains(GetEntityCoords(player.ped)) then return end
    return player, garage
end

lib.callback.register('ox_garage:list', function(source, id)
    local player = access(source, id)
    if not player then return nil, 'too_far' end
    return MySQL.query.await('SELECT id, plate, model FROM vehicles WHERE owner = ? AND stored = ?', {
        player.charId, 'garage:' .. id,
    })
end)

lib.callback.register('ox_garage:store', function(source, id, properties)
    local player = access(source, id)
    if not player or type(properties) ~= 'table' then return false, 'store_failed' end
    local entity = GetVehiclePedIsIn(player.ped, false)
    local vehicle = entity ~= 0 and Ox.GetVehicleFromEntity(entity)
    if not vehicle or not vehicle.id or vehicle.owner ~= player.charId or GetPedInVehicleSeat(entity, -1) ~= player.ped then
        return false, 'not_owner_driver'
    end
    if busy[vehicle.id] then return false, 'vehicle_busy' end
    for seat = 0, GetVehicleMaxNumberOfPassengers(entity) - 1 do
        if GetPedInVehicleSeat(entity, seat) ~= 0 then return false, 'passengers' end
    end
    busy[vehicle.id] = true
    properties.plate = vehicle.plate
    properties.model = joaat(vehicle.model)
    local ok = pcall(function()
        vehicle.setProperties(properties)
        vehicle.setStored('garage:' .. id, true)
    end)
    busy[vehicle.id] = nil
    return ok, ok and 'stored' or 'store_failed'
end)

lib.callback.register('ox_garage:retrieve', function(source, id, vehicleId)
    local player, garage = access(source, id)
    if not player or type(vehicleId) ~= 'number' or vehicleId % 1 ~= 0 or vehicleId < 1 then
        return false, 'retrieve_failed'
    end
    if busy[vehicleId] or occupied[id] then return false, 'garage_busy' end
    busy[vehicleId], occupied[id] = true, true
    local ok, result, message = pcall(function()
        local row = MySQL.single.await('SELECT id FROM vehicles WHERE id = ? AND owner = ? AND stored = ?', {
            vehicleId, player.charId, 'garage:' .. id,
        })
        local current = access(source, id)
        if not row or not current or current.charId ~= player.charId then return false, 'vehicle_unavailable' end
        local spawn
        for _, candidate in ipairs(garage.spawns or { garage.spawn }) do
            local coords = vec3(candidate.x, candidate.y, candidate.z)
            local clear = true
            for _, entity in ipairs(GetAllVehicles()) do
                if #(GetEntityCoords(entity) - coords) < 3.0 then
                    clear = false
                    break
                end
            end
            if clear then
                spawn = candidate
                break
            end
        end
        if not spawn then return false, 'spawn_blocked' end
        local coords = vec3(spawn.x, spawn.y, spawn.z)
        local vehicle = Ox.SpawnVehicle(vehicleId, coords, spawn.w)
        if not vehicle or not vehicle.entity or not DoesEntityExist(vehicle.entity) then
            return false, 'spawn_failed'
        end
        return true, 'retrieved'
    end)
    busy[vehicleId], occupied[id] = nil, nil
    if not ok then return false, 'retrieve_failed' end
    return result, message
end)
