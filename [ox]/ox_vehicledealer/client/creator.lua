local function save(action, data)
    local ok, message = lib.callback.await('ox_vehicledealer:creator', false, action, data)
    lib.notify({ description = tostring(message or 'Saved'):gsub('_', ' '), type = ok and 'success' or 'error' })
end
local function edit(id)
    local property = exports.ox_property:getPropertyData(id)
    if not property then
        return
    end
    local componentId
    for index, component in ipairs(property.components) do
        if component.type == 'showroom' then
            componentId = index
            break
        end
    end
    if not componentId then
        return lib.notify({ description = 'This property has no showroom.', type = 'error' })
    end
    local component = property.components[componentId]
    lib.registerContext({
        id = 'dealer_creator_edit',
        title = property.label,
        menu = 'dealer_creator',
        options = {
            {
                title = property.dealerClosed and 'Reopen dealership' or 'Close dealership',
                icon = 'power-off',
                onSelect = function()
                    save('toggle', { id = id })
                end,
            },
            {
                title = 'Name, ownership and access',
                icon = 'gear',
                onSelect = function()
                    local data = lib.inputDialog('Dealership settings', {
                        { type = 'input', label = 'Name', required = true, default = property.label },
                        {
                            type = 'select',
                            label = 'Type',
                            required = true,
                            default = property.dealerMode or 'public',
                            options = { { value = 'public', label = 'Public' }, {
                                value = 'owned',
                                label = 'Player / group owned',
                            } },
                        },
                        { type = 'number', label = 'Owner character ID', min = 1, default = property.owner },
                        { type = 'input', label = 'Group name', default = property.group },
                    })
                    if data then
                        save('settings', { id = id, label = data[1], mode = data[2], owner = data[3], group = data[4] })
                    end
                end,
            },
            {
                title = 'Move interaction and blip here',
                icon = 'location-dot',
                onSelect = function()
                    save('point', { id = id, componentId = componentId })
                end,
            },
            {
                title = 'Set purchase / mission delivery point here',
                icon = 'truck',
                onSelect = function()
                    save('delivery', { id = id, componentId = componentId })
                end,
            },
            {
                title = 'Add or edit catalogue vehicle / stock',
                icon = 'car',
                onSelect = function()
                    local data = lib.inputDialog(
                        'Catalogue vehicle',
                        {
                            { type = 'input', label = 'Model spawn name', required = true },
                            { type = 'number', label = 'Retail price', required = true, min = 1 },
                            { type = 'number', label = 'Stock', required = true, min = 0, max = 10000, default = 5 },
                        }
                    )
                    if data then
                        save(
                            'catalog',
                            { id = id, componentId = componentId, model = data[1], price = data[2], stock = data[3] }
                        )
                    end
                end,
            },
            {
                title = 'Remove catalogue vehicle',
                icon = 'trash',
                onSelect = function()
                    local models = {}
                    for model in pairs(component.catalog or {}) do
                        models[#models + 1] = { label = model, value = model }
                    end
                    local data = lib.inputDialog(
                        'Remove catalogue vehicle',
                        { { type = 'select', label = 'Model', required = true, options = models } }
                    )
                    if data then
                        save('remove_model', { id = id, componentId = componentId, model = data[1] })
                    end
                end,
            },
            {
                title = 'Place display vehicle here',
                description = 'Stand at the intended vehicle position and face the intended direction.',
                icon = 'eye',
                onSelect = function()
                    local models = {}
                    for model in pairs(component.catalog or {}) do
                        models[#models + 1] = { label = model, value = model }
                    end
                    local data = lib.inputDialog(
                        'Display slot',
                        {
                            { type = 'number', label = 'Slot (1–20)', required = true, min = 1, max = 20 },
                            { type = 'select', label = 'Vehicle', required = true, options = models },
                        }
                    )
                    if data then
                        save('display', { id = id, componentId = componentId, slot = data[1], model = data[2] })
                    end
                end,
            },
            {
                title = 'Remove display vehicle',
                icon = 'trash',
                onSelect = function()
                    local data = lib.inputDialog(
                        'Remove display',
                        { { type = 'number', label = 'Slot (1–20)', required = true, min = 1, max = 20 } }
                    )
                    if data then
                        save('remove_display', { id = id, componentId = componentId, slot = data[1] })
                    end
                end,
            },
        },
    })
    lib.showContext('dealer_creator_edit')
end
RegisterCommand('dealercreator', function()
    local dealers, message = lib.callback.await('ox_vehicledealer:creator', false, 'list')
    if not dealers then
        return lib.notify({ description = message or 'Not permitted', type = 'error' })
    end
    local options = {
        {
            title = 'Create dealership here',
            icon = 'plus',
            onSelect = function()
                local data = lib.inputDialog('New dealership', { { type = 'input', label = 'Name', required = true } })
                if data then
                    save('create', { label = data[1] })
                end
            end,
        },
    }
    for _, dealer in ipairs(dealers) do
        options[#options + 1] = {
            title = dealer.label,
            description = dealer.id,
            onSelect = function()
                edit(dealer.id)
            end,
        }
    end
    lib.registerContext({ id = 'dealer_creator', title = 'Dealership creator', options = options })
    lib.showContext('dealer_creator')
end)
