local isTackling = false
local canTackle = false
local testPed
local dict = 'anim@sports@ballgame@handball@'

local function clearTestPed()
    if testPed and DoesEntityExist(testPed) then DeleteEntity(testPed) end
    testPed = nil
end

local function doTackle(npc)
    local ped = cache.ped
    if isTackling or IsEntityDead(ped) or IsPedInAnyVehicle(ped, false)
        or IsPedRagdoll(ped) or IsPedFalling(ped) or IsPedSwimming(ped) then return end

    isTackling = true
    local loaded, err = pcall(lib.requestAnimDict, dict, 2000)
    if not loaded then
        isTackling = false
        lib.notify({ description = tostring(err), type = 'error' })
        return
    end

    CreateThread(function()
        while isTackling do
            if canTackle then
                local coords = GetEntityCoords(ped)
                if npc and DoesEntityExist(npc) and #(coords - GetEntityCoords(npc)) <= 1.5 then
                    SetPedToRagdoll(npc, 10000, 10000, 0, false, false, false)
                    break
                end
                if HasEntityCollidedWithAnything(ped) then
                    local player = lib.getClosestPlayer(coords, 1, false)
                    if player then
                        TriggerServerEvent('NomNomTackle:server:TacklePlayer', GetPlayerServerId(player), coords)
                        break
                    end
                end
            end
            Wait(0)
        end
    end)

    TaskPlayAnim(ped, dict, 'ball_rstop_r_slide', 8.0, 8.0, -1, 2, 0, false, false, false)
    local duration = GetAnimDuration(dict, 'ball_rstop_r_slide')
    Wait(duration * 200)
    canTackle = true
    Wait(duration * 300)
    canTackle = false
    Wait(duration * 500)
    TaskPlayAnim(ped, dict, 'ball_get_up', 8.0, 8.0, -1, 1, 0, false, false, false)
    Wait(GetAnimDuration(dict, 'ball_get_up') * 500)
    StopAnimTask(ped, dict, 'ball_get_up', 1.0)
    RemoveAnimDict(dict)
    isTackling = false
end

RegisterNetEvent('NomNomTackle:client:GetTackled', function()
    if IsPedRagdoll(cache.ped) or IsEntityDead(cache.ped) or IsPedInAnyVehicle(cache.ped, false) then return end
    SetPedToRagdoll(cache.ped, 10000, 10000, 0, false, false, false)
end)

lib.addKeybind({
    name = 'SuperTackle',
    description = 'Tackle (hold Shift)',
    defaultKey = 'G',
    onPressed = function()
        if IsControlPressed(1, 21) then doTackle(testPed) end
    end,
})

RegisterCommand('testtackle', function(_, args)
    local mode = args[1] or 'solo'
    if mode == 'clear' then
        clearTestPed()
        return
    end
    if mode ~= 'solo' and mode ~= 'npc' then
        lib.notify({ description = '/testtackle [solo|npc|clear]', type = 'inform' })
        return
    end
    if isTackling then return end
    if mode == 'solo' then
        doTackle()
        return
    end

    clearTestPed()
    local model = joaat('a_m_y_business_01')
    local loaded, err = pcall(lib.requestModel, model, 2000)
    if not loaded then
        lib.notify({ description = tostring(err), type = 'error' })
        return
    end
    local coords = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 1.0, 0.0)
    testPed = CreatePed(4, model, coords.x, coords.y, coords.z, GetEntityHeading(cache.ped) + 180.0, false, false)
    SetModelAsNoLongerNeeded(model)
    if testPed == 0 then
        testPed = nil
        lib.notify({ description = 'Could not create the test NPC.', type = 'error' })
        return
    end
    SetEntityAsMissionEntity(testPed, true, true)
    SetBlockingOfNonTemporaryEvents(testPed, true)
    SetPedCanRagdoll(testPed, true)
    TaskStandStill(testPed, -1)
    doTackle(testPed)
end, false)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then clearTestPed() end
end)
