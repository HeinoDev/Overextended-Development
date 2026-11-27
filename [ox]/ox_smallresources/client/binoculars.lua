local actions = require 'modules.actions'
local cam, fov, pitch, heading
local action = {
    name = 'binoculars',
    start = function(ped)
        if not IsGameplayCamRendering() then error('Another camera is active') end
        SetCurrentPedWeapon(ped, joaat('WEAPON_UNARMED'), true)
        TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_BINOCULARS', 0, true)
        local rotation = GetGameplayCamRot(2)
        pitch, heading = rotation.x, rotation.z
        fov = 40.0
        cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
        AttachCamToEntity(cam, ped, 0.0, 0.15, 0.7, true)
        SetCamRot(cam, pitch, 0.0, heading, 2)
        SetCamFov(cam, fov)
        RenderScriptCams(true, false, 0, true, false)
        lib.showTextUI('Binoculars · Mouse: look · Scroll: zoom · Backspace: exit')
    end,
    stop = function(ped)
        if cam then
            RenderScriptCams(false, false, 0, true, false)
            DestroyCam(cam, false)
            cam = nil
        end
        if IsPedUsingScenario(ped, 'WORLD_HUMAN_BINOCULARS') then ClearPedTasks(ped) end
        lib.hideTextUI()
    end,
    tick = function()
        if IsControlJustPressed(0, 177) or IsControlPressed(0, 32) or IsControlPressed(0, 33)
            or IsControlPressed(0, 34) or IsControlPressed(0, 35) then
            actions.stop()
            return
        end
        DisableControlAction(0, 1, true)
        DisableControlAction(0, 2, true)
        local scale = fov / 40.0
        pitch = math.max(-80.0, math.min(80.0, pitch - GetDisabledControlNormal(0, 2) * 5.0 * scale))
        heading = heading - GetDisabledControlNormal(0, 1) * 5.0 * scale
        if IsControlJustPressed(0, 241) then fov = math.max(5.0, fov - 5.0) end
        if IsControlJustPressed(0, 242) then fov = math.min(70.0, fov + 5.0) end
        SetCamRot(cam, pitch, 0.0, heading, 2)
        SetCamFov(cam, fov)
        DisableControlAction(0, 22, true)
    end,
}

exports('binoculars', function(data)
    if actions.active('binoculars') then
        actions.stop()
        return
    end
    if not actions.allowed() then return end
    exports.ox_inventory:useItem(data, function(used)
        if used then actions.toggle(action) end
    end)
end)
