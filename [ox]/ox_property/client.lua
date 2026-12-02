local properties, zones, blips, furniture = {}, {}, {}, {}
local actions, current, home = {}, nil, nil
local componentAction
local function notify(message, success)
    if message then
        lib.notify({ description = message, type = success and 'success' or 'error' })
    end
end
local function access(property)
    local player = Ox.GetPlayer()
    if not player or not player.charId then return false end
    return PropertyAccess(property, player.charId, property.group and player.getGroup(property.group))
end
exports('registerComponentAction', function(kind, callback, permissions)
    actions[kind] = { callback = callback, permissions = permissions }
end)
exports('getCurrentComponent', function()
    return current
end)
exports('getPropertyData', function(id, index)
    if not id and current then
        id, index = current.property, current.componentId
    end
    local property = properties[id]
    if not property or not index then return property end
    return property.components and property.components[index]
end)
exports('isPermitted', function()
    return current and properties[current.property] and access(properties[current.property]) or 2
end)

local function clearFurniture()
    for _, entity in ipairs(furniture) do
        DeleteEntity(entity)
    end
    furniture = {}
end
local function loadFurniture()
    clearFurniture()
    for _, item in ipairs(home and properties[home] and properties[home].furniture or {}) do
        local hash = joaat(item.model)
        if IsModelInCdimage(hash) then
            lib.requestModel(hash)
            local entity = CreateObject(hash, item.x, item.y, item.z, false, false, false)
            SetEntityHeading(entity, item.heading)
            FreezeEntityPosition(entity, true)
            furniture[#furniture + 1] = entity
            SetModelAsNoLongerNeeded(hash)
        end
    end
end
local function houseAction(action, id, data)
    local success, message = lib.callback.await('ox_property:action', false, action, id, data)
    notify(message, success)
    if success and action == 'enter' then
        home = id
        loadFurniture()
    elseif success and action == 'exit' then
        home = nil
        clearFurniture()
    end
    return success
end
local function houseMenu(id)
    local property = properties[id]
    local options = {}
    if home == id then
        options[#options + 1] = {
            title = 'Leave property',
            icon = 'door-open',
            onSelect = function()
                houseAction('exit', id)
            end,
        }
    else
        options[#options + 1] = {
            title = 'Enter property',
            icon = 'house',
            onSelect = function()
                houseAction('enter', id)
            end,
        }
    end
    if not property.owner then
        options[#options + 1] = {
            title = ('Purchase for $%s'):format(lib.math.groupdigits(property.price)),
            icon = 'dollar-sign',
            onSelect = function()
                if
                    lib.alertDialog({
                        header = property.label,
                        content = ('Purchase this property for $%s?'):format(lib.math.groupdigits(property.price)),
                        cancel = true,
                    }) == 'confirm'
                then
                    houseAction('buy', id)
                end
            end,
        }
    end
    if home ~= id and property.components[2] and property.components[2].type == 'parking' then
        options[#options + 1] = {
            title = 'Garage',
            icon = 'car',
            onSelect = function()
                componentAction(property.components[2])
            end,
        }
    end
    if home ~= id and property.owner == Ox.GetPlayer().charId then
        options[#options + 1] = {
            title = 'Set garage here',
            icon = 'square-parking',
            onSelect = function()
                houseAction('garage', id)
            end,
        }
    end
    if access(property) == 1 then
        options[#options + 1] = {
            title = property.locked and 'Unlock property' or 'Lock property',
            icon = 'lock',
            onSelect = function()
                houseAction('lock', id)
            end,
        }
        if home == id then
            options[#options + 1] = {
                title = 'Open storage',
                icon = 'box',
                onSelect = function()
                    houseAction('stash', id)
                end,
            }
        end
        if property.owner == Ox.GetPlayer().charId then
            options[#options + 1] = {
                title = 'Manage keys',
                icon = 'key',
                onSelect = function()
                    local data = lib.inputDialog('Property keys', {
                        { type = 'number', label = 'Character ID', required = true, min = 1 },
                        { type = 'checkbox', label = 'Remove key' },
                    })
                    if data then
                        houseAction('keys', id, { charId = data[1], remove = data[2] })
                    end
                end,
            }
            if home == id then
                options[#options + 1] = {
                    title = 'Place furniture here',
                    icon = 'couch',
                    onSelect = function()
                        local items = {}
                        for index, item in ipairs(PropertyConfig.furniture) do
                            items[#items + 1] = { value = index, label = item.label }
                        end
                        local data = lib.inputDialog(
                            'Furniture',
                            { { type = 'select', label = 'Furniture', options = items, required = true } }
                        )
                        if data then
                            houseAction('furniture', id, { item = data[1] })
                        end
                    end,
                }
                options[#options + 1] = {
                    title = 'Remove furniture',
                    icon = 'trash',
                    onSelect = function()
                        local items = {}
                        for index, item in ipairs(property.furniture or {}) do
                            items[#items + 1] = { value = index, label = index .. ': ' .. item.model }
                        end
                        local data = lib.inputDialog(
                            'Remove furniture',
                            { { type = 'select', label = 'Furniture', options = items, required = true } }
                        )
                        if data then
                            houseAction('furniture', id, { remove = data[1] })
                        end
                    end,
                }
            end
        end
    end
    lib.registerContext({ id = 'property_house', title = property.label, options = options })
    lib.showContext('property_house')
end

componentAction = function(component)
    current = component
    local action = actions[component.type]
    if action then
        local menu, kind = action.callback(component)
        if menu and kind == 'contextMenu' then
            for _, submenu in pairs(menu.subMenus or {}) do
                lib.registerContext(submenu)
            end
            local options = menu.options or {}
            if #options == 0 then
                local list = {}
                for title, option in pairs(options) do
                    option.title = title
                    list[#list + 1] = option
                end
                options = list
            end
            lib.registerContext({ id = 'component_menu', title = component.name or component.type, options = options })
            lib.showContext('component_menu')
        end
    elseif component.type == 'stash' then
        local ok, message =
            lib.callback.await('ox_property:component', false, component.property, component.componentId, 'stash')
        notify(message, ok)
    elseif component.type == 'parking' then
        if cache.vehicle then
            local ok, message = lib.callback.await(
                'ox_property:component',
                false,
                component.property,
                component.componentId,
                'store',
                lib.getVehicleProperties(cache.vehicle)
            )
            notify(message, ok)
        else
            local rows, message =
                lib.callback.await('ox_property:component', false, component.property, component.componentId, 'list')
            if not rows then
                return notify(message)
            end
            local options = {}
            for _, row in ipairs(rows) do
                options[#options + 1] = {
                    title = row.plate .. ' - ' .. row.model,
                    onSelect = function()
                        local ok, msg = lib.callback.await(
                            'ox_property:component',
                            false,
                            component.property,
                            component.componentId,
                            'retrieve',
                            row.id
                        )
                        notify(msg, ok)
                    end,
                }
            end
            lib.registerContext({ id = 'property_parking', title = component.name or 'Garage', options = options })
            lib.showContext('property_parking')
        end
    elseif component.type == 'management' then
        notify('Configure business owners and groups in ox_property/config.lua.')
    end
end

lib.callback.register('ox_property:findClearSpawn', function()
    if not current then
        return
    end
    for index, spawn in ipairs(current.spawns or {}) do
        if not IsAnyVehicleNearPoint(spawn.x, spawn.y, spawn.z, 3.0) then
            return { id = index, coords = { x = spawn.x, y = spawn.y, z = spawn.z }, heading = spawn.w }
        end
    end
end)

local function componentAllowed(property, component)
    local permission = component.type == 'import' and not property.owner and not property.group and 1
        or access(property)
    return actions[component.type]
            and (not actions[component.type].permissions or actions[component.type].permissions[permission] ~= nil)
        or permission == 1
            and (component.type == 'stash' or component.type == 'parking' or component.type == 'management')
end

local promptedComponent
local interactionBusy = false
lib.addKeybind({
    name = 'ox_property_component',
    description = 'Open nearby property component',
    defaultKey = 'E',
    onPressed = function()
        if not promptedComponent or interactionBusy or lib.getOpenContextMenu() or IsNuiFocused() then
            return
        end
        interactionBusy = true
        local ok, err = pcall(componentAction, promptedComponent)
        interactionBusy = false
        if not ok then
            print(err)
            notify('Unable to open this component.')
        end
    end,
})
CreateThread(function()
    local prompt
    while true do
        local closest, distance
        if not home and not interactionBusy and not IsNuiFocused() and not IsPauseMenuActive() then
            local coords = GetEntityCoords(cache.ped)
            for _, property in pairs(properties) do
                if not property.entrance and not property.dealerClosed then
                    for _, component in ipairs(property.components or {}) do
                        if componentAllowed(property, component) and PropertyNear(coords, component) then
                            local point = component.point
                                or component.sphere
                                or component.box
                                or component.points and component.points[1]
                            local nextDistance = point and #(coords - PropertyVector(point)) or 0
                            if not distance or nextDistance < distance then
                                closest, distance = component, nextDistance
                            end
                        end
                    end
                end
            end
        end
        promptedComponent = closest
        local text = closest and ('[E] %s'):format(closest.name or closest.type)
        if prompt ~= text then
            local _, currentText = lib.isTextUIOpen()
            if prompt and currentText == prompt then
                lib.hideTextUI()
            end
            if text then
                lib.showTextUI(text)
            end
            prompt = text
        end
        Wait(200)
    end
end)

local function rebuild()
    for _, zone in ipairs(zones) do
        exports.ox_target:removeZone(zone)
    end
    for _, blip in ipairs(blips) do
        RemoveBlip(blip)
    end
    zones, blips = {}, {}
    local function sphere(point, label, callback, canInteract, radius)
        zones[#zones + 1] = exports.ox_target:addSphereZone({
            coords = PropertyVector(point),
            radius = radius or 2.0,
            options = {
                {
                    label = label,
                    icon = 'fa-solid fa-house',
                    distance = 3.0,
                    canInteract = canInteract,
                    onSelect = callback,
                },
            },
        })
    end
    for id, property in pairs(properties) do
        if property.entrance then
            sphere(property.entrance, property.label, function()
                houseMenu(id)
            end, function()
                return not home
            end)
            local interior = PropertyConfig.interiors[property.interior]
            if interior then
                sphere(interior.exit, property.label, function()
                    houseMenu(id)
                end, function()
                    return home == id
                end)
            end
            local garage = property.components[2]
            if garage and garage.type == 'parking' then
                sphere(garage.point, 'Garage', function()
                    componentAction(garage)
                end, function()
                    return not home and access(property) == 1
                end)
            end
            local point = property.entrance
            local blip = AddBlipForCoord(point.x, point.y, point.z)
            SetBlipSprite(blip, 40)
            SetBlipColour(blip, access(property) == 1 and 2 or property.owner and 0 or 3)
            SetBlipAsShortRange(blip, true)
            SetBlipScale(blip, 0.65)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentString(property.label)
            EndTextCommandSetBlipName(blip)
            blips[#blips + 1] = blip
        elseif not property.dealerClosed then
            if property.blip then
                local blip = AddBlipForCoord(property.blip.x, property.blip.y, property.blip.z or 0.0)
                SetBlipSprite(blip, property.sprite or 40)
                SetBlipAsShortRange(blip, true)
                BeginTextCommandSetBlipName('STRING')
                AddTextComponentString(property.label)
                EndTextCommandSetBlipName(blip)
                blips[#blips + 1] = blip
            end
            for _, component in ipairs(property.components or {}) do
                local function canInteract()
                    return componentAllowed(property, component)
                end
                if component.points and #component.points >= 3 then
                    zones[#zones + 1] = exports.ox_target:addPolyZone({
                        points = component.points,
                        thickness = component.thickness or 4,
                        options = {
                            {
                                label = component.name or property.label,
                                icon = 'fa-solid fa-car',
                                distance = 5,
                                canInteract = canInteract,
                                onSelect = function()
                                    componentAction(component)
                                end,
                            },
                        },
                    })
                elseif component.box then
                    zones[#zones + 1] = exports.ox_target:addBoxZone({
                        coords = PropertyVector(component.box),
                        size = component.size or vec3(4, 4, 4),
                        rotation = component.rotation or 0,
                        options = {
                            {
                                label = component.name or property.label,
                                icon = 'fa-solid fa-car',
                                distance = 5,
                                canInteract = canInteract,
                                onSelect = function()
                                    componentAction(component)
                                end,
                            },
                        },
                    })
                else
                    for _, point in pairs(component.points or { component.point or component.sphere }) do
                        sphere(point, component.name or property.label, function()
                            componentAction(component)
                        end, canInteract)
                    end
                end
            end
        end
    end
end

CreateThread(function()
    while not GlobalState.ox_properties do
        Wait(100)
    end
    properties = GlobalState.ox_properties
    rebuild()
end)
AddStateBagChangeHandler('ox_properties', 'global', function(_, _, value)
    properties = value or {}
    rebuild()
    if home then
        loadFurniture()
    end
end)
RegisterCommand('property', function()
    if home then
        return houseMenu(home)
    end
    local coords = GetEntityCoords(cache.ped)
    for id, property in pairs(properties) do
        if property.entrance and #(coords - PropertyVector(property.entrance)) < 5 then
            return houseMenu(id)
        end
    end
    notify('No property nearby.')
end)
RegisterCommand('propertycreate', function()
    if not lib.callback.await('ox_property:canCreate', false) then
        return notify('You do not have permission to create properties.')
    end
    local interiors = {}
    for id, interior in pairs(PropertyConfig.interiors) do
        interiors[#interiors + 1] = { value = id, label = interior.label }
    end
    local data = lib.inputDialog('Create property at your position', {
        { type = 'input', label = 'Property name', required = true },
        { type = 'number', label = 'Price', required = true, min = 1 },
        { type = 'select', label = 'Interior', options = interiors, required = true },
    })
    if data then
        local ok, message =
            lib.callback.await('ox_property:create', false, { label = data[1], price = data[2], interior = data[3] })
        notify(message or (ok and 'Property created'), ok)
    end
end)
AddEventHandler('ox:playerLoaded', rebuild)
AddEventHandler('ox:playerLogout', function()
    home = nil
    current = nil
    clearFurniture()
end)
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then
        return
    end
    for _, zone in ipairs(zones) do
        exports.ox_target:removeZone(zone)
    end
    for _, blip in ipairs(blips) do
        RemoveBlip(blip)
    end
    clearFurniture()
    local _, text = lib.isTextUIOpen()
    if promptedComponent and text == ('[E] %s'):format(promptedComponent.name or promptedComponent.type) then
        lib.hideTextUI()
    end
end)
