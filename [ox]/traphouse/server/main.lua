local inventory = exports.ox_inventory
local core = exports.ox_core
local doorlock = exports.ox_doorlock
local logEvents = require 'server.logs'
local doorConfig = Config.FrontDoor.Doorlock

local doorId
local shell
local cooldownUntil = 0
local nextToken = 0
local robbery
local attempts = {}
local reservations = {}

local function log(source, event, message)
    if logEvents[event] then lib.logger(source, event, message) end
end

local function position(source, coords, distance)
    if GetPlayerRoutingBucket(source) ~= 0 then return false end

    local ped = GetPlayerPed(source)
    if ped == 0 or GetEntityHealth(ped) <= 0 then return false end

    return #(GetEntityCoords(ped) - vector3(coords.x, coords.y, coords.z)) <= distance
end

local function ensureShell()
    if shell and DoesEntityExist(shell) then return true end

    local origin = Config.Interior.origin
    local entity = CreateObjectNoOffset(joaat(Config.Interior.model), origin.x, origin.y, origin.z, true, true, false)
    if entity == 0 or not DoesEntityExist(entity) then return false end

    FreezeEntityPosition(entity, true)
    SetEntityOrphanMode(entity, 2)
    shell = entity
    return true
end

lib.callback.register('traphouse:passage', function(source, entering)
    if type(entering) ~= 'boolean' then return end
    local player = core:GetPlayer(source)
    if not player or not player.charId then return end

    local interior = Config.Interior
    if entering then
        if not robbery or not position(source, Config.FrontDoor.coords, Config.FrontDoor.distance) or not ensureShell() then
            return
        end
        return interior.entrance, NetworkGetNetworkIdFromEntity(shell)
    end

    if position(source, interior.entrance, 3.0) then return interior.outside end
end)
local function policePlayers()
    local officers = {}

    for _, playerId in ipairs(GetPlayers()) do
        local source = tonumber(playerId)
        local groups = core:CallPlayer(source, 'getGroups') or {}
        for _, name in ipairs(Config.PoliceJobs) do
            if groups[name] ~= nil then
                officers[#officers + 1] = source
                break
            end
        end
    end

    return officers
end

local function publish()
    GlobalState.traphouse = robbery and {
        id = robbery.id,
        propsReady = robbery.propsReady,
        taken = robbery.taken,
        guards = robbery.guardIds,
    } or false
end

local function syncDoor()
    if not doorId then return false end
    return doorlock:setDoorState(doorId, robbery and 0 or 1)
end

local function loadDoor()
    local door = doorlock:getDoorFromName(doorConfig.name)

    if not door then
        local saved = MySQL.scalar.await('SELECT id FROM ox_doorlock WHERE name = ? LIMIT 1', { doorConfig.name })
        if saved then
            local deadline = GetGameTimer() + 15000
            repeat
                Wait(100)
                door = doorlock:getDoorFromName(doorConfig.name)
            until door or GetGameTimer() >= deadline
            assert(door, ('ox_doorlock has not loaded %s'):format(doorConfig.name))
        else
            doorId = doorlock:createDoor(doorConfig)
        end
    end

    assert(door or doorId, 'Could not register the traphouse door')
    if door then doorId = door.id end
    assert(syncDoor(), 'Could not initialize the traphouse door')
end

local databaseReady = false
local loadingDoor = false

local function initializeDoor()
    if not databaseReady or doorId or loadingDoor then return end
    loadingDoor = true
    local ok, err = pcall(loadDoor)
    loadingDoor = false
    if not ok then
        doorId = nil
        print(('[traphouse] %s'):format(err))
    end
end

publish()
AddEventHandler('ox_doorlock:loaded', initializeDoor)

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS traphouse_state (
            id TINYINT UNSIGNED NOT NULL PRIMARY KEY,
            cooldown_until BIGINT UNSIGNED NOT NULL DEFAULT 0
        ) ENGINE=InnoDB
    ]])
    MySQL.query.await('INSERT IGNORE INTO traphouse_state (id) VALUES (1)')
    cooldownUntil = tonumber(MySQL.scalar.await('SELECT cooldown_until FROM traphouse_state WHERE id = 1')) or 0
    databaseReady = true
    initializeDoor()
    ensureShell()
end)

local function release(source)
    local attempt = attempts[source]
    if not attempt or attempt.committing then return end

    attempts[source] = nil
    if reservations[attempt.key] == source then reservations[attempt.key] = nil end
end

local function cleanup()
    local finished = robbery
    robbery = nil
    publish()
    if not finished then return end

    for _, guard in pairs(finished.guards) do
        if DoesEntityExist(guard.ped) then DeleteEntity(guard.ped) end
    end

    if doorId then syncDoor() end
    print(locale('prints.cooldown_finished'))
end

local function spawnGuards(active)
    local settings = Config.PedParameters

    for _, coords in ipairs(Config.Guards.coords) do
        local model = settings.Ped[math.random(#settings.Ped)]
        local weapon = settings.Weapon[math.random(#settings.Weapon)]
        local ped = CreatePed(4, joaat(model), coords.x, coords.y, coords.z, coords.w, true, true)
        if ped ~= 0 and DoesEntityExist(ped) then
            SetEntityOrphanMode(ped, 2)
            GiveWeaponToPed(ped, joaat(weapon), 255, false, true)
            SetPedArmour(ped, math.random(settings.MinArmor, settings.MaxArmor))
            local netId = NetworkGetNetworkIdFromEntity(ped)
            active.guards[netId] = { ped = ped }
            active.guardIds[#active.guardIds + 1] = netId
        end
    end
end

local function startRobbery(source, attempt)
    if not ensureShell() then return false end

    local cooldown = os.time() + Config.Cooldown * 60 + 5
    local saved, changed = pcall(function()
        return MySQL.update.await('UPDATE traphouse_state SET cooldown_until = ? WHERE id = 1', { cooldown })
    end)
    if not saved or changed ~= 1 then
        print(('[traphouse] Could not save cooldown: %s'):format(changed))
        return false
    end

    cooldownUntil = cooldown
    local player = core:GetPlayer(source)
    if not player or player.charId ~= attempt.charId
        or not position(source, Config.FrontDoor.coords, Config.FrontDoor.distance) then return false end

    local active = { id = attempt.token, taken = {}, guards = {}, guardIds = {}, propsReady = false }
    robbery = active
    if not syncDoor() then
        robbery = nil
        return false
    end

    print(locale('prints.cooldown_started'))
    log(source, 'start_cooldown', ('Started a %d-minute cooldown'):format(Config.Cooldown))
    for _, officer in ipairs(policePlayers()) do
        TriggerClientEvent('traphouse:policeAlert', officer)
    end

    if Config.EnableGuards then spawnGuards(active) end
    publish()

    SetTimeout(5000, function()
        if robbery ~= active then return end
        active.propsReady = true
        publish()
    end)
    SetTimeout(Config.Cooldown * 60000 + 5000, function()
        if robbery == active then cleanup() end
    end)
    return true
end

local function getTarget(source, kind, id)
    if kind == 'FrontDoor' then
        if not doorId or not position(source, Config.FrontDoor.coords, Config.FrontDoor.distance) then
            return nil, 'error.failed_interaction'
        end
        if robbery or cooldownUntil > os.time() then return nil, 'error.cooldown_active' end
        return Config.FrontDoor
    end

    if not robbery or type(id) ~= 'number' or id % 1 ~= 0 then return nil, 'error.failed_interaction' end

    if kind == 'Guard' then
        local guard = Config.EnableLooting and robbery.guards[id]
        if guard and not guard.looted and DoesEntityExist(guard.ped) and GetEntityHealth(guard.ped) <= 0
            and position(source, GetEntityCoords(guard.ped), 2.0) then
            return guard
        end
    elseif kind == 'Vault' or kind == 'Object' then
        local prop = Config.Props[id]
        if robbery.propsReady and prop and not robbery.taken[id] and (prop.vault == true) == (kind == 'Vault')
            and position(source, prop.coords, 3.0) then
            return prop
        end
    end

    return nil, 'error.failed_interaction'
end

local function rollCategory(gun)
    local total = 0
    local categories = {}

    for _, category in pairs(Config.GuardRewards) do
        if type(category) == 'table' and category.items and #category.items > 0 and (category.isGunReward == true) == gun
            and category.chance > 0 then
            total = total + category.chance
            categories[#categories + 1] = category
        end
    end

    if total == 0 then return end

    local roll = math.random(total)
    for _, category in ipairs(categories) do
        roll = roll - category.chance
        if roll <= 0 then
            local amount = category.amount
            return {
                name = category.items[math.random(#category.items)],
                count = amount and math.random(amount.min, amount.max) or 1,
            }
        end
    end
end

local function giveReward(source, name, count)
    return inventory:CanCarryItem(source, name, count) and inventory:AddItem(source, name, count)
end

local function lootGuard(source, guard)
    if not guard.rewards then
        local config = Config.GuardRewards
        local count = math.random(config.itemRange.min, config.itemRange.max)
        guard.rewards = {}
        local gun = math.random(100) <= config.weaponChance and rollCategory(true)
        if gun then
            guard.rewards[1] = gun
            count = count - 1
        end
        for _ = 1, count do
            local reward = rollCategory(false)
            if reward then guard.rewards[#guard.rewards + 1] = reward end
        end
    end

    while #guard.rewards > 0 do
        local reward = guard.rewards[1]
        if not giveReward(source, reward.name, reward.count) then return false end
        table.remove(guard.rewards, 1)
        log(source, 'loot_guards', ('Received %d × %s'):format(reward.count, reward.name))
    end

    guard.looted = true
    return true
end

local function validateAttempt(source, token)
    local attempt = attempts[source]
    if not attempt or attempt.token ~= token or attempt.committing then return end
    local player = core:GetPlayer(source)
    if not player or player.charId ~= attempt.charId or GetGameTimer() >= attempt.expires
        or (attempt.kind ~= 'FrontDoor' and attempt.robbery ~= robbery) then
        release(source)
        return
    end

    local target, reason = getTarget(source, attempt.kind, attempt.id)
    if not target then
        release(source)
        return nil, nil, reason
    end
    return attempt, target
end

lib.callback.register('traphouse:begin', function(source, kind, id)
    if type(kind) ~= 'string' or not Config.Actions[kind] then return false end
    local player = core:GetPlayer(source)
    if not player or not player.charId then return false end

    local target, reason = getTarget(source, kind, id)
    if not target then return false, reason end

    local now = GetGameTimer()
    local key = kind == 'FrontDoor' and kind or ('%s:%d'):format(kind, id)
    local owner = reservations[key]
    if owner and attempts[owner].expires <= now then release(owner) end
    local previous = attempts[source]
    if previous and previous.expires <= now then release(source) end
    if reservations[key] or attempts[source] then return false, 'error.failed_interaction' end

    if kind == 'FrontDoor' and #policePlayers() < Config.MinimumCops then return false, 'error.not_enough_cops' end
    local item = Config.Items[kind]
    if item then
        local hasItem = inventory:GetItemCount(source, item.Name) > 0
        local event = kind == 'FrontDoor' and 'has_frontdoor_item' or 'has_vault_item'
        log(source, event, ('%s: %s'):format(item.Name, tostring(hasItem)))
        if not hasItem then return false, 'error.missing_required_item' end
    end

    nextToken = nextToken + 1
    attempts[source] = {
        token = nextToken,
        charId = player.charId,
        kind = kind,
        id = id,
        key = key,
        expires = now + 90000,
        robbery = robbery,
    }
    reservations[key] = source
    return nextToken
end)

lib.callback.register('traphouse:prepare', function(source, token)
    local attempt, _, reason = validateAttempt(source, token)
    if not attempt or attempt.finishAt then return false, reason end

    local item = Config.Items[attempt.kind]
    if item then
        if inventory:GetItemCount(source, item.Name) == 0 then
            release(source)
            return false, 'error.missing_required_item'
        end
        if math.random(100) <= item.Chance then
            if not inventory:RemoveItem(source, item.Name, 1) then
                release(source)
                return false, 'error.missing_required_item'
            end
            log(source, 'remove_item', ('Used %s'):format(item.Name))
        end
    end

    local range = Config.Actions[attempt.kind].duration
    local duration = math.random(range[1], range[2])
    attempt.finishAt = GetGameTimer() + duration
    attempt.expires = attempt.finishAt + 15000
    return duration
end)

lib.callback.register('traphouse:finish', function(source, token)
    local attempt, target, reason = validateAttempt(source, token)
    if not attempt or not attempt.finishAt or GetGameTimer() + 100 < attempt.finishAt then return false, reason end

    attempt.committing = true
    local ok, completed = pcall(function()
        if attempt.kind == 'FrontDoor' then return startRobbery(source, attempt) end

        local active = attempt.robbery
        if attempt.kind == 'Guard' then
            if not lootGuard(source, target) then return false end
            DeleteEntity(target.ped)
            active.guards[attempt.id] = nil
            for index, netId in ipairs(active.guardIds) do
                if netId == attempt.id then
                    table.remove(active.guardIds, index)
                    break
                end
            end
        else
            local reward = target.item
            if reward then
                local count = math.random(reward.min, reward.max)
                if not giveReward(source, reward.name, count) then return false end
                log(source, 'give_object', ('Received %d × %s'):format(count, reward.name))
            end
            active.taken[attempt.id] = true
        end

        if robbery == active then publish() end
        return true
    end)

    attempt.committing = false
    release(source)
    if not ok then
        print(('[traphouse] Interaction failed: %s'):format(completed))
        return false
    end
    return completed
end)

RegisterNetEvent('traphouse:cancel', function(token)
    local playerId = source
    local attempt = attempts[playerId]
    if attempt and attempt.token == token then release(playerId) end
end)

AddEventHandler('playerDropped', function()
    release(source)
end)

AddEventHandler('ox:playerLogout', function(playerId)
    release(playerId)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == 'ox_doorlock' then
        doorId = nil
    elseif resource == cache.resource then
        cleanup()
        if not shell or not DoesEntityExist(shell) then return end

        local origin, outside = Config.Interior.origin, Config.Interior.outside
        for _, playerId in ipairs(GetPlayers()) do
            local ped = GetPlayerPed(tonumber(playerId))
            if ped ~= 0 and #(GetEntityCoords(ped) - origin) < 10.0 then
                SetEntityCoords(ped, outside.x, outside.y, outside.z, false, false, false, false)
                SetEntityHeading(ped, outside.w)
            end
        end
        DeleteEntity(shell)
    end
end)
