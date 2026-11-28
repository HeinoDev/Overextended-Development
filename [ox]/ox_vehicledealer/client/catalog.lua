local previews, revision = {}, 0
local function notify(message, success)
    if message then
        lib.notify({ description = tostring(message):gsub('_', ' '), type = success and 'success' or 'error' })
    end
end
local function request(component, action, data)
    data = data or {}
    data.property, data.componentId = component.property, component.componentId
    local success, message = lib.callback.await('ox_vehicledealer:catalog', false, action, data)
    if type(message) == 'string' then
        notify(message, success)
    end
    return success, message
end
local function confirmPurchase(component, model, item, finance, offer)
    local content = ('Buy %s for %s?'):format(model, DealerMoney(item.price))
    if finance then
        local deposit, balance, payment = DealerFinanceTerms(item.price)
        content = ('Deposit: %s\nFinanced total including %s%% interest: %s\nUp to %s payments of %s, every %s hours. Last payment is adjusted. Payments debit your character bank account automatically, including while offline. Unpaid balances remain due.'):format(
            DealerMoney(deposit),
            DealerConfig.financeInterestPercent,
            DealerMoney(balance),
            DealerConfig.financePayments,
            DealerMoney(payment),
            DealerConfig.financeInterval / 3600
        )
    end
    if
        lib.alertDialog({
            header = finance and 'Vehicle financing' or 'Purchase vehicle',
            content = content,
            cancel = true,
        }) == 'confirm'
    then
        request(component, 'buy', { model = model, finance = finance, offer = offer })
    end
end
function BuildDealerCatalog(component, property)
    local permissions = request(component, 'access') or {}
    local options = {}
    for model, item in pairs(component.catalog or {}) do
        local vehicle = Ox.GetVehicleData(model)
        local name = vehicle and vehicle.name or model
        options[#options + 1] = {
            title = ('%s · %s'):format(name, DealerMoney(item.price)),
            description = ('Stock: %s'):format(item.stock),
            icon = 'car',
            onSelect = function()
                local choices = {
                    {
                        title = 'Buy vehicle',
                        description = DealerMoney(item.price),
                        disabled = item.stock < 1,
                        onSelect = function()
                            confirmPurchase(component, model, item, false)
                        end,
                    },
                    {
                        title = 'Finance vehicle',
                        disabled = item.stock < 1,
                        onSelect = function()
                            confirmPurchase(component, model, item, true)
                        end,
                    },
                    {
                        title = 'Test drive',
                        description = ('%s seconds'):format(DealerConfig.testDriveSeconds),
                        onSelect = function()
                            request(component, 'testdrive', { model = model })
                        end,
                    },
                }
                if permissions.staff then
                    choices[#choices + 1] = {
                        title = 'Offer to nearby customer',
                        onSelect = function()
                            local input = lib.inputDialog(
                                'Sales offer',
                                { { type = 'number', label = 'Customer server ID', required = true, min = 1 } }
                            )
                            if input then
                                request(component, 'offer', { model = model, target = input[1] })
                            end
                        end,
                    }
                end
                if permissions.manager then
                    choices[#choices + 1] = {
                        title = 'Order stock delivery',
                        description = 'Pay wholesale, collect the delivery truck at the docks, then return it here.',
                        onSelect = function()
                            local input = lib.inputDialog(
                                'Order stock',
                                {
                                    {
                                        type = 'number',
                                        label = 'Quantity (1–10)',
                                        required = true,
                                        min = 1,
                                        max = 10,
                                        default = 1,
                                    },
                                }
                            )
                            if
                                input
                                and lib.alertDialog({
                                        header = 'Confirm stock order',
                                        content = DealerMoney((vehicle and vehicle.price or item.price) * input[1]),
                                        cancel = true,
                                    })
                                    == 'confirm'
                            then
                                request(component, 'order', { model = model, quantity = input[1] })
                            end
                        end,
                    }
                end
                lib.registerContext({ id = 'dealer_model', title = name, menu = 'component_menu', options = choices })
                lib.showContext('dealer_model')
            end,
        }
    end
    options[#options + 1] = {
        title = 'Your vehicle finance',
        icon = 'file-invoice',
        onSelect = function()
            ExecuteCommand('vehiclefinance')
        end,
    }
    if permissions.staff then
        options[#options + 1] = {
            title = 'Sales and import history',
            icon = 'clock',
            onSelect = function()
                local rows = request(component, 'history')
                if type(rows) ~= 'table' then
                    return
                end
                local history = {}
                for _, row in ipairs(rows) do
                    history[#history + 1] = {
                        title = ('%s · %s'):format(row.model, DealerMoney(row.amount)),
                        description = ('%s · character %s · %s'):format(
                            row.kind,
                            row.charId,
                            tostring(row.createdAt)
                        ),
                        readOnly = true,
                    }
                end
                lib.registerContext({ id = 'dealer_history', title = 'Latest 50 transactions', options = history })
                lib.showContext('dealer_history')
            end,
        }
        options[#options + 1] = {
            title = 'Collect your commission',
            icon = 'coins',
            onSelect = function()
                request(component, 'commission')
            end,
        }
    end
    if permissions.manager then
        options[#options + 1] = {
            title = 'Manage employees',
            icon = 'users',
            onSelect = function()
                local data = lib.inputDialog('Employee access', {
                    { type = 'number', label = 'Character ID', required = true, min = 1 },
                    {
                        type = 'select',
                        label = 'Role',
                        required = true,
                        options = {
                            { label = 'Sales', value = 'sales' },
                            { label = 'Manager', value = 'manager' },
                            { label = 'Remove', value = 'remove' },
                        },
                    },
                })
                if data then
                    request(component, 'employees', { charId = data[1], role = data[2] })
                end
            end,
        }
        options[#options + 1] = {
            title = 'Withdraw business revenue',
            description = DealerMoney(property.dealerBalance or 0),
            icon = 'money-bill',
            onSelect = function()
                local data = lib.inputDialog(
                    'Withdraw revenue',
                    { { type = 'number', label = 'Amount', required = true, min = 1 } }
                )
                if data then
                    request(component, 'withdraw', { amount = data[1] })
                end
            end,
        }
        options[#options + 1] = {
            title = 'Stock delivery missions',
            icon = 'truck',
            onSelect = function()
                ExecuteCommand('dealerorders')
            end,
        }
    end
    return { options = options }
end

local function clearPreviews()
    revision = revision + 1
    for _, entry in pairs(previews) do
        if entry.entity and DoesEntityExist(entry.entity) then
            exports.ox_target:removeLocalEntity(entry.entity)
            DeleteEntity(entry.entity)
        end
    end
    previews = {}
end
CreateThread(function()
    while true do
        local coords = GetEntityCoords(cache.ped)
        local generation = revision
        local wanted = {}
        for id, property in pairs(GlobalState.ox_properties or {}) do
            if id:match('^ox_vehicledealer:') and not property.dealerClosed then
                for index, component in ipairs(property.components or {}) do
                    if type(component.catalog) == 'table' then
                        for slot, model in pairs(component.showcase or {}) do
                            local spawn = component.spawns[tonumber(slot)]
                            local occupied = false
                            for _, display in pairs(DisplayedVehicles) do
                                if
                                    display.property == id
                                    and display.component == index
                                    and display.slot == tonumber(slot)
                                then
                                    occupied = true
                                    break
                                end
                            end
                            if
                                spawn
                                and not occupied
                                and component.catalog[model]
                                and #(coords - DealerPosition(spawn)) < 80
                            then
                                local key = id .. ':' .. index .. ':' .. slot
                                wanted[key] = true
                                if not previews[key] then
                                    previews[key] = {}
                                    local hash = joaat(model)
                                    if IsModelInCdimage(hash) and IsModelAVehicle(hash) then
                                        local ok = pcall(lib.requestModel, hash, 5000)
                                        if ok and generation == revision then
                                            local entity =
                                                CreateVehicle(hash, spawn.x, spawn.y, spawn.z, spawn.w, false, false)
                                            previews[key].entity = entity
                                            SetVehicleOnGroundProperly(entity)
                                            FreezeEntityPosition(entity, true)
                                            SetVehicleDoorsLocked(entity, 2)
                                            SetEntityInvincible(entity, true)
                                            SetVehicleDirtLevel(entity, 0)
                                            exports.ox_target:addLocalEntity(entity, {
                                                {
                                                    label = 'Browse dealership · '
                                                        .. DealerMoney(component.catalog[model].price),
                                                    icon = 'fa-solid fa-car',
                                                    onSelect = function()
                                                        local current = exports.ox_property:getPropertyData(id, index)
                                                        local menu = BuildDealerCatalog(current, property)
                                                        lib.registerContext({
                                                            id = 'component_menu',
                                                            title = property.label,
                                                            options = menu.options,
                                                        })
                                                        lib.showContext('component_menu')
                                                    end,
                                                },
                                            })
                                        end
                                        if ok then
                                            SetModelAsNoLongerNeeded(hash)
                                        end
                                        if not ok or generation ~= revision then
                                            previews[key] = nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        for key, entry in pairs(previews) do
            if not wanted[key] then
                if entry.entity then
                    exports.ox_target:removeLocalEntity(entry.entity)
                    DeleteEntity(entry.entity)
                end
                previews[key] = nil
            end
        end
        Wait(1000)
    end
end)
AddStateBagChangeHandler('ox_properties', 'global', clearPreviews)
RegisterNetEvent('ox_vehicledealer:driveStarted', function(seconds)
    lib.showTextUI(('Test drive · %ss · /endtestdrive to return'):format(seconds))
end)
RegisterNetEvent('ox_vehicledealer:driveEnded', function()
    local _, text = lib.isTextUIOpen()
    if text and text:find('Test drive', 1, true) then
        lib.hideTextUI()
    end
end)
RegisterCommand('endtestdrive', function()
    TriggerServerEvent('ox_vehicledealer:endDrive')
end)
RegisterNetEvent('ox_vehicledealer:saleOffer', function(data)
    local component = { property = data.property, componentId = data.componentId }
    local input = lib.inputDialog(data.label .. ' · ' .. DealerMoney(data.price), {
        {
            type = 'select',
            label = 'Payment',
            required = true,
            options = { { label = 'Pay in full', value = 'cash' }, { label = 'Finance', value = 'finance' } },
        },
    })
    if input then
        confirmPurchase(component, data.model, { price = data.price }, input[1] == 'finance', true)
    end
end)
RegisterCommand('vehiclefinance', function()
    local rows, message = lib.callback.await('ox_vehicledealer:finance', false, 'list')
    if not rows then
        return notify(message)
    end
    local options = {}
    for _, row in ipairs(rows) do
        options[#options + 1] = {
            title = row.model .. ' · ' .. row.plate,
            description = ('Remaining %s · payment %s · due %s'):format(
                DealerMoney(row.balance),
                DealerMoney(row.payment),
                os.date('%Y-%m-%d %H:%M', row.due)
            ),
            onSelect = function()
                lib.registerContext({
                    id = 'dealer_finance_payment',
                    title = row.model .. ' · ' .. row.plate,
                    options = {
                        {
                            title = 'Pay installment',
                            description = DealerMoney(math.min(row.payment, row.balance)),
                            onSelect = function()
                                local ok, msg =
                                    lib.callback.await('ox_vehicledealer:finance', false, 'pay', row.vehicleId)
                                notify(msg, ok)
                            end,
                        },
                        {
                            title = 'Repay remaining balance',
                            description = DealerMoney(row.balance),
                            onSelect = function()
                                if
                                    lib.alertDialog({
                                        header = 'Repay finance?',
                                        content = DealerMoney(row.balance),
                                        cancel = true,
                                    }) == 'confirm'
                                then
                                    local ok, msg =
                                        lib.callback.await('ox_vehicledealer:finance', false, 'settle', row.vehicleId)
                                    notify(msg, ok)
                                end
                            end,
                        },
                    },
                })
                lib.showContext('dealer_finance_payment')
            end,
        }
    end
    lib.registerContext({ id = 'dealer_finance', title = 'Vehicle finance', options = options })
    lib.showContext('dealer_finance')
end)
RegisterCommand('dealerorders', function()
    local rows, message = lib.callback.await('ox_vehicledealer:orders', false, 'list')
    if not rows then
        return notify(message)
    end
    local options = {}
    for _, row in ipairs(rows) do
        options[#options + 1] = {
            title = ('%s × %s'):format(row.quantity, row.model),
            description = DealerMoney(row.cost),
            onSelect = function()
                lib.registerContext({
                    id = 'dealer_order',
                    title = 'Stock delivery',
                    options = {
                        {
                            title = 'Navigate to pickup',
                            onSelect = function()
                                SetNewWaypoint(DealerConfig.deliveryPickup.x, DealerConfig.deliveryPickup.y)
                            end,
                        },
                        {
                            title = 'Collect truck at pickup',
                            onSelect = function()
                                local ok, point = lib.callback.await('ox_vehicledealer:orders', false, 'pickup', row.id)
                                if ok and type(point) == 'table' then
                                    SetNewWaypoint(point.x, point.y)
                                    notify(
                                        'Drive the truck to the marked dealership. Open /dealerorders there to complete delivery.',
                                        true
                                    )
                                else
                                    notify(point)
                                end
                            end,
                        },
                        {
                            title = 'Complete delivery here',
                            onSelect = function()
                                local ok, msg = lib.callback.await('ox_vehicledealer:orders', false, 'deliver', row.id)
                                notify(msg, ok)
                            end,
                        },
                        {
                            title = 'Cancel order and refund',
                            onSelect = function()
                                if
                                    lib.alertDialog({
                                        header = 'Cancel order?',
                                        content = DealerMoney(row.cost),
                                        cancel = true,
                                    })
                                    == 'confirm'
                                then
                                    local ok, msg =
                                        lib.callback.await('ox_vehicledealer:orders', false, 'cancel', row.id)
                                    notify(msg, ok)
                                end
                            end,
                        },
                    },
                })
                lib.showContext('dealer_order')
            end,
        }
    end
    lib.registerContext({ id = 'dealer_orders', title = 'Pending stock deliveries', options = options })
    lib.showContext('dealer_orders')
end)
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then
        return
    end
    clearPreviews()
    local _, text = lib.isTextUIOpen()
    if text and text:find('Test drive', 1, true) then
        lib.hideTextUI()
    end
end)

RegisterNetEvent('ox_vehicledealer:vehicleReady', function(netId)
    if type(netId) ~= 'number' then
        return
    end
    local ok, entity = pcall(lib.waitFor, function()
        if NetworkDoesEntityExistWithNetworkId(netId) then
            local vehicle = NetToVeh(netId)
            if vehicle ~= 0 then
                return vehicle
            end
        end
    end, 'Vehicle did not stream in time', 5000)
    if ok and IsEntityAVehicle(entity) then
        TaskWarpPedIntoVehicle(cache.ped, entity, -1)
    end
end)
