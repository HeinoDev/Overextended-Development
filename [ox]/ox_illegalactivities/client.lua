local job, busy, wheelPromise, camera
local uiReady = false
local blips, zones, contacts, doors, applied, trackers = {}, {}, {}, {}, {}, {}
local alerts = {}
local target = exports.ox_target
local resource = GetCurrentResourceName()

local function notify(message, success)
    if message then lib.notify({ title = 'Ulovlige aktiviteter', description = message, type = success and 'success' or 'error' }) end
end

local function call(action, ...)
    local success, message = lib.callback.await('ox_illegalactivities:' .. action, false, ...)
    notify(message, success)
    return success
end

local function closeWheel(success)
    SendNUIMessage({ action = 'wheel:hide' })
    SetNuiFocus(false, false)
    if camera then RenderScriptCams(false, false, 0, true, true) DestroyCam(camera, false) camera = nil end
    if wheelPromise then local pending = wheelPromise wheelPromise = nil pending:resolve(success == true) end
end

RegisterNUICallback('result', function(data, cb)
    cb({})
    if wheelPromise then closeWheel(type(data) == 'table' and data.success == true) end
end)

RegisterNUICallback('ready', function(_, cb) uiReady = true cb({}) end)

local function wheelGame(vehicle, part)
    if not uiReady then notify('Værkstedsvisningen er ikke klar endnu. Prøv igen.', false) return false end
    local bone = GetEntityBoneIndexByName(vehicle, part.bone)
    if bone == -1 then return false end
    local point = GetWorldPositionOfEntityBone(vehicle, bone)
    local center = GetEntityCoords(vehicle)
    local outside = vec3(point.x - center.x, point.y - center.y, 0)
    local position = point + outside * 1.8 + vec3(0, 0, 0.5)
    camera = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', position.x, position.y, position.z, 0, 0, 0, 48.0, true, 2)
    PointCamAtCoord(camera, point.x, point.y, point.z)
    RenderScriptCams(true, true, 300, true, true)
    wheelPromise = promise.new()
    local pending = wheelPromise
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(false)
    SendNUIMessage({ action = 'wheel:show', label = part.label })
    CreateThread(function()
        local expires = GetGameTimer() + 90000
        while wheelPromise == pending do
            if GetGameTimer() > expires or IsEntityDead(cache.ped) or not DoesEntityExist(vehicle)
                or #(GetEntityCoords(cache.ped) - GetEntityCoords(vehicle)) > 6 then closeWheel(false) break end
            Wait(100)
        end
    end)
    return Citizen.Await(pending)
end

local function perform(action, index)
    if busy or not job then return end
    busy = true
    local token = lib.callback.await('ox_illegalactivities:begin', false, action, index)
    if not token then busy = false notify('Du kan ikke gøre det her lige nu.', false) return end
    ---@type boolean?
    local success = false
    local vehicle = job.netId and NetToVeh(job.netId)
    if action == 'part' and vehicle and DoesEntityExist(vehicle) then
        local part = Config.parts[index]
        TaskTurnPedToFaceEntity(cache.ped, vehicle, 500)
        Wait(500)
        lib.requestAnimDict('mini@repair')
        TaskPlayAnim(cache.ped, 'mini@repair', 'fixing_a_ped', 3.0, 3.0, -1, 1, 0, false, false, false)
        if part.wheel ~= nil then success = wheelGame(vehicle, part)
        else success = lib.skillCheck({ 'easy', 'medium', 'medium' }, { 'w', 'a', 's', 'd' }) end
        ClearPedTasks(cache.ped)
        if success then
            success = lib.progressCircle({ duration = 4000, label = 'Afmonterer ' .. part.label:lower(), canCancel = true,
                position = 'bottom', disable = { move = true, car = true, combat = true },
                anim = { dict = 'mini@repair', clip = 'fixing_a_ped' },
                prop = { model = 'prop_tool_wrench', pos = vec3(0.1, 0, 0), rot = vec3(0, 0, 90) } })
        end
    else
        local tracker = action == 'tracker'
        success = lib.progressCircle({ duration = 2500, label = tracker and 'Forbinder til sporingen' or 'Forbinder til låsen',
            canCancel = true, position = 'bottom', disable = { move = not tracker, car = not tracker, combat = true } })
        if success then
            if tracker then
                CreateThread(function()
                    Wait(0)
                    while busy and lib.skillCheckActive() do
                        SetNuiFocusKeepInput(true)
                        DisablePlayerFiring(cache.playerId, true)
                        DisableControlAction(0, 24, true)
                        DisableControlAction(0, 25, true)
                        Wait(0)
                    end
                    SetNuiFocusKeepInput(false)
                end)
            end
            success = lib.skillCheck(action == 'unlock' and { 'easy', 'medium', 'medium' } or { 'medium', 'hard', 'medium' }, tracker and { 'e' } or { 'w', 'a', 's', 'd' })
        end
    end
    call('finish', token, success == true)
    busy = false
end

local function mapBlip(coords, label, colour, route)
    local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip, 225)
    SetBlipColour(blip, colour)
    SetBlipScale(blip, 0.8)
    SetBlipRoute(blip, route == true)
    BeginTextCommandSetBlipName('STRING') AddTextComponentString(label) EndTextCommandSetBlipName(blip)
    return blip
end

local function clearMarkers()
    for _, blip in ipairs(blips) do RemoveBlip(blip) end
    for _, zone in ipairs(zones) do target:removeZone(zone) end
    blips, zones = {}, {}
    lib.hideTextUI()
end

RegisterNetEvent('ox_illegalactivities:job', function(value)
    clearMarkers()
    job = value or nil
    if not job then
        if wheelPromise then closeWheel(false) end
        if busy then
            if lib.skillCheckActive() then lib.cancelSkillCheck() end
            if lib.progressActive() then lib.cancelProgress() end
        end
        return
    end
    local cfg = Config[job.kind]
    if job.kind == 'garage' then
        for index in pairs(job.opened) do TriggerEvent('ox_illegalactivities:door', Config.garage.locations[index]) end
    end
    if job.stage == 'search' then
        for _, index in ipairs(job.locations) do
            if not job.opened[index] then
                local coords = Config.garage.locations[index]
                blips[#blips + 1] = mapBlip(coords, 'Mulig garage', 5)
                zones[#zones + 1] = target:addSphereZone({ coords = vec3(coords.x, coords.y, coords.z), radius = 10,
                    options = { { name = 'illegal_garage_' .. index, label = 'Hack garageport', icon = 'fa-solid fa-laptop-code',
                        canInteract = function() return not busy end, onSelect = function() perform('garage', index) end } } })
            end
        end
        lib.showTextUI('Find og hack en af de markerede garager', { icon = 'warehouse' })
    elseif job.stage == 'steal' then
        local coords = job.target or cfg.locations[job.locations[1]]
        blips[1] = mapBlip(coords, 'Ordrebil', 5, true)
        lib.showTextUI('Find ordrebilen og dirk låsen med dit tredje øje', { icon = 'car' })
    elseif job.stage == 'tracker' then
        lib.showTextUI(('[G] Fjern GPS-sporing · kør mindst %d km/t'):format(Config.garage.minSpeed), { icon = 'satellite-dish' })
    elseif job.stage == 'deliver' then
        blips[1] = mapBlip(cfg.contact, 'Aflever ordrebilen', 2, true)
        lib.showTextUI('Kør bilen til kontakten · hold stille og aflever med dit tredje øje', { icon = 'flag-checkered' })
    elseif job.stage == 'strip' then
        local count = 0
        for _ in pairs(job.parts) do count = count + 1 end
        lib.showTextUI(('Afmonter delene med dit tredje øje · %d/%d'):format(count, #Config.parts), { icon = 'wrench' })
    else
        notify('Din betaling venter hos kontakten. Gør plads i tasken.', true)
    end
end)

local function menu(kind)
    local options = {}
    if job then
        options[1] = { title = job.stage == 'payout' and 'Hent betaling' or 'Aflever ordrebilen', icon = 'car',
            onSelect = function() if not busy then call('deliver') end end }
        options[2] = { title = 'Annuller ordren', icon = 'xmark', onSelect = function()
            if not busy and lib.alertDialog({ header = 'Annuller ordre?', content = 'Bilen forsvinder, og du får en kort ventetid.', cancel = true }) == 'confirm' then
                TriggerServerEvent('ox_illegalactivities:cancel')
            end
        end }
    else
        options[1] = { title = kind == 'garage' and 'Tag en garageordre' or 'Tag en chopshop-ordre', icon = 'car',
            description = kind == 'garage' and 'Hack porten, stjæl bilen og fjern GPS-sporingen.' or 'Stjæl bilen, aflever den og afmonter delene.',
            onSelect = function() if not busy then call('start', kind) end end }
    end
    lib.registerContext({ id = 'illegal_contact', title = kind == 'garage' and 'Aftageren' or 'Chopshop', options = options })
    lib.showContext('illegal_contact')
end

CreateThread(function()
    local options = { { name = 'illegal_unlock', label = 'Dirk ordrebilens lås', icon = 'fa-solid fa-lock-open', distance = 2.5,
        canInteract = function(entity) return not busy and job and job.stage == 'steal' and VehToNet(entity) == job.netId end,
        onSelect = function() perform('unlock') end } }
    for index, part in ipairs(Config.parts) do
        options[#options + 1] = { name = 'illegal_part_' .. index, label = 'Afmonter ' .. part.label:lower(), icon = 'fa-solid fa-wrench',
            bones = { part.bone }, distance = 1.8,
            canInteract = function(entity) return not busy and job and job.stage == 'strip' and not job.parts[index]
                and VehToNet(entity) == job.netId and not IsPedInAnyVehicle(cache.ped, false) end,
            onSelect = function() perform('part', index) end }
    end
    target:addGlobalVehicle(options)
    for _, kind in ipairs({ 'garage', 'chop' }) do
        local cfg = Config[kind]
        local zone = target:addSphereZone({ coords = vec3(cfg.contact.x, cfg.contact.y, cfg.contact.z), radius = 3,
            options = { { name = 'illegal_contact_' .. kind, label = kind == 'garage' and 'Tal med aftageren' or 'Tal med mekanikeren',
                icon = 'fa-solid fa-comment', onSelect = function() menu(kind) end } } })
        contacts[#contacts + 1] = { zone = zone }
        local point = lib.points.new({ coords = vec3(cfg.contact.x, cfg.contact.y, cfg.contact.z), distance = 60 })
        contacts[#contacts].point = point
        function point:onEnter()
            lib.requestModel(cfg.ped)
            if not self.inside then return end
            self.ped = CreatePed(4, joaat(cfg.ped), cfg.contact.x, cfg.contact.y, cfg.contact.z - 1, cfg.contact.w, false, false)
            FreezeEntityPosition(self.ped, true) SetEntityInvincible(self.ped, true) SetBlockingOfNonTemporaryEvents(self.ped, true)
            SetModelAsNoLongerNeeded(joaat(cfg.ped))
        end
        function point:onExit() if self.ped then DeleteEntity(self.ped) self.ped = nil end end
    end
    local value = lib.callback.await('ox_illegalactivities:state', false)
    if value then TriggerEvent('ox_illegalactivities:job', value) end
end)

RegisterCommand('illegaltracker', function()
    if not busy and job and job.stage == 'tracker' then perform('tracker') end
end, false)
RegisterKeyMapping('illegaltracker', 'Fjern sporingen fra ordrebilen', 'keyboard', 'G')

RegisterNetEvent('ox_illegalactivities:door', function(coords, open)
    if open == false then
        for hash, position in pairs(doors) do
            if #(position - vec3(coords.x, coords.y, coords.z)) < 10 then DoorSystemSetOpenRatio(hash, 0.0, false, true) end
        end
        return
    end
    for _, obj in ipairs(GetGamePool('CObject')) do
        local position = GetEntityCoords(obj)
        if #(position - vec3(coords.x, coords.y, coords.z)) < 10 then
            local model = GetEntityModel(obj)
            local min, max = GetModelDimensions(model)
            if math.max(max.x - min.x, max.y - min.y) >= 2.5 and max.z - min.z >= 2 and math.min(max.x - min.x, max.y - min.y) < 1 then
                local hash = joaat(('illegal_door_%d'):format(obj))
                if not IsDoorRegisteredWithSystem(hash) then AddDoorToSystem(hash, model, position.x, position.y, position.z, false, false, false) doors[hash] = position end
                DoorSystemSetDoorState(hash, 0, false, false)
                DoorSystemSetOpenRatio(hash, 1.0, false, true)
            end
        end
    end
end)

local function applyParts(vehicle, parts)
    if vehicle == 0 or not DoesEntityExist(vehicle) then return end
    applied[vehicle] = applied[vehicle] or {}
    for index, done in pairs(parts) do
        index = tonumber(index)
        local part = Config.parts[index]
        if done and part and not applied[vehicle][index] then
            applied[vehicle][index] = true
            if part.wheel ~= nil then BreakOffVehicleWheel(vehicle, part.wheel, false, true, true, false)
            else SetVehicleDoorBroken(vehicle, part.door, true) end
        end
    end
end

AddStateBagChangeHandler('oxIllegalParts', nil, function(bag, _, value)
    if type(value) == 'table' then applyParts(GetEntityFromStateBagName(bag), value) end
end)

CreateThread(function()
    while true do
        Wait(2000)
        for _, vehicle in ipairs(GetGamePool('CVehicle')) do
            local parts = Entity(vehicle).state.oxIllegalParts
            if parts then applyParts(vehicle, parts) end
        end
        for entity in pairs(applied) do if not DoesEntityExist(entity) then applied[entity] = nil end end
        if job and job.netId and job.stage ~= 'strip' and NetworkDoesEntityExistWithNetworkId(job.netId) then
            SetVehicleNeedsToBeHotwired(NetToVeh(job.netId), false)
        end
        for owner, data in pairs(trackers) do
            if GetGameTimer() > data.expires then RemoveBlip(data.blip) trackers[owner] = nil end
        end
    end
end)

RegisterNetEvent('ox_illegalactivities:alert', function(coords)
    lib.notify({ title = 'Køretøjstyveri', description = 'En bilalarm er udløst. Positionen er markeret.', type = 'warning' })
    local blip = mapBlip(coords, 'Køretøjstyveri', 1)
    alerts[blip] = true
    SetTimeout(60000, function() RemoveBlip(blip) alerts[blip] = nil end)
end)

RegisterNetEvent('ox_illegalactivities:tracking', function(owner, coords)
    local data = trackers[owner]
    if not data then data = { blip = mapBlip(coords, 'Stjålet bil · GPS', 1) } trackers[owner] = data end
    SetBlipCoords(data.blip, coords.x, coords.y, coords.z)
    data.expires = GetGameTimer() + 12000
end)

AddEventHandler('onClientResourceStop', function(name)
    if name ~= resource then return end
    if wheelPromise then closeWheel(false) end
    if busy then ClearPedTasks(cache.ped) if lib.skillCheckActive() then lib.cancelSkillCheck() end if lib.progressActive() then lib.cancelProgress() end end
    clearMarkers()
    local names = { 'illegal_unlock' }
    for index in ipairs(Config.parts) do names[#names + 1] = 'illegal_part_' .. index end
    target:removeGlobalVehicle(names)
    for _, contact in ipairs(contacts) do contact.point:onExit() contact.point:remove() target:removeZone(contact.zone) end
    for hash in pairs(doors) do DoorSystemSetOpenRatio(hash, 0.0, false, true) RemoveDoorFromSystem(hash) end
    for _, data in pairs(trackers) do RemoveBlip(data.blip) end
    for blip in pairs(alerts) do RemoveBlip(blip) end
end)
