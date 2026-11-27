local actions = require 'modules.actions'
local clipset = 'move_ped_crouched'
local action = {
    name = 'crouch',
    start = function(ped)
        lib.requestAnimSet(clipset)
        lib.requestAnimSet('move_ped_crouched_strafing')
        if not actions.active('crouch') then return end
        SetPedMovementClipset(ped, clipset, 0.25)
        SetPedStrafeClipset(ped, 'move_ped_crouched_strafing')
    end,
    stop = function(ped)
        ResetPedMovementClipset(ped, 0.25)
        ResetPedStrafeClipset(ped)
        RemoveAnimSet(clipset)
        RemoveAnimSet('move_ped_crouched_strafing')
    end,
    tick = function()
        DisableControlAction(0, 21, true)
        DisableControlAction(0, 22, true)
        DisableControlAction(0, 36, true)
    end,
}

RegisterCommand('crouch', function() actions.toggle(action) end, false)
lib.addKeybind({ name = 'smallresources_crouch', description = 'Toggle crouching', defaultKey = 'LCONTROL',
    onPressed = function() actions.toggle(action) end })
