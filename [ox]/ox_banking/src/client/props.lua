local card

local function stopAtmCard()
    if card and DoesEntityExist(card) then DeleteEntity(card) end
    card = nil
end

exports('startAtmCard', function()
    stopAtmCard()
    local model = joaat('prop_cs_credit_card')
    lib.requestModel(model, 5000)
    local coords = GetEntityCoords(cache.ped)
    card = CreateObject(model, coords.x, coords.y, coords.z, false, false, false)
    AttachEntityToEntity(card, cache.ped, GetPedBoneIndex(cache.ped, 28422), 0.02, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(model)
end)

exports('stopAtmCard', stopAtmCard)
AddEventHandler('ox:playerLogout', stopAtmCard)
AddEventHandler('onClientResourceStop', function(resource)
    if resource == GetCurrentResourceName() then stopAtmCard() end
end)
