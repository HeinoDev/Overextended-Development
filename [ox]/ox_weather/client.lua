local weather
local clock
local clockUpdated = 0
local clockOffset = 0
local transitionStarted = 0
local transitionDuration = 10000

local function currentTime(now)
    local elapsed = clock.frozen and 0 or (now - clockUpdated) / 1000
    local progress = math.min((now - transitionStarted) / transitionDuration, 1)
    progress = progress * progress * (3 - 2 * progress)
    return (clock.seconds + elapsed * clock.scale + clockOffset * (1 - progress)) % 86400
end

local function applyWeather(value)
    value = IsDryWeather(value) and value or 'EXTRASUNNY'
    if weather == value then return end

    ClearOverrideWeather()
    if weather then
        SetWeatherTypeOvertimePersist(value, 60.0)
    else
        SetWeatherTypeNowPersist(value)
    end
    weather = value
    SetRainLevel(0.0)
end

local function applyTime(value)
    if type(value) ~= 'table' then return end

    local now = GetGameTimer()
    local previous = clock and currentTime(now)
    clock = value
    clockUpdated = now
    transitionStarted = now
    clockOffset = previous and ((previous - value.seconds + 43200) % 86400 - 43200) or 0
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
            local seconds = math.floor(currentTime(GetGameTimer()))
            PauseClock(true)
            NetworkOverrideClockTime(math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60)
        end
        Wait(50)
    end
end)

AddEventHandler('onClientResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    PauseClock(false)
    NetworkClearClockTimeOverride()
end)