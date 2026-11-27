local actions = require 'modules.actions'
local dict = 'anim@mp_point'
local action = {
    name = 'pointing',
    start = function(ped)
        lib.requestAnimDict(dict)
        if not actions.active('pointing') then return end
        SetCurrentPedWeapon(ped, joaat('WEAPON_UNARMED'), true)
        TaskMoveNetworkByName(ped, 'task_mp_pointing', 0.5, false, dict, 24)
    end,
    stop = function(ped)
        if IsTaskMoveNetworkActive(ped) then RequestTaskMoveNetworkStateTransition(ped, 'Stop') end
        RemoveAnimDict(dict)
    end,
    tick = function(ped)
        if not IsTaskMoveNetworkActive(ped) then return end
        local pitch = math.max(-70.0, math.min(42.0, GetGameplayCamRelativePitch()))
        local heading = math.max(-180.0, math.min(180.0, GetGameplayCamRelativeHeading()))
        SetTaskMoveNetworkSignalFloat(ped, 'Pitch', (pitch + 70.0) / 112.0)
        SetTaskMoveNetworkSignalFloat(ped, 'Heading', (180.0 - heading) / 360.0)
        SetTaskMoveNetworkSignalBool(ped, 'isBlocked', false)
        SetTaskMoveNetworkSignalBool(ped, 'isFirstPerson', GetFollowPedCamViewMode() == 4)
    end,
}

lib.addKeybind({ name = 'smallresources_pointing', description = 'Hold to point', defaultKey = 'B',
    onPressed = function() actions.toggle(action) end,
    onReleased = function() if actions.active('pointing') then actions.stop() end end })
