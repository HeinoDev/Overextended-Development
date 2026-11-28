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
