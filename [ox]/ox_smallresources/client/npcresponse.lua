local disableResponse = GetConvarInt('ox_smallresources:disableNpcResponse', 1) == 1
local services = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 13, 14 }

if disableResponse then
    for i = 1, #services do
        EnableDispatchService(services[i], false)
    end
end

AddEventHandler('onClientResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() or not disableResponse then return end

    for i = 1, #services do
        EnableDispatchService(services[i], true)
    end
end)
