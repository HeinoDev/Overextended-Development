if GetConvarInt('ox_smallresources:disableIdleCamera', 1) == 1 then
    DisableIdleCamera(true)
    DisableVehiclePassengerIdleCamera(true)
end

if GetConvarInt('ox_smallresources:disablePoliceScanner', 1) == 1 then
    SetAudioFlag('PoliceScannerDisabled', true)
end

if GetConvarInt('ox_smallresources:disableFlightMusic', 1) == 1 then
    SetAudioFlag('DisableFlightMusic', true)
end

local disableStunts = GetConvarInt('ox_smallresources:disableStuntJumps', 1) == 1
if disableStunts then SetStuntJumpsCanTrigger(false) end

AddEventHandler('onClientResourceStop', function(resource)
    if resource == GetCurrentResourceName() and disableStunts then SetStuntJumpsCanTrigger(true) end
end)
