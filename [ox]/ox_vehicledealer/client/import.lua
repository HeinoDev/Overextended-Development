exports.ox_property:registerComponentAction('import', function(component)
    if cache.vehicle then
        return lib.notify({title = 'You cannot shop while in a vehicle', type = 'error'})
    end

    if DisplayVehicle.origin then return end
    local restrictions = component.restrictions
    if not restrictions then return end
    local allowedClasses = {}
    for i = 0, 22 do
        local class = restrictions.class[i]
        if class then
            allowedClasses[#allowedClasses + 1] = i
        end
    end

    SendNUIMessage({
        action = 'setVisible',
        data = {
            visible = true,
            categories = allowedClasses,
            types = restrictions.type,
            weapons = restrictions.weapons,
        }
    })

    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    NetworkStartSoloTutorialSession()
    SetPlayerInvincible(cache.playerId, true)

    local interiorId = GetInteriorFromEntity(cache.ped)
    DisplayVehicle.origin = GetEntityCoords(cache.ped)
    DisplayVehicle.coords = interiorId == 0 and DisplayVehicle.origin or vec3(GetInteriorPosition(interiorId))
    DisplayVehicle.component = component

    while DisplayVehicle.coords do
        DisableAllControlActions(0)

        if IsDisabledControlPressed(0, 25) then
            EnableControlAction(0, 0, true)
            EnableControlAction(0, 1, true)
            EnableControlAction(0, 2, true)
        end

        Wait(0)
    end
end, {'All access'})

local function rgbToVector(str)
    local r, g, b = string.strsplit(',', str:sub(5, -2))
    return vec3(tonumber(r) or 0, tonumber(g) or 0, tonumber(b) or 0)
end

RegisterNUICallback('changeColor', function(data, cb)
    cb(1)

    if not DisplayVehicle.entity or type(data) ~= 'table' then return end

    if type(data[1]) == 'string' and data[1] ~= '' then
        DisplayVehicle.primary = rgbToVector(data[1])
        SetVehicleCustomPrimaryColour(DisplayVehicle.entity, DisplayVehicle.primary.x, DisplayVehicle.primary.y, DisplayVehicle.primary.z)
    end

    if type(data[2]) == 'string' and data[2] ~= '' then
        DisplayVehicle.secondary = rgbToVector(data[2])
        SetVehicleCustomSecondaryColour(DisplayVehicle.entity, DisplayVehicle.secondary.x, DisplayVehicle.secondary.y, DisplayVehicle.secondary.z)
    end
end)

RegisterNUICallback('purchaseVehicle', function(data, cb)
    cb(1)
    local component = DisplayVehicle.component
    if not component or not DisplayVehicle.entity or type(data) ~= 'table' or data.model ~= DisplayVehicle.model then return end
    local primary, secondary = GetVehicleColours(DisplayVehicle.entity)
    local roofLivery = GetVehicleRoofLivery(DisplayVehicle.entity)
    local response, msg
    local purchase = {
        property = component.property,
        componentId = component.componentId,
        model = data.model,
        color1 = DisplayVehicle.primary and { DisplayVehicle.primary.x, DisplayVehicle.primary.y, DisplayVehicle.primary.z } or primary,
        color2 = DisplayVehicle.secondary and { DisplayVehicle.secondary.x, DisplayVehicle.secondary.y, DisplayVehicle.secondary.z } or secondary,
        livery = DisplayVehicle.livery or -1,
        roofLivery = roofLivery ~= -1 and roofLivery or nil
    }
    CloseUi()
    local deadline = GetGameTimer() + 3000
    while NetworkIsInTutorialSession() and GetGameTimer() < deadline do Wait(0) end
    if NetworkIsInTutorialSession() then
        msg = 'wrong_instance'
    else
        response, msg = lib.callback.await('ox_vehicledealer:import', 100, 'import', purchase)
    end
    if msg then
        lib.notify({title = msg, type = response and 'success' or 'error'})
    end
end)

RegisterNUICallback('clickVehicle', function(data, cb)
    cb(1)

    if not DisplayVehicle.coords or type(data) ~= 'table' or type(data.model) ~= 'string' then return end
    local hash = joaat(data.model)
    if not IsModelAVehicle(hash) then return end
    local request = {}
    DisplayVehicle.request = request
    if not pcall(lib.requestModel, hash, 5000) then return end
    if DisplayVehicle.request ~= request then SetModelAsNoLongerNeeded(hash) return end

    if DisplayVehicle.entity then
        SetVehicleAsNoLongerNeeded(DisplayVehicle.entity)
        DeleteEntity(DisplayVehicle.entity)
    end

    local entity = CreateVehicle(hash, DisplayVehicle.coords.x, DisplayVehicle.coords.y, DisplayVehicle.coords.z + 1.0, 90.0, false, false)
    SetModelAsNoLongerNeeded(hash)
    DisplayVehicle.entity = DoesEntityExist(entity) and entity or nil
    DisplayVehicle.model = DisplayVehicle.entity and data.model or nil
    DisplayVehicle.primary, DisplayVehicle.secondary, DisplayVehicle.livery = nil, nil, nil
    if not DisplayVehicle.entity then return end

    SetVehicleOnGroundProperly(entity)
    SetPedIntoVehicle(cache.ped, entity, -1)
    FreezeEntityPosition(entity, true)
    SetVehicleDirtLevel(entity, 0.0)
    SetEntityCollision(entity, false, false)

    if GetVehicleLivery(entity) ~= -1 then
        SetVehicleLivery(entity, 0)
        DisplayVehicle.livery = 0
    end
end)
