WeatherTypes = {
    'EXTRASUNNY',
    'CLEAR',
    'CLOUDS',
    'OVERCAST',
    'SMOG',
    'FOGGY',
}

function IsDryWeather(weather)
    for i = 1, #WeatherTypes do
        if WeatherTypes[i] == weather then
            return true
        end
    end

    return false
end
