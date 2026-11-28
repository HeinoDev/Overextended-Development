local inventory = exports.ox_inventory
local jobs, reserved = {}, {}
local sequence = 0

local function distance(a, b)
    return math.sqrt((a.x - b.x)^2 + (a.y - b.y)^2 + (a.z - b.z)^2)
end

local function near(src, coords, radius)
    local ped = GetPlayerPed(src)
    return ped ~= 0 and GetEntityHealth(ped) > 0 and distance(GetEntityCoords(ped), coords) <= radius
end

local function player(src)
    local value = exports.ox_core:GetPlayer(src)
    return value and value.charId and value or nil
end

local function cooldown(job, seconds)
    SetResourceKvpInt(job.kind .. ':' .. job.charId, os.time() + seconds)
end

local function snapshot(job)
    return { kind = job.kind, stage = job.stage, netId = job.netId, locations = job.locations,
        opened = job.opened, parts = job.parts, model = job.model,
        target = job.vehicle and DoesEntityExist(job.vehicle) and GetEntityCoords(job.vehicle) or nil }
end

local function saveRewards(job)
    local key = 'reward:' .. job.charId
    if #job.rewards == 0 then DeleteResourceKvp(key)
    else SetResourceKvp(key, json.encode({ kind = job.kind, rewards = job.rewards })) end
end

local function pendingRewards(src)
    local value = player(src)
    if jobs[src] then return value and jobs[src].charId == value.charId and jobs[src] or nil end
    local saved = value and GetResourceKvpString('reward:' .. value.charId)
    if not saved then return end
    local ok, data = pcall(json.decode, saved)
    if not ok or type(data) ~= 'table' or (data.kind ~= 'garage' and data.kind ~= 'chop') or type(data.rewards) ~= 'table' then return end
    jobs[src] = { owner = src, charId = value.charId, kind = data.kind, stage = 'payout',
        locations = {}, opened = {}, parts = {}, rewards = data.rewards }
    return jobs[src]
end

local function sync(src, job)
    TriggerClientEvent('ox_illegalactivities:job', src, job and snapshot(job) or false)
end

local function deleteVehicle(job)
    if job.vehicle and DoesEntityExist(job.vehicle) then DeleteEntity(job.vehicle) end
    job.vehicle, job.netId = nil, nil
end

local function stop(src, failed)
    local job = jobs[src]
    if not job or job.paying then return end
    jobs[src] = nil
    for _, index in ipairs(job.locations) do reserved[job.kind .. index] = nil end
    if job.kind == 'garage' then
        for index in pairs(job.opened) do TriggerClientEvent('ox_illegalactivities:door', -1, Config.garage.locations[index], false) end
    end
    deleteVehicle(job)
    if failed then cooldown(job, Config.failCooldown) end
    sync(src)
end

local function session(src)
    local job, value = jobs[src], player(src)
    if job and value and job.charId == value.charId then return job end
end

local function spawn(job, index)
    local coords = Config[job.kind].locations[index]
    for _, veh in ipairs(GetAllVehicles()) do
        if distance(GetEntityCoords(veh), coords) < 4 then return false end
    end
    local veh = CreateVehicleServerSetter(joaat(job.model), 'automobile', coords.x, coords.y, coords.z, coords.w)
    if veh == 0 then return false end
    job.vehicle, job.netId = veh, NetworkGetNetworkIdFromEntity(veh)
    SetEntityOrphanMode(veh, 2)
    SetEntityRoutingBucket(veh, job.bucket)
    SetVehicleNumberPlateText(veh, ('IL%06d'):format(math.random(0, 999999)))
    SetVehicleDoorsLocked(veh, 2)
    Entity(veh).state:set('oxIllegalJob', { owner = job.owner, kind = job.kind }, true)
    return true
end

local function device(src)
    for _, item in pairs(inventory:GetInventoryItems(src) or {}) do
        if item.name == Config.garage.tool then
            local durability = item.metadata and item.metadata.durability or 100
            if durability > 100 then durability = (durability - os.time()) / ((item.metadata.degrade or 60) * 60) * 100 end
            if durability > 0 then return item.slot, durability end
        end
    end
end

local function police(event, ...)
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local groups = exports.ox_core:CallPlayer(src, 'getGroups') or {}
        for group in pairs(groups) do
            if Config.police[group] then
                TriggerClientEvent('ox_illegalactivities:' .. event, src, ...)
                break
            end
        end
    end
end

lib.callback.register('ox_illegalactivities:start', function(src, kind)
    local cfg, value = Config[kind], player(src)
    if (kind ~= 'garage' and kind ~= 'chop') or not value or not near(src, cfg.contact, 4) then return false, 'Du kan ikke tage en ordre her.' end
    local existing = pendingRewards(src)
    if existing then sync(src, existing) return false, 'Afslut din nuværende ordre eller hent din ventende betaling.' end
    local left = GetResourceKvpInt(kind .. ':' .. value.charId) - os.time()
    if left > 0 then return false, ('Kom tilbage om %d sekunder.'):format(left) end
    if kind == 'garage' and not device(src) then return false, 'Du skal bruge en lockpick med holdbarhed.' end
    local available = {}
    for index in ipairs(cfg.locations) do
        if not reserved[kind .. index] then available[#available + 1] = index end
    end
    local count = math.min(kind == 'garage' and 3 or 1, #available)
    if count == 0 then return false, 'Alle steder er optaget. Prøv igen senere.' end
    local job = { owner = src, charId = value.charId, bucket = GetPlayerRoutingBucket(src), kind = kind,
        stage = kind == 'garage' and 'search' or 'steal', locations = {}, opened = {}, parts = {},
        model = cfg.models[math.random(#cfg.models)], expires = os.time() + Config.lifetime }
    for _ = 1, count do
        local index = table.remove(available, math.random(#available))
        job.locations[#job.locations + 1] = index
        reserved[kind .. index] = true
    end
    job.winner = job.locations[math.random(count)]
    jobs[src] = job
    if kind == 'chop' and not spawn(job, job.winner) then
        stop(src)
        return false, 'Parkeringspladsen er optaget. Prøv igen.'
    end
    cooldown(job, cfg.cooldown)
    sync(src, job)
    return true
end)

local function allowed(src, job, action, index)
    if GetPlayerRoutingBucket(src) ~= job.bucket then return false end
    if action == 'garage' then
        for _, location in ipairs(job.locations) do
            if location == index and not job.opened[index] and job.stage == 'search' then
                return near(src, Config.garage.locations[index], 12) and device(src) ~= nil
            end
        end
        return false
    end
    local veh = job.vehicle
    if not veh or not DoesEntityExist(veh) or not near(src, GetEntityCoords(veh), 6) then return false end
    if action == 'unlock' then return job.stage == 'steal' end
    if action == 'tracker' then
        return job.kind == 'garage' and job.stage == 'tracker' and GetPedInVehicleSeat(veh, -1) == GetPlayerPed(src)
            and GetEntitySpeed(veh) * 3.6 >= Config.garage.minSpeed and device(src) ~= nil
    end
    if action == 'part' then
        return job.kind == 'chop' and job.stage == 'strip' and type(index) == 'number' and index % 1 == 0
            and Config.parts[index] ~= nil and not job.parts[index]
            and near(src, Config.chop.contact, Config.chop.radius + 5)
            and distance(GetEntityCoords(veh), Config.chop.contact) <= Config.chop.radius
    end
    return false
end

lib.callback.register('ox_illegalactivities:begin', function(src, action, index)
    local job = session(src)
    if not job or job.stage == 'payout' or (job.action and job.action.expires > os.time()) or not allowed(src, job, action, index) then return false end
    sequence = sequence + 1
    job.action = { name = action, index = index, token = sequence, at = GetGameTimer(), expires = os.time() + 120 }
    return sequence
end)

local function pay(src, job)
    if job.paying then return false end
    job.paying = true
    for index = #job.rewards, 1, -1 do
        local reward = job.rewards[index]
        if inventory:CanCarryItem(src, reward.item, reward.count) and inventory:AddItem(src, reward.item, reward.count) then
            table.remove(job.rewards, index)
            saveRewards(job)
        end
    end
    job.paying = false
    if #job.rewards > 0 then return false, 'Gør plads i tasken og hent resten af betalingen hos kontakten.' end
    stop(src)
    return true, 'Ordren er færdig. Du har fået din betaling.'
end

lib.callback.register('ox_illegalactivities:finish', function(src, token, success)
    local job = session(src)
    local work = job and job.action
    if not work or work.token ~= token then return false end
    job.action = nil
    if work.expires < os.time() or not allowed(src, job, work.name, work.index) then return false, 'Du er ikke længere ved opgaven.' end
    if work.name == 'garage' or work.name == 'tracker' then
        local slot, durability = device(src)
        if not slot then return false end
        inventory:SetDurability(src, slot, math.max(0, durability - (success == true and 10 or 25)))
    end
    if success ~= true then return false, 'Det mislykkedes. Prøv igen.' end
    if GetGameTimer() - work.at < (work.name == 'part' and 4000 or 2000) then return false, 'Opgaven blev afsluttet for hurtigt.' end
    if work.name == 'garage' then
        if work.index == job.winner and not spawn(job, work.index) then return false, 'Der er ikke plads til bilen. Prøv igen.' end
        job.opened[work.index] = true
        TriggerClientEvent('ox_illegalactivities:door', -1, Config.garage.locations[work.index])
        if work.index ~= job.winner then sync(src, job) return true, 'Garagen er tom. Prøv den næste.' end
        job.stage = 'steal'
        police('alert', GetEntityCoords(job.vehicle))
    elseif work.name == 'unlock' then
        SetVehicleDoorsLocked(job.vehicle, 1)
        job.stage = job.kind == 'garage' and 'tracker' or 'deliver'
        police('alert', GetEntityCoords(job.vehicle))
    elseif work.name == 'tracker' then
        job.stage = 'deliver'
    else
        job.parts[work.index] = true
        Entity(job.vehicle).state:set('oxIllegalParts', job.parts, true)
        local count = 0
        for _ in pairs(job.parts) do count = count + 1 end
        if count == #Config.parts then
            job.stage = 'payout'
            job.rewards = { { item = 'scrapmetal', count = math.random(Config.chop.reward.min, Config.chop.reward.max) } }
            saveRewards(job)
            deleteVehicle(job)
            sync(src, job)
            return pay(src, job)
        end
    end
    sync(src, job)
    return true
end)

lib.callback.register('ox_illegalactivities:deliver', function(src)
    local job = session(src)
    if not job or not near(src, Config[job.kind].contact, job.kind == 'chop' and Config.chop.radius or 6) then return false end
    if job.stage == 'payout' then return pay(src, job) end
    local veh = job.vehicle
    if job.stage ~= 'deliver' or not veh or not DoesEntityExist(veh) or GetEntitySpeed(veh) > 1
        or distance(GetEntityCoords(veh), Config[job.kind].contact) > (job.kind == 'chop' and Config.chop.radius or 6)
        or GetPedInVehicleSeat(veh, -1) ~= GetPlayerPed(src) then return false, 'Kør ordrebilen hen til kontakten og hold stille.' end
    if job.kind == 'chop' then
        job.stage = 'strip'
        FreezeEntityPosition(veh, true)
        sync(src, job)
        return true, 'Stig ud. Fjern hjul, døre, motorhjelm og bagklap med dit tredje øje.'
    end
    local condition = math.max(0.4, math.min(1, (GetVehicleBodyHealth(veh) + GetVehicleEngineHealth(veh)) / 2000))
    job.stage = 'payout'
    job.rewards = { { item = 'black_money', count = math.floor(math.random(Config.garage.payout.min, Config.garage.payout.max) * condition) } }
    saveRewards(job)
    deleteVehicle(job)
    sync(src, job)
    return pay(src, job)
end)

lib.callback.register('ox_illegalactivities:state', function(src)
    local job = session(src) or pendingRewards(src)
    return job and snapshot(job) or false
end)

RegisterNetEvent('ox_illegalactivities:cancel', function()
    local job = session(source)
    if job and job.stage ~= 'payout' then stop(source, true) end
end)
AddEventHandler('playerDropped', function() stop(source, true) end)
AddEventHandler('ox:playerLogout', function(src) stop(src, true) end)
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, job in pairs(jobs) do deleteVehicle(job) end
end)

CreateThread(function()
    while true do
        Wait(10000)
        for src, job in pairs(jobs) do
            if job.stage ~= 'payout' then
                if job.expires < os.time() or not session(src) or (job.vehicle and (not DoesEntityExist(job.vehicle) or GetEntityHealth(job.vehicle) <= 0)) then
                    stop(src, true)
                elseif job.kind == 'garage' and job.stage == 'tracker' then
                    police('tracking', src, GetEntityCoords(job.vehicle))
                end
            end
        end
    end
end)
