local actions = require 'modules.actions'
local dict, clip = 'missminuteman_1ig_2', 'handsup_base'
local action = {
    name = 'handsup',
    start = function(ped)
        lib.requestAnimDict(dict)
        if not actions.active('handsup') then return end
        SetCurrentPedWeapon(ped, joaat('WEAPON_UNARMED'), true)
        TaskPlayAnim(ped, dict, clip, 8.0, -8.0, -1, 49, 0, false, false, false)
    end,
    stop = function(ped)
        StopAnimTask(ped, dict, clip, 2.0)
        RemoveAnimDict(dict)
    end,
    tick = function(ped)
        if not IsEntityPlayingAnim(ped, dict, clip, 3) then actions.stop() end
    end,
}

RegisterCommand('handsup', function() actions.toggle(action) end, false)
lib.addKeybind({ name = 'smallresources_handsup', description = 'Toggle hands up', defaultKey = 'X',
    onPressed = function() actions.toggle(action) end })
