local loaded, ready = false, false
local hidden = GetResourceKvpInt('hidden') == 1
local savedUnit = GetResourceKvpString('speedUnit')
local useMph = (savedUnit or GetConvar('ox_hud:speedUnit', 'kmh')) == 'mph'
local state = LocalPlayer.state
local statuses = {}
local previous = {}
---@type table | false
local navigation = false
---@type string | false
local navigationJson = false
local compass = false
local clock = GetResourceKvpInt('clockOff') ~= 1
local menu = false
local nextLocation = 0
local streetName, zoneName = '', ''
local radarVisible
local nextSlowUpdate = 0
local slow = {}

local function percent(value)
    return math.floor(math.max(0, math.min(100, value)) + 0.5)
end

local function remaining(value)
    return type(value) == 'number' and percent(100 - value) or false
end

local function publish()
    if not ready then return end

    local visible = loaded and not hidden and not IsPauseMenuActive() and not IsScreenFadedOut()
        and not IsPlayerSwitchInProgress() and not NetworkIsInTutorialSession()
    local current = { visible = visible }
    if radarVisible ~= visible then
        radarVisible = visible
        DisplayRadar(visible)
    end

    if visible then
        local ped, vehicle = cache.ped, cache.vehicle
        local health = math.max(0, GetEntityHealth(ped) - 100)
        local maxHealth = math.max(1, GetEntityMaxHealth(ped) - 100)
        local proximity = state.proximity

        current.health = (state.isDead or IsEntityDead(ped)) and 0 or percent(health / maxHealth * 100)
        current.armour = percent(GetPedArmour(ped))
        current.food = remaining(statuses.hunger)
        current.water = remaining(statuses.thirst)
        local talking = MumbleIsPlayerTalking(cache.playerId)
        current.voice = state.radioActive and 'radio'
            or (talking == true or talking == 1 or NetworkIsPlayerTalking(cache.playerId)) and 'talking' or 'idle'
        current.voiceRange = type(proximity) == 'table' and (proximity.mode or false) or false
        current.speed = vehicle and math.floor(GetEntitySpeed(vehicle) * (useMph and 2.236936 or 3.6) + 0.5) or false
        local now = GetGameTimer()
        if now >= nextSlowUpdate or slow.vehicle ~= vehicle then
            slow.vehicle = vehicle
            slow.fuel = vehicle and DoesVehicleUseFuel(vehicle) and percent(GetVehicleFuelLevel(vehicle)) or false
            slow.inset = math.floor((1.0 - GetSafeZoneSize()) * 500 + 0.5) / 10
            slow.clock = clock and string.format('%02d:%02d', GetClockHours(), GetClockMinutes()) or false
            slow.date = clock and string.format('%02d/%02d/%04d', GetClockDayOfMonth(), GetClockMonth() + 1, GetClockYear()) or false
            nextSlowUpdate = now + 1000
        end
        current.fuel = slow.fuel
        current.inset = slow.inset
        if compass and GetGameTimer() >= nextLocation then
            local coords = GetEntityCoords(ped)
            local street = GetStreetNameAtCoord(coords.x, coords.y, coords.z)
            streetName = GetStreetNameFromHashKey(street)
            zoneName = GetLabelText(GetNameOfZone(coords.x, coords.y, coords.z))
            nextLocation = GetGameTimer() + 2000
        end
        current.street = streetName
        current.zone = zoneName
        current.heading = compass and math.floor((360 - GetGameplayCamRot(2).z) % 360) or false
        current.clock = slow.clock
        current.date = slow.date
        current.gear = false
        if vehicle then
            local gear = GetVehicleCurrentGear(vehicle)
            current.gear = gear > 0 and tostring(gear) or GetEntitySpeedVector(vehicle, true).y < -0.1 and 'R' or 'N'
        end
        current.navigation = navigationJson
    end

    for key, value in pairs(current) do
        if previous[key] ~= value then
            previous = current
            SendNUIMessage({ action = 'ox_hud:update', data = current })
            return
        end
    end
end

RegisterCommand('hudmenu', function()
    menu = not menu
    SetNuiFocus(menu, menu)
    SendNUIMessage({ action = 'ox_hud:menu', data = menu, settings = { hidden = hidden, compass = compass, clock = clock, mph = useMph } })
end, false)

RegisterNUICallback('close', function(_, cb)
    menu = false
    SetNuiFocus(false, false)
    cb({})
end)

RegisterNUICallback('settings', function(data, cb)
    if type(data) ~= 'table' then cb({}) return end
    hidden = data.hidden == true
    compass = false
    clock = data.clock == true
    useMph = data.mph == true
    SetResourceKvpInt('hidden', hidden and 1 or 0)
    SetResourceKvpInt('compassOff', compass and 0 or 1)
    SetResourceKvpInt('clockOff', clock and 0 or 1)
    SetResourceKvp('speedUnit', useMph and 'mph' or 'kmh')
    previous = {}
    nextSlowUpdate = 0
    publish()
    cb({ speedUnit = useMph and 'mph' or 'km/h' })
end)

RegisterNUICallback('ready', function(_, cb)
    cb({
        primaryColor = GetConvar('ox:primaryColor', 'blue'),
        primaryShade = GetConvarInt('ox:primaryShade', 8),
        speedUnit = useMph and 'mph' or 'km/h',
    })
    previous = {}
    ready = true
    publish()
end)

RegisterCommand('oxhud', function()
    hidden = not hidden
    SetResourceKvpInt('hidden', hidden and 1 or 0)
    publish()
end, false)

AddEventHandler('ox:statusTick', function(values)
    statuses = values
end)

AddEventHandler('ox:playerLoaded', function()
    loaded = true
    statuses = exports.ox_core:CallPlayer('getStatuses') or {}
end)

AddEventHandler('ox:playerLogout', function()
    loaded = false
    statuses = {}
    publish()
end)

CreateThread(function()
    local player = exports.ox_core:GetPlayer()
    if player and player.charId and not NetworkIsInTutorialSession() then
        loaded = true
        statuses = exports.ox_core:CallPlayer('getStatuses') or {}
    end

    while true do
        publish()
        local movingVehicle = cache.vehicle and GetEntitySpeed(cache.vehicle) > 0.1
        Wait((not loaded or hidden) and 1000 or movingVehicle and 100 or 250)
    end
end)

CreateThread(function()
    local lastPosition, lastDestination
    local nextRouteUpdate = 0
    while true do
        if loaded and not hidden and IsWaypointActive() then
            local destination = GetBlipInfoIdCoord(GetFirstBlipInfoId(8))
            local position = GetEntityCoords(cache.ped)
            if not lastPosition or #(position - lastPosition) > 0.5 or destination ~= lastDestination or GetGameTimer() >= nextRouteUpdate then
                lastPosition, lastDestination = position, destination
                nextRouteUpdate = GetGameTimer() + 2000
                local dx, dy, dz = destination.x - position.x, destination.y - position.y, destination.z - position.z
                local direct = math.sqrt(dx * dx + dy * dy + dz * dz)
                local distance = GetGpsBlipRouteLength()
                local routed = type(distance) == 'number' and distance == distance and distance > 0 and distance < math.huge
                navigation = {
                    instruction = 'Waypoint',
                    direction = 2,
                    distance = math.floor((routed and distance or direct) + 0.5),
                    distanceType = routed and 'destination' or 'direct',
                }
                navigationJson = json.encode(navigation)
            end
        else
            navigationJson = false
            lastPosition, lastDestination = nil, nil
        end
        Wait(loaded and not hidden and IsWaypointActive() and (cache.vehicle and 100 or 250) or 1000)
    end
end)

AddEventHandler('onClientResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if menu then SetNuiFocus(false, false) end
    DisplayRadar(true)
end)
