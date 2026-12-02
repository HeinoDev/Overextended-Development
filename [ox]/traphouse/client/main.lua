local target = exports.ox_target
local objects = {}
local guardTargets = {}
local guardOwners = {}
local propZones = {}
local active
local busy = false
local mapBlip
local alertBlip
local alertVersion = 0
local guardGroup = joaat('TRAPHOUSE_GUARDS')
local playerGroup = joaat('PLAYER')

local function interact(kind, id)
    if busy then return end
    busy = true

    local token, reason = lib.callback.await('traphouse:begin', false, kind, id)
    if token then
        local hack = Config.Hacking[kind]
        if hack and hack.Enable and not lib.skillCheck(hack.difficulty, Config.Hacking.inputs) then
            reason = 'error.failed_hack'
        else
            local duration
            duration, reason = lib.callback.await('traphouse:prepare', false, token)
            if duration then
                local action = Config.Actions[kind]
                if lib.progressBar({
                    label = locale(action.label),
                    duration = duration,
                    canCancel = true,
                    disable = { move = true, car = true, combat = true },
                    anim = action.anim,
                }) then
                    local completed
                    completed, reason = lib.callback.await('traphouse:finish', false, token)
                    if completed then
                        busy = false
                        return
                    end
                    reason = reason or 'error.failed_interaction'
                end
            end
        end
        TriggerServerEvent('traphouse:cancel', token)
    else
        reason = reason or 'error.failed_interaction'
    end

    busy = false
    if reason then lib.notify({ type = 'error', description = locale(reason) }) end
end

local function travel(entering)
    if busy then return end
    busy = true

    local ok, coords, shellId = pcall(lib.callback.await, 'traphouse:passage', false, entering)
    if not ok or not coords then
        busy = false
        lib.notify({ type = 'error', description = locale('error.failed_interaction') })
        return
    end

    DoScreenFadeOut(200)
    while not IsScreenFadedOut() do Wait(0) end

    local ped = cache.ped
    local deadline = GetGameTimer() + 5000
    FreezeEntityPosition(ped, true)
    SetEntityCoordsNoOffset(ped, coords.x, coords.y, coords.z, false, false, false)
    SetEntityHeading(ped, coords.w)

    repeat
        RequestCollisionAtCoord(coords.x, coords.y, coords.z)
        Wait(0)
    until (not shellId or NetworkDoesEntityExistWithNetworkId(shellId)) and HasCollisionLoadedAroundEntity(ped)
        or GetGameTimer() >= deadline

    if shellId and (not NetworkDoesEntityExistWithNetworkId(shellId) or not HasCollisionLoadedAroundEntity(ped)) then
        local outside = Config.Interior.outside
        RequestCollisionAtCoord(outside.x, outside.y, outside.z)
        SetEntityCoordsNoOffset(ped, outside.x, outside.y, outside.z, false, false, false)
        SetEntityHeading(ped, outside.w)
        lib.notify({ type = 'error', description = locale('error.failed_interaction') })
    end

    FreezeEntityPosition(ped, false)
    DoScreenFadeIn(200)
    busy = false
end

local function removeProp(id)
    local object = objects[id]
    if object then
        DeleteEntity(object.entity)
        objects[id] = nil
    end
    if propZones[id] then
        target:removeZone(propZones[id])
        propZones[id] = nil
    end
end

local function clearScene()
    for id in pairs(objects) do removeProp(id) end
    for netId in pairs(guardTargets) do target:removeEntity(netId, 'traphouse:guard') end
    guardTargets = {}
    guardOwners = {}
    active = nil
end

local function syncProps(snapshot)
    for id, prop in ipairs(Config.Props) do
        local taken = snapshot.taken[id] or snapshot.taken[tostring(id)]
        local model = not taken and prop.model or prop.vault and Config.OpenedVaultModel
        local current = objects[id]
        if current and current.model ~= model then
            removeProp(id)
            current = nil
        end

        if model and not current then
            local hash = lib.requestModel(model)
            local latest = GlobalState.traphouse
            if not latest or latest.id ~= snapshot.id then
                SetModelAsNoLongerNeeded(hash)
                return
            end

            local coords = prop.coords
            local entity = CreateObjectNoOffset(hash, coords.x, coords.y, coords.z, false, false, false)
            SetModelAsNoLongerNeeded(hash)
            if entity ~= 0 then
                SetEntityRotation(entity, prop.rotation.x, prop.rotation.y, coords.w, 2, true)
                FreezeEntityPosition(entity, true)
                objects[id] = { entity = entity, model = model }
                if not taken then
                    propZones[id] = target:addSphereZone({
                        coords = vector3(coords.x + (prop.adjustX or 0), coords.y + (prop.adjustY or 0),
                            coords.z + (prop.adjustZ or 0)),
                        radius = prop.distance or 0.2,
                        debug = Config.TraphouseDebug,
                        options = {{
                            name = ('traphouse:prop:%d'):format(id),
                            icon = 'fas fa-hand',
                            label = locale(prop.label),
                            distance = 3.0,
                            canInteract = function() return not busy end,
                            onSelect = function() interact(prop.vault and 'Vault' or 'Object', id) end,
                        }},
                    })
                end
            end
        end
    end
end

local function configureGuard(ped)
    local settings = Config.PedParameters
    local state = Entity(ped).state
    if not state.traphouseGuardConfigured and not IsEntityDead(ped) then
        SetEntityMaxHealth(ped, settings.Health)
        SetEntityHealth(ped, settings.Health)
        state:set('traphouseGuardConfigured', true, true)
    end

    SetPedDropsWeaponsWhenDead(ped, false)
    SetPedSuffersCriticalHits(ped, settings.Headshots)
    SetCanAttackFriendly(ped, false, true)
    SetPedCombatAttributes(ped, 46, true)
    SetPedCombatAttributes(ped, 0, false)
    SetPedCombatAbility(ped, settings.CombatAbility)
    SetPedAsCop(ped, true)
    SetPedAccuracy(ped, settings.Accuracy)
    SetPedCombatRange(ped, settings.CombatRange)
    SetPedCombatMovement(ped, settings.CombatMovement)
    SetPedFleeAttributes(ped, 0, false)
    SetPedCanRagdoll(ped, settings.CanRagdoll)
    SetPedRelationshipGroupHash(ped, guardGroup)
    TaskCombatHatedTargetsAroundPed(ped, Config.Point.distance, 0)
end

local function syncGuards(snapshot)
    local present = {}
    for _, netId in ipairs(snapshot.guards) do
        present[netId] = true
        local ped = NetworkDoesEntityExistWithNetworkId(netId) and NetToPed(netId) or 0

        if ped ~= 0 and NetworkHasControlOfEntity(ped) then
            if guardOwners[netId] ~= ped then
                guardOwners[netId] = ped
                configureGuard(ped)
            end
        else
            guardOwners[netId] = nil
        end

        if ped == 0 and guardTargets[netId] then
            target:removeEntity(netId, 'traphouse:guard')
            guardTargets[netId] = nil
        end

        if ped ~= 0 and Config.EnableLooting and not guardTargets[netId] then
            guardTargets[netId] = true
            target:addEntity(netId, {{
                name = 'traphouse:guard',
                icon = 'fas fa-circle',
                label = locale('target.loot_body'),
                distance = 1.5,
                canInteract = function(entity)
                    return not busy and IsPedOnFoot(cache.ped) and IsPedDeadOrDying(entity, true)
                end,
                onSelect = function() interact('Guard', netId) end,
            }})
        end
    end

    for netId in pairs(guardTargets) do
        if not present[netId] then
            target:removeEntity(netId, 'traphouse:guard')
            guardTargets[netId] = nil
        end
    end
    for netId in pairs(guardOwners) do
        if not present[netId] then guardOwners[netId] = nil end
    end
end

local function createBlip(coords, sprite, display, scale, colour, name)
    local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip, sprite)
    SetBlipDisplay(blip, display)
    SetBlipScale(blip, scale)
    SetBlipColour(blip, colour)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(name)
    EndTextCommandSetBlipName(blip)
    return blip
end

local door = Config.FrontDoor
local frontZone = target:addSphereZone({
    coords = door.coords,
    radius = door.radius,
    debug = Config.TraphouseDebug,
    options = {{
        name = 'traphouse:front',
        icon = 'fas fa-door-open',
        label = locale('target.unlock_front_door'),
        distance = door.distance,
        canInteract = function() return not busy and not GlobalState.traphouse end,
        onSelect = function() interact('FrontDoor') end,
    }, {
        name = 'traphouse:enter',
        icon = 'fas fa-door-open',
        label = locale('target.enter'),
        distance = door.distance,
        canInteract = function() return GlobalState.traphouse and not busy end,
        onSelect = function() travel(true) end,
    }},
})

local entrance = Config.Interior.entrance
local exitZone = target:addSphereZone({
    coords = vector3(entrance.x, entrance.y, entrance.z),
    radius = 1.0,
    debug = Config.TraphouseDebug,
    options = {{
        name = 'traphouse:exit',
        icon = 'fas fa-door-open',
        label = locale('target.exit'),
        distance = 2.0,
        canInteract = function() return not busy end,
        onSelect = function() travel(false) end,
    }},
})

CreateThread(function()
    local blip = Config.Blip
    if blip.Enable then
        mapBlip = createBlip(blip.Coordinates, blip.Sprite, blip.Display, blip.Scale, blip.Colour, blip.Name)
        SetBlipAsShortRange(mapBlip, true)
    end

    AddRelationshipGroup('TRAPHOUSE_GUARDS')
    SetRelationshipBetweenGroups(0, guardGroup, guardGroup)
    SetRelationshipBetweenGroups(5, guardGroup, playerGroup)
    SetRelationshipBetweenGroups(5, playerGroup, guardGroup)

    while true do
        local snapshot = GlobalState.traphouse
        local nearby = snapshot and #(GetEntityCoords(cache.ped) - Config.Interior.origin) < 12.0
        if nearby then
            if active ~= snapshot.id then
                clearScene()
                active = snapshot.id
            end
            if snapshot.propsReady then syncProps(snapshot) end
            syncGuards(snapshot)
        elseif active then
            clearScene()
        end
        Wait(500)
    end
end)

RegisterNetEvent('traphouse:policeAlert', function()
    if source ~= 65535 then return end

    local alert = Config.PoliceAlert
    lib.notify({ type = 'warning', title = alert.title, description = alert.description })
    if alertBlip then RemoveBlip(alertBlip) end
    alertBlip = createBlip(Config.Point.coords, alert.sprite, 4, 1.0, 1, alert.title)
    alertVersion = alertVersion + 1
    local version = alertVersion
    SetTimeout(alert.duration, function()
        if alertVersion ~= version then return end
        RemoveBlip(alertBlip)
        alertBlip = nil
    end)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= cache.resource then return end
    clearScene()
    target:removeZone(frontZone)
    target:removeZone(exitZone)
    if mapBlip then RemoveBlip(mapBlip) end
    if alertBlip then RemoveBlip(alertBlip) end
end)
