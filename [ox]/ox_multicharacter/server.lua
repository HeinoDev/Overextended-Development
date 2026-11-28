local pending = {}

lib.callback.register('ox_multicharacter:select', function(source, data)
    if pending[source] then return false end
    local player = exports.ox_core:GetPlayer(source)
    if not player or player.charId then return false end
    if type(data) == 'table' then
        for _, key in ipairs({ 'firstName', 'lastName' }) do
            if type(data[key]) ~= 'string' then return false end
            data[key] = data[key]:match('^%s*(.-)%s*$')
            if #data[key] < 2 or #data[key] > 32 or data[key]:find('[%c%d]') then return false end
        end
        if data.gender ~= 'male' and data.gender ~= 'female' and data.gender ~= 'non_binary' then return false end
        if type(data.date) ~= 'string' then return false end
        local year, month, day = data.date:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)$')
        year, month, day = tonumber(year), tonumber(month), tonumber(day)
        local currentYear = tonumber(os.date('%Y'))
        if not year or year < 1900 or year > currentYear or month < 1 or month > 12 or day < 1 then return false end
        local leap = year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0)
        local days = { 31, leap and 29 or 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
        if day > days[month] or data.date > os.date('%Y-%m-%d') then return false end
        data = { firstName = data.firstName, lastName = data.lastName, gender = data.gender, date = os.time({ year = year, month = month, day = day, hour = 12 }) * 1000 }
    elseif type(data) ~= 'number' or data < 1 or data % 1 ~= 0 then
        return false
    end
    pending[source] = true
    local success, character = pcall(function()
        return exports.ox_core:CallPlayer(source, 'setActiveCharacter', data)
    end)
    pending[source] = nil
    if not success then lib.print.error(character) end
    return success and character ~= nil
end)

AddEventHandler('playerDropped', function() pending[source] = nil end)
