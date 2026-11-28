RegisterCommand('clear', function()
    TriggerEvent('chat:clear')
end, false)

TriggerEvent('chat:addSuggestion', '/clear', 'Ryd din egen chat')
TriggerEvent('chat:addSuggestion', '/job', 'Se dit job og din rang')

AddEventHandler('onClientResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    TriggerEvent('chat:removeSuggestion', '/clear')
    TriggerEvent('chat:removeSuggestion', '/job')
end)
