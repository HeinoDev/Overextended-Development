local playing = false

RegisterCommand('wakeup', function()
    if playing then return end
    playing = true
    local ped = PlayerPedId()
    local pos = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)
    local coords = vec4(pos.x, pos.y, pos.z-1.0, heading)
    local dict = IsPedMale(ped) and 'anim@scripted@heist@ig25_beach@male@' or 'anim@scripted@heist@ig25_beach@heeled@'
    DoScreenFadeOut(500) while not IsScreenFadedOut() do Wait(10) end
    SetEntityCoords(ped, coords.x, coords.y, coords.z, false, false, false, true)
    SetEntityHeading(ped, coords.w)
    FreezeEntityPosition(ped, true)
    local loaded, err = pcall(lib.requestAnimDict, dict, 10000)
    if not loaded then
        FreezeEntityPosition(ped, false)
        DoScreenFadeIn(200)
        playing = false
        lib.print.error(err)
        return
    end
    ClearPedTasksImmediately(ped)
    local scene = NetworkCreateSynchronisedScene(coords.x, coords.y, coords.z, 0.0, 0.0, coords.w, 2, false, false, 1.0, 0.0, 1.0 )
    NetworkAddPedToSynchronisedScene(ped, scene, dict, 'action', 8.0, -8.0, 0, 0, 1000.0, 0 )
    NetworkStartSynchronisedScene(scene)
    SetFacialIdleAnimOverride(ped, 'HS4F_IG25_BEACH', 0)
    local cam = CreateCam('DEFAULT_ANIMATED_CAMERA', true)
    PlayCamAnim(cam, 'action_camera', dict, coords.x, coords.y, coords.z, 0.0, 0.0, coords.w, false, 2)
    SetCamAnimCurrentPhase(cam, 0.0)
    RenderScriptCams(true, false, 1000, true, false)
    DoScreenFadeIn(2000)
    Wait(13000)
    NetworkStopSynchronisedScene(scene)
    RenderScriptCams(false, true, 1000, true, false)
    DestroyCam(cam, false)
    ClearFacialIdleAnimOverride(ped)
    FreezeEntityPosition(ped, false)
    RemoveAnimDict(dict)
    playing = false
end)
