local function disableHelmet(ped)
    SetPedHelmet(ped, false)
end

disableHelmet(cache.ped)
lib.onCache('ped', disableHelmet)
lib.onCache('vehicle', function()
    disableHelmet(cache.ped)
end)

AddEventHandler('onClientResourceStop', function(resource)
    if resource == GetCurrentResourceName() then SetPedHelmet(cache.ped, true) end
end)
