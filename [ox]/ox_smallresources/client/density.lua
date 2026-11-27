local density = math.max(0.0, math.min(1.0, GetConvarFloat('ox_smallresources:pedDensity', 1.0)))

if density == 1.0 then return end

CreateThread(function()
    while true do
        SetPedDensityMultiplierThisFrame(density)
        SetScenarioPedDensityMultiplierThisFrame(density, density)
        Wait(0)
    end
end)
