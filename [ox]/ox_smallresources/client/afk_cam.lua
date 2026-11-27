local actions = require 'modules.actions'
local cam, started, origin
local action = {
    name = 'afk_cam',
    start = function(ped)
        if not IsGameplayCamRendering() then error('Another camera is active') end
        origin = GetEntityCoords(ped)
        started = GetGameTimer()
        cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
        SetCamCoord(cam, origin.x + 3.0, origin.y, origin.z + 1.5)
        PointCamAtEntity(cam, ped, 0.0, 0.0, 0.5, true)
        SetCamFov(cam, 50.0)
        RenderScriptCams(true, false, 0, true, false)
        lib.showTextUI('AFK camera · Move or press Backspace to exit')
    end,
    stop = function()
        if cam then
            RenderScriptCams(false, false, 0, true, false)
            DestroyCam(cam, false)
            cam = nil
        end
        lib.hideTextUI()
    end,
    tick = function(ped)
        if IsControlJustPressed(0, 177) or IsControlPressed(0, 32) or IsControlPressed(0, 33)
            or IsControlPressed(0, 34) or IsControlPressed(0, 35) or IsControlPressed(0, 22)
            or #(GetEntityCoords(ped) - origin) > 0.25 then
            actions.stop()
            return
        end
        local angle = (GetGameTimer() - started) / 10000.0
        SetCamCoord(cam, origin.x + math.cos(angle) * 3.0, origin.y + math.sin(angle) * 3.0, origin.z + 1.5)
        DisableControlAction(0, 1, true)
        DisableControlAction(0, 2, true)
    end,
}

RegisterCommand('afk_cam', function() actions.toggle(action) end, false)
