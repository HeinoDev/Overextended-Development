function PropertyVector(point)
    return vec3(point.x, point.y, point.z or 0.0)
end

function PropertyNear(coords, component, extra)
    extra = extra or 0
    if component.box then
        local box, size = component.box, component.size or vec3(4, 4, 4)
        local angle = math.rad(component.rotation or 0)
        local x, y = coords.x - box.x, coords.y - box.y
        local cosine, sine = math.cos(angle), math.sin(angle)
        return math.abs(x * cosine + y * sine) <= size.x / 2 + extra
            and math.abs(y * cosine - x * sine) <= size.y / 2 + extra
            and math.abs(coords.z - box.z) <= size.z / 2 + extra
    end
    local points = component.points or { component.point or component.sphere }
    if #points >= 3 then
        local within = false
        local previous = points[#points]
        for _, point in ipairs(points) do
            if
                (point.y > coords.y) ~= (previous.y > coords.y)
                and coords.x < (previous.x - point.x) * (coords.y - point.y) / (previous.y - point.y) + point.x
            then
                within = not within
            end
            previous = point
        end
        if within and math.abs(coords.z - (points[1].z or coords.z)) <= (component.thickness or 4) + extra then
            return true
        end
    end
    for _, point in pairs(points) do
        if #(coords - PropertyVector(point)) <= (component.radius or 2.5) + extra then
            return true
        end
    end
    return false
end

function PropertyAccess(property, charId, group)
    if not charId then
        return false
    end
    if property.dealerEmployees and property.dealerEmployees[tostring(charId)] then
        return 1
    end
    if property.owner == charId or property.keys and property.keys[tostring(charId)] or property.group and group then
        return 1
    end
    return 2
end

function PropertyAmount(amount)
    return type(amount) == 'number' and amount == amount and amount > 0 and amount < 1000000000 and amount % 1 == 0
end
