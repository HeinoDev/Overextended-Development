local properties, inside, busy = {}, {}, {}
local ready = false

local function sync()
    GlobalState.ox_properties = properties
end

local function save(id)
    MySQL.update.await('UPDATE ox_properties SET data = ? WHERE id = ?', { json.encode(properties[id]), id })
    sync()
end

local function getProperty(id, componentId)
    local property = properties[id]
    return property
            and (componentId and property.components and property.components[componentId] or not componentId and property)
        or nil
end
exports('getPropertyData', getProperty)

local function permitted(source, id, componentId, kind)
    local player, property = Ox.GetPlayer(source), properties[id]
    if not ready or not player or not player.charId or not property or property.dealerClosed then
        return false, 'property_not_found'
    end
    local component = componentId and getProperty(id, componentId)
    if componentId and (not component or kind and component.type ~= kind) then
        return false, 'component_mismatch'
    end
    if component and not PropertyNear(GetEntityCoords(player.ped), component, 3.0) then
        return false, 'too_far_away'
    end
    if GetPlayerRoutingBucket(source) ~= 0 then
        return false, 'wrong_instance'
    end
    if component and component.type == 'import' and not property.owner and not property.group then
        return 1
    end
    return PropertyAccess(property, player.charId, property.group and player.getGroup(property.group))
end
exports('isPermitted', permitted)

local function transaction(source, message, data)
    if type(data) ~= 'table' or not PropertyAmount(data.amount) then
        return false, 'invalid_price'
    end
    local player = Ox.GetPlayer(source)
    if not player or not player.charId then
        return false, 'player_not_found'
    end
    local account = player.getAccount()
    if not account then
        return false, 'account_not_found'
    end
    local result
    if data.from then
        local recipient = data.to and data.to.identifier
        local target = recipient
            and (type(recipient) == 'number' and Ox.GetCharacterAccount(recipient) or Ox.GetGroupAccount(recipient))
        if recipient and not target then
            return false, 'account_not_found'
        end
        result = target
                and account.transferBalance({
                    toId = target.accountId,
                    amount = data.amount,
                    message = message,
                    actorId = player.charId,
                })
            or not recipient and account.removeBalance({ amount = data.amount, message = message })
    else
        result = account.addBalance({ amount = data.amount, message = message })
    end
    return result and result.success == true, result and result.message or 'insufficient_funds'
end
exports('transaction', transaction)

local function clearPassengers(data)
    for seat = -1, (data.seats or 16) - 2 do
        local ped = GetPedInVehicleSeat(data.entity, seat)
        if ped ~= 0 then
            TaskLeaveVehicle(ped, data.entity, 16)
        end
    end
end
exports('clearVehicleOfPassengers', clearPassengers)

local function clearSpawn(component)
    for _, spawn in ipairs(component.spawns or {}) do
        local clear = true
        for _, vehicle in ipairs(GetAllVehicles()) do
            if #(GetEntityCoords(vehicle) - PropertyVector(spawn)) < 3.0 then
                clear = false
                break
            end
        end
        if clear then
            return spawn
        end
    end
end

local function storeVehicle(source, component, vehicleProperties)
    local access = permitted(source, component.property, component.componentId, component.type)
    local player = Ox.GetPlayer(source)
    local vehicle = player and Ox.GetVehicle(GetVehiclePedIsIn(player.ped, false))
    if access ~= 1 or not vehicle or vehicle.owner ~= player.charId then
        return false, 'not_vehicle_owner'
    end
    if component.vehicles and not component.vehicles[Ox.GetVehicleData(vehicle.model).type] then
        return false, 'vehicle_requirements_not_met'
    end
    if GetPedInVehicleSeat(vehicle.entity, -1) ~= player.ped then
        return false, 'not_driver'
    end
    if type(vehicleProperties) ~= 'table' then
        return false, 'invalid_properties'
    end
    vehicle.setProperties(vehicleProperties)
    clearPassengers({ entity = vehicle.entity })
    vehicle.setStored(('%s:%s'):format(component.property, component.componentId), true)
    return true, 'vehicle_stored'
end
exports('storeVehicle', storeVehicle)

local function retrieveVehicle(charId, component, id)
    local player = Ox.GetPlayerFromCharId(charId)
    if not player or permitted(player.source, component.property, component.componentId, component.type) ~= 1 then
        return false, 'not_permitted'
    end
    local stored = ('%s:%s'):format(component.property, component.componentId)
    local row =
        MySQL.single.await('SELECT id FROM vehicles WHERE id = ? AND owner = ? AND stored = ?', { id, charId, stored })
    local spawn = clearSpawn(component)
    if not row then
        return false, 'vehicle_not_found'
    end
    if not spawn then
        return false, 'spawn_not_found'
    end
    local vehicle = Ox.SpawnVehicle(id, PropertyVector(spawn), spawn.w)
    return vehicle ~= nil, vehicle and 'vehicle_retrieved' or 'vehicle_failed_to_create'
end
exports('retrieveVehicle', retrieveVehicle)

local function registerProperty(id, data)
    data.id = id
    data.keys = data.keys or {}
    data.components = data.components or {}
    for index, component in ipairs(data.components) do
        component.property, component.componentId = id, index
        local spawns = {}
        for slot, spawn in pairs(component.spawns or {}) do
            spawns[tonumber(slot)] = vec4(spawn.x, spawn.y, spawn.z, spawn.w)
        end
        if component.spawns then
            component.spawns = spawns
        end
        for slot, point in ipairs(component.points or {}) do
            component.points[slot] = PropertyVector(point)
        end
        if component.size then
            component.size = PropertyVector(component.size)
        end
        if component.type == 'stash' then
            exports.ox_inventory:RegisterStash(
                'property:' .. id .. ':' .. index,
                component.name or data.label,
                component.slots or PropertyConfig.stashSlots,
                component.weight or PropertyConfig.stashWeight,
                false
            )
        end
    end
    properties[id] = data
end

exports('saveDealership', function(id, data, extra)
    if
        GetInvokingResource() ~= 'ox_vehicledealer'
        or not ready
        or type(id) ~= 'string'
        or not id:match('^ox_vehicledealer:')
        or type(data) ~= 'table'
    then
        return false
    end
    data.dealerManaged = true
    local queries = {
        {
            query = 'INSERT INTO ox_properties (id, data) VALUES (?, ?) ON DUPLICATE KEY UPDATE data = VALUES(data)',
            values = { id, json.encode(data) },
        },
    }
    for _, query in ipairs(extra or {}) do
        queries[#queries + 1] = query
    end
    if not MySQL.transaction.await(queries) then
        return false
    end
    registerProperty(id, data)
    sync()
    return true
end)

local function loadResource(resource)
    for i = 0, GetNumResourceMetadata(resource, 'ox_property_data') - 1 do
        local path = GetResourceMetadata(resource, 'ox_property_data', i)
        local content = LoadResourceFile(resource, path:gsub('^/', ''))
        local chunk, err = load(content or '', '@' .. resource .. path, 't')
        if not chunk then
            error(err)
        end
        local data = chunk()
        local id = resource .. ':' .. path:match('([^/]+)%.lua$')
        for key, value in pairs(PropertyConfig.businesses[id] or {}) do
            data[key] = value
        end
        if not properties[id] or not properties[id].dealerManaged then
            registerProperty(id, data)
        end
    end
    sync()
end

MySQL.ready(function()
    MySQL.query.await('CREATE TABLE IF NOT EXISTS ox_properties (id VARCHAR(100) PRIMARY KEY, data LONGTEXT NOT NULL)')
    for _, row in ipairs(MySQL.query.await('SELECT id, data FROM ox_properties')) do
        registerProperty(row.id, json.decode(row.data))
    end
    for id, data in pairs(PropertyConfig.properties) do
        if not properties[id] then
            registerProperty(id, data)
        end
    end
    for i = 0, GetNumResources() - 1 do
        local resource = GetResourceByFindIndex(i)
        if GetResourceState(resource) == 'started' then
            loadResource(resource)
        end
    end
    ready = true
    sync()
end)

AddEventHandler('onServerResourceStart', function(resource)
    if ready and resource ~= GetCurrentResourceName() then
        loadResource(resource)
    end
end)

local function atDoor(source, property)
    local player = Ox.GetPlayer(source)
    return player
        and property.entrance
        and GetPlayerRoutingBucket(source) == 0
        and #(GetEntityCoords(player.ped) - PropertyVector(property.entrance)) < PropertyConfig.maxDistance
end

lib.callback.register('ox_property:action', function(source, action, id, data)
    local property, player = properties[id], Ox.GetPlayer(source)
    if not ready or not property or not player or not player.charId then
        return false, 'property_not_found'
    end
    local access = PropertyAccess(property, player.charId, property.group and player.getGroup(property.group))
    if action == 'exit' then
        if inside[source] ~= id then
            return false, 'not_inside'
        end
        inside[source] = nil
        SetPlayerRoutingBucket(source, 0)
        SetEntityCoords(
            player.ped,
            property.entrance.x,
            property.entrance.y,
            property.entrance.z,
            false,
            false,
            false,
            false
        )
        return true
    end
    if not atDoor(source, property) and inside[source] ~= id then
        return false, 'too_far_away'
    end
    if action == 'enter' then
        if not atDoor(source, property) or property.locked ~= false and access ~= 1 then
            return false, 'property_locked'
        end
        local interior = PropertyConfig.interiors[property.interior]
        if not interior then
            return false, 'interior_not_found'
        end
        inside[source] = id
        SetPlayerRoutingBucket(source, property.bucket)
        SetEntityCoords(player.ped, interior.exit.x, interior.exit.y, interior.exit.z, false, false, false, false)
        return true
    elseif action == 'buy' then
        if not atDoor(source, property) or property.owner or busy[id] or not PropertyAmount(property.price) then
            return false, 'not_for_sale'
        end
        busy[id] = true
        local ok, result, msg =
            pcall(transaction, source, property.label .. ' purchase', { amount = property.price, from = {} })
        if ok and result then
            property.owner, property.locked = player.charId, true
            save(id)
        end
        busy[id] = nil
        return ok and result or false, msg or 'purchase_failed'
    elseif action == 'stash' then
        if inside[source] ~= id or access ~= 1 then
            return false, 'not_permitted'
        end
        exports.ox_inventory:forceOpenInventory(source, 'stash', 'property:' .. id .. ':1')
        return true
    end
    if access ~= 1 then
        return false, 'not_permitted'
    end
    if action == 'garage' then
        if property.owner ~= player.charId or not atDoor(source, property) then
            return false, 'not_owner'
        end
        local coords = GetEntityCoords(player.ped)
        property.components[2] = {
            property = id,
            componentId = 2,
            name = 'Garage',
            type = 'parking',
            point = { x = coords.x, y = coords.y, z = coords.z },
            spawns = { { x = coords.x, y = coords.y, z = coords.z, w = GetEntityHeading(player.ped) } },
        }
    elseif action == 'lock' then
        property.locked = not property.locked
    elseif action == 'keys' then
        if property.owner ~= player.charId or type(data) ~= 'table' then
            return false, 'not_owner'
        end
        local charId = tonumber(data.charId)
        if not charId or charId % 1 ~= 0 or charId == player.charId then
            return false, 'invalid_character'
        end
        if not MySQL.scalar.await('SELECT charId FROM characters WHERE charId = ?', { charId }) then
            return false, 'invalid_character'
        end
        property.keys[tostring(charId)] = data.remove ~= true or nil
    elseif action == 'furniture' then
        if inside[source] ~= id or property.owner ~= player.charId or type(data) ~= 'table' then
            return false, 'not_owner'
        end
        property.furniture = property.furniture or {}
        if data.remove then
            if
                type(data.remove) ~= 'number'
                or data.remove % 1 ~= 0
                or data.remove < 1
                or data.remove > #property.furniture
            then
                return false, 'invalid_furniture'
            end
            table.remove(property.furniture, data.remove)
        else
            local item = PropertyConfig.furniture[data.item]
            if not item or #property.furniture >= 50 then
                return false, 'invalid_furniture'
            end
            local coords = GetEntityCoords(player.ped)
            property.furniture[#property.furniture + 1] = {
                model = item.model,
                x = coords.x,
                y = coords.y,
                z = coords.z - 1,
                heading = GetEntityHeading(player.ped),
            }
        end
    else
        return false, 'invalid_action'
    end
    save(id)
    return true
end)

lib.callback.register('ox_property:component', function(source, id, index, action, data)
    local access = permitted(source, id, index)
    if access ~= 1 then
        return false, 'not_permitted'
    end
    local component = getProperty(id, index)
    if action == 'stash' and component.type == 'stash' then
        exports.ox_inventory:forceOpenInventory(source, 'stash', 'property:' .. id .. ':' .. index)
        return true
    elseif component.type == 'parking' then
        if action == 'store' then
            return storeVehicle(source, component, data)
        end
        local player = Ox.GetPlayer(source)
        if action == 'retrieve' then
            return retrieveVehicle(player.charId, component, data)
        end
        if action == 'list' then
            return MySQL.query.await(
                'SELECT id, plate, model FROM vehicles WHERE owner = ? AND stored = ?',
                { player.charId, id .. ':' .. index }
            )
        end
    end
    return false, 'invalid_action'
end)

local function canCreate(source)
    return IsPlayerAceAllowed(source, 'ox_property.admin') or IsPlayerAceAllowed(source, 'command.propertycreate')
end
lib.callback.register('ox_property:canCreate', canCreate)

lib.callback.register('ox_property:create', function(source, data)
    if not canCreate(source) then
        return false, 'not_permitted'
    end
    local player = Ox.GetPlayer(source)
    if
        not player
        or type(data) ~= 'table'
        or type(data.label) ~= 'string'
        or #data.label < 1
        or #data.label > 80
        or not PropertyAmount(data.price)
        or not PropertyConfig.interiors[data.interior]
    then
        return false, 'invalid_property'
    end
    local coords = GetEntityCoords(player.ped)
    local id = ('house:%s:%s'):format(os.time(), source)
    local bucket = 10000 + (MySQL.scalar.await('SELECT COUNT(*) FROM ox_properties') or 0) + 1
    if GetPlayerRoutingBucket(source) ~= 0 then
        return false, 'wrong_instance'
    end
    data = {
        label = data.label,
        price = data.price,
        interior = data.interior,
        entrance = { x = coords.x, y = coords.y, z = coords.z },
        bucket = bucket,
        locked = true,
        components = { { type = 'stash', name = data.label .. ' storage' } },
    }
    registerProperty(id, data)
    MySQL.insert.await('INSERT INTO ox_properties (id, data) VALUES (?, ?)', { id, json.encode(data) })
    sync()
    return true
end)

AddEventHandler('playerDropped', function()
    inside[source] = nil
end)
AddEventHandler('ox:playerLogout', function(playerId)
    if inside[playerId] then
        local property = properties[inside[playerId]]
        local ped = GetPlayerPed(playerId)
        SetPlayerRoutingBucket(playerId, 0)
        SetEntityCoords(ped, property.entrance.x, property.entrance.y, property.entrance.z, false, false, false, false)
        inside[playerId] = nil
    end
end)
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then
        return
    end
    for source, id in pairs(inside) do
        local point = properties[id].entrance
        SetPlayerRoutingBucket(source, 0)
        SetEntityCoords(GetPlayerPed(source), point.x, point.y, point.z, false, false, false, false)
    end
end)
