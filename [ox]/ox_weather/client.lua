CreateThread(function()
    while true do
        local weather = GlobalState.ox_weather

        if not IsDryWeather(weather) then
            weather = 'EXTRASUNNY'
        end

        ClearOverrideWeather()
        SetWeatherTypeNowPersist(weather)
        SetRainLevel(0.0)
        Wait(1000)
    end
end)
