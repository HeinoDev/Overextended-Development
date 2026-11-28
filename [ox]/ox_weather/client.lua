local weather
local clock
local clockUpdated = 0

local function applyWeather(value)
    value = IsDryWeather(value) and value or 'EXTRASUNNY'
    if weather == value then return end
    weather = value
    ClearOverrideWeather()
    SetWeatherTypeNowPersist(value)
    SetRainLevel(0.0)
end

local function applyTime(value)
    if type(value) ~= 'table' then return end
    clock = value
    clockUpdated = GetGameTimer()
end

AddStateBagChangeHandler('ox_weather', 'global', function(_, _, value)
    applyWeather(value)
end)

AddStateBagChangeHandler('ox_time', 'global', function(_, _, value)
    applyTime(value)
end)

CreateThread(function()
    applyWeather(GlobalState.ox_weather)
    applyTime(GlobalState.ox_time)
    while true do
        if clock then
            local elapsed = clock.frozen and 0 or math.floor((GetGameTimer() - clockUpdated) / 1000)
            local seconds = (clock.seconds + elapsed * clock.scale) % 86400
            PauseClock(true)
            NetworkOverrideClockTime(math.floor(seconds / 3600), math.floor(seconds / 60) % 60, math.floor(seconds) % 60)
        end
        Wait(1000)
    end
end)

AddEventHandler('onClientResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    PauseClock(false)
    NetworkClearClockTimeOverride()
end)
