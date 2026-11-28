local lastTackle = {}

RegisterNetEvent('NomNomTackle:server:TacklePlayer', function(targetId)
    local player = source
    if type(targetId) ~= 'number' or targetId % 1 ~= 0 or targetId == player then return end
    local ped = GetPlayerPed(player)
    local target = GetPlayerPed(targetId)
    if ped == 0 or target == 0 or GetPlayerRoutingBucket(player) ~= GetPlayerRoutingBucket(targetId) then return end
    if GetEntityHealth(ped) <= 0 or GetEntityHealth(target) <= 0
        or GetVehiclePedIsIn(ped, false) ~= 0 or GetVehiclePedIsIn(target, false) ~= 0 then return end
    if #(GetEntityCoords(ped) - GetEntityCoords(target)) > 3.0 then return end
    local now = GetGameTimer()
    if lastTackle[player] and now - lastTackle[player] < 2000 then return end
    lastTackle[player] = now
    TriggerClientEvent('NomNomTackle:client:GetTackled', targetId)
end)

AddEventHandler('playerDropped', function()
    lastTackle[source] = nil
end)
