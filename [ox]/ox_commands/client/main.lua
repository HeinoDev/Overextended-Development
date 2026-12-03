lib.locale()

local _registerCommand = RegisterCommand

function RegisterCommand(commandName, callback, restricted)
	_registerCommand(commandName, function(_, args, raw)
        CreateThread(function()
            if not restricted or lib.callback.await('ox_lib:checkPlayerAce', 100, ('command.%s'):format(commandName)) then
                lib.notify({ type = 'success', description = locale('success') })
                return callback(args, raw)
            end

            lib.notify({ type = 'error', description = locale('no_permission') })
        end)
	end)
end

local function freezePlayer(state, vehicle)
    local playerId, ped = cache.playerId, cache.ped
    vehicle = vehicle and cache.vehicle

    SetPlayerInvincible(playerId, state)
    FreezeEntityPosition(ped, state)
    SetEntityCollision(ped, not state, true)

    if vehicle then
        if not state then
            SetVehicleOnGroundProperly(vehicle)
        end

        FreezeEntityPosition(vehicle, state)
        SetEntityCollision(vehicle, not state, true)
    end
end

RegisterNetEvent('ox_commands:freeze', freezePlayer)

local function teleport(vehicle, x, y, z)
    if vehicle then
        return SetPedCoordsKeepVehicle(cache.ped, x, y, z)
    end

    SetEntityCoords(cache.ped, x, y, z, false, false, false, false)
end

local lastCoords

RegisterCommand('goback', function()
    if lastCoords then
        local currentCoords = GetEntityCoords(cache.ped)
        teleport(cache.vehicle, lastCoords.x, lastCoords.y, lastCoords.z)
        lastCoords = currentCoords
    end
end, true)

local function waitForCollision(ped, x, y, z)
    local deadline = GetGameTimer() + 3000
    repeat
        RequestCollisionAtCoord(x, y, z)
        Wait(0)
        if HasCollisionLoadedAroundEntity(ped) then return true end
    until GetGameTimer() >= deadline
    return false
end

RegisterCommand('tpm', function()
    if IsPlayerSwitchInProgress() then return end
    local marker = GetFirstBlipInfoId(8)
    if marker == 0 then return end

    local coords = GetBlipInfoIdCoord(marker)
    local x, y = coords.x, coords.y
    local ped = cache.ped
    local vehicle = cache.seat == -1 and cache.vehicle
    local origin = GetEntityCoords(ped)
    local z = GetHeightmapTopZForPosition(x, y)
    local deadline = GetGameTimer() + 5000

    freezePlayer(true, vehicle)
    SwitchToMultiFirstpart(ped, 0, 1)
    SetFocusPosAndVel(x, y, z, 0.0, 0.0, 0.0)
    local loading = NewLoadSceneStartSphere(x, y, z, 75.0, 0)
    local groundZ
    repeat
        RequestCollisionAtCoord(x, y, z)
        if not groundZ and (not loading or IsNewLoadSceneLoaded()) then
            local found, height = GetGroundZFor_3dCoord(x, y, math.max(1000.0, z + 50.0), false)
            if found then groundZ = height end
        end
        Wait(0)
    until GetGameTimer() >= deadline

    local arrived = false
    if groundZ then
        local landingZ = groundZ + 0.3
        teleport(vehicle, x, y, landingZ)
        arrived = waitForCollision(ped, x, y, landingZ)
    end
    if loading then NewLoadSceneStop() end
    ClearFocus()

    if arrived then
        lastCoords = origin
    else
        if groundZ then
            teleport(vehicle, origin.x, origin.y, origin.z)
            waitForCollision(ped, origin.x, origin.y, origin.z)
        end
        lib.notify({ type = 'error', description = 'Kunne ikke finde sikker grund ved markøren.' })
    end

    SwitchToMultiSecondpart(ped)
    SetGameplayCamRelativeHeading(0)
    deadline = GetGameTimer() + 15000
    while IsPlayerSwitchInProgress() and GetGameTimer() < deadline do Wait(0) end
    if IsPlayerSwitchInProgress() then StopPlayerSwitch() end
    freezePlayer(false, vehicle)
end, true)

local function stringToCoords(input)
    local arr, num = {}, 0

    for n in string.gmatch(input:gsub('vec.-%d?%(', ''), '(-?[%d.%d]+)') do
        num += 1
        arr[num] = tonumber(n)
    end

    return table.unpack(arr)
end

RegisterCommand('setcoords', function(_, raw)
    local x, y, z, w = stringToCoords(raw)

    if x then
        DoScreenFadeOut(100)
        Wait(100)

        local vehicle = cache.seat == -1 and cache.vehicle
        lastCoords = GetEntityCoords(cache.ped)

        teleport(vehicle, x, y, z)

        if w then
            SetEntityHeading(cache.ped, w)
        end

        SetGameplayCamRelativeHeading(0)
        DoScreenFadeIn(750)
    end
end, true)

RegisterCommand('coords', function(args)
    local coords = GetEntityCoords(cache.ped)
    local str = args[1] and 'vec4(%.3f, %.3f, %.3f, %.3f)' or 'vec3(%.3f, %.3f, %.3f)'
    str = str:format(coords.x, coords.y, coords.z, args[1] and GetEntityHeading(cache.ped) or nil)

    print(str)
    lib.setClipboard(str)
end, false)

SetTimeout(1000, function()
    TriggerEvent('chat:addSuggestion', '/coords', 'Saves current coordinates to the clipboard.', {
        { name = 'heading', help = 'Save your current heading.' },
    })
end)

RegisterCommand('noclip', function()
    if IsFreecamActive() then return SetFreecamActive(false) end
    if not IsGameplayCamRendering() or cache.vehicle and cache.seat ~= -1 then return end
    SetFreecamActive(true, cache.vehicle or PlayerPedId())
end, true)

RegisterCommand('freecam', function()
    if not IsFreecamActive() and (LocalPlayer.state.freecamCooldown or 0) > GetGameTimer() then
        return lib.notify({ type = 'error', description = 'Freecam is on cooldown for 15 seconds.' })
    end
    if not IsFreecamActive() and not IsGameplayCamRendering() then return end
    SetFreecamActive(not IsFreecamActive())
end, true)
