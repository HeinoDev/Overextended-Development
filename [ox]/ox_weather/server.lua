GlobalState.ox_weather = 'EXTRASUNNY'

lib.addCommand('weather', {
    help = 'Set synchronized dry weather',
    params = {
        { name = 'type', type = 'string', help = table.concat(WeatherTypes, ', ') }
    },
    restricted = 'group.admin'
}, function(source, args)
    local weather = string.upper(args.type)
    local valid = IsDryWeather(weather)

    if valid then
        GlobalState.ox_weather = weather
    end

    local message = valid and ('Weather set to %s.'):format(weather)
        or ('Rain and thunder are disabled. Choose: %s.'):format(table.concat(WeatherTypes, ', '))

    if source == 0 then
        print(message)
    else
        lib.notify(source, {
            type = valid and 'success' or 'error',
            description = message
        })
    end
end)

local scale = math.max(1, GetConvarInt('ox_weather:timeScale', 30))
local seconds = (GetConvarInt('ox_weather:startHour', 12) % 24) * 3600
local frozen = false
local updated = os.time()

local function publishTime()
    local now = os.time()
    if not frozen then seconds = (seconds + (now - updated) * scale) % 86400 end
    updated = now
    GlobalState.ox_time = { seconds = seconds, frozen = frozen, scale = scale }
end

local function reply(source, message, valid)
    if source == 0 then print(message)
    else lib.notify(source, { type = valid and 'success' or 'error', description = message }) end
end

lib.addCommand('time', {
    help = 'Set synchronized time',
    params = {
        { name = 'hour', type = 'number', help = 'Hour (0-23)' },
        { name = 'minute', type = 'number', help = 'Minute (0-59)', optional = true }
    },
    restricted = 'group.admin'
}, function(source, args)
    local hour, minute = args.hour, args.minute or 0
    if hour % 1 ~= 0 or minute % 1 ~= 0 or hour < 0 or hour > 23 or minute < 0 or minute > 59 then
        return reply(source, 'Use /time <0-23> [0-59].', false)
    end
    seconds = hour * 3600 + minute * 60
    updated = os.time()
    publishTime()
    reply(source, ('Time set to %02d:%02d.'):format(hour, minute), true)
end)

lib.addCommand('freezetime', {
    help = 'Toggle synchronized time progression',
    restricted = 'group.admin'
}, function(source)
    publishTime()
    frozen = not frozen
    publishTime()
    reply(source, frozen and 'Time frozen.' or 'Time resumed.', true)
end)

publishTime()
CreateThread(function()
    while true do
        Wait(10000)
        if not frozen then publishTime() end
    end
end)
