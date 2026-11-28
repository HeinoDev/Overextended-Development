RegisterCommand('job', function(source)
    if source == 0 then return end

    local player = exports.ox_core:GetPlayer(source)
    if not player or not player.charId then return end

    local name = exports.ox_core:CallPlayer(source, 'get', 'activeGroup')
    local grade

    if name then
        grade = exports.ox_core:CallPlayer(source, 'getGroup', name)
    else
        local job = exports.ox_core:CallPlayer(source, 'getGroupByType', 'job')
        if job then name, grade = table.unpack(job) end
    end

    local group = name and GlobalState['group.' .. name]
    local rank = group and group.grades and group.grades[grade]
    local message = group and ('%s - %s'):format(group.label or name, rank or grade or 'Ukendt rang')
        or 'Du har intet job.'

    TriggerClientEvent('chat:addMessage', source, {
        color = { 100, 180, 255 },
        args = { 'Job', message }
    })
end, false)
