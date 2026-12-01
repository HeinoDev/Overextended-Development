local active = false
local preview

local function clearPreview()
    if preview and DoesEntityExist(preview) then DeleteEntity(preview) end
    preview = nil
end

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then clearPreview() end
end)

local function validPolygon(points)
    if #points < 3 then return false end
    local area = 0
    for i = 1, #points do
        local a, b = points[i], points[i % #points + 1]
        if a.x == b.x and a.y == b.y then return false end
        area = area + a.x * b.y - b.x * a.y
    end
    if math.abs(area) < 0.01 then return false end
    local ok, zone = pcall(lib.zones.poly, { points = points, thickness = 5.0 })
    if not ok then return false end
    local simple = zone.polygon:isSimple()
    zone:remove()
    return simple
end

local function formatGarage(name, id, points, spawns)
    local lines = {
        ('    [%q] = {'):format(id),
        ('        label = %q,'):format(name),
        '        zone = {',
        '            points = {',
    }
    for _, point in ipairs(points) do
        lines[#lines + 1] = ('                vec3(%.2f, %.2f, %.2f),'):format(point.x, point.y, point.z)
    end
    lines[#lines + 1] = '            },'
    lines[#lines + 1] = '            thickness = 5.0,'
    lines[#lines + 1] = '        },'
    lines[#lines + 1] = '        spawns = {'
    for _, spawn in ipairs(spawns) do
        lines[#lines + 1] = ('            vec4(%.2f, %.2f, %.2f, %.2f),'):format(spawn.x, spawn.y, spawn.z, spawn.w)
    end
    lines[#lines + 1] = '        },'
    lines[#lines + 1] = '    },'
    return table.concat(lines, '\n')
end

RegisterNetEvent('ox_garage:creator', function()
    if active then return end
    active = true
    local model = joaat('adder')
    local loaded = pcall(lib.requestModel, model)
    if not loaded then
        active = false
        lib.notify({ description = locale('creator_preview_failed'), type = 'error' })
        return
    end
    local coords = GetEntityCoords(cache.ped)
    preview = CreateVehicle(model, coords.x, coords.y, coords.z, 0.0, false, false)
    SetModelAsNoLongerNeeded(model)
    if not preview or preview == 0 or not DoesEntityExist(preview) then
        active = false
        preview = nil
        lib.notify({ description = locale('creator_preview_failed'), type = 'error' })
        return
    end
    SetEntityCollision(preview, false, false)
    FreezeEntityPosition(preview, true)
    SetEntityAlpha(preview, 150, false)
    SetEntityVisible(preview, false, false)
    local points, spawns, history = {}, {}, {}
    lib.showTextUI(locale('creator_controls'))
    while active do
        Wait(0)
        for _, control in ipairs({ 38, 47, 177, 191, 73 }) do DisableControlAction(0, control, true) end
        for i, point in ipairs(points) do
            DrawMarker(28, point.x, point.y, point.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.2, 0.2, 0.2, 50, 150, 255, 180, false, false, 2, false, nil, nil, false)
            local nextPoint = points[i + 1] or (#points > 2 and points[1])
            if nextPoint then DrawLine(point.x, point.y, point.z, nextPoint.x, nextPoint.y, nextPoint.z, 50, 150, 255, 255) end
        end
        local hit, _, target, normal = lib.raycast.fromCamera(1, 4, 30.0)
        local validTarget = hit and target and normal and normal.z >= 0.7
        local heading = (GetGameplayCamRot(2).z + 360.0) % 360.0
        SetEntityVisible(preview, validTarget and true or false, false)
        if validTarget then
            SetEntityCoordsNoOffset(preview, target.x, target.y, target.z + 0.5, false, false, false)
            SetEntityHeading(preview, heading)
        end
        for _, spawn in ipairs(spawns) do
            DrawMarker(1, spawn.x, spawn.y, spawn.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2.0, 2.0, 0.5, 50, 255, 100, 150, false, false, 2, false, nil, nil, false)
        end
        if IsDisabledControlJustReleased(0, 38) then
            local coords = GetEntityCoords(cache.ped)
            points[#points + 1] = vec3(coords.x, coords.y, points[1] and points[1].z or coords.z)
            history[#history + 1] = points
        elseif IsDisabledControlJustReleased(0, 47) then
            if validTarget then
                spawns[#spawns + 1] = vec4(target.x, target.y, target.z + 0.5, heading)
                history[#history + 1] = spawns
            else
                lib.notify({ description = locale('creator_no_surface'), type = 'error' })
            end
        elseif IsDisabledControlJustReleased(0, 177) then
            local last = table.remove(history)
            if last then table.remove(last) end
        elseif IsDisabledControlJustReleased(0, 73) then
            active = false
        elseif IsDisabledControlJustReleased(0, 191) then
            if #spawns == 0 or not validPolygon(points) then
                lib.notify({ description = locale('creator_invalid'), type = 'error' })
            else
                lib.hideTextUI()
                local input = lib.inputDialog(locale('creator_title'), {
                    { type = 'input', label = locale('creator_name'), required = true, min = 1, max = 80 },
                })
                if input then
                    local name = input[1]:match('^%s*(.-)%s*$')
                    local id = name:lower():gsub('[^%w]+', '_'):gsub('^_+', ''):gsub('_+$', '')
                    if id == '' or #id > 43 or Garages[id] then
                        lib.notify({ description = locale('creator_bad_name'), type = 'error' })
                    else
                        lib.setClipboard(formatGarage(name, id, points, spawns))
                        lib.notify({ description = locale('creator_copied'), type = 'success' })
                        active = false
                    end
                end
                if active then lib.showTextUI(locale('creator_controls')) end
            end
        end
    end
    lib.hideTextUI()
    clearPreview()
end)
