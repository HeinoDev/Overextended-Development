local ready, creatorBusy = false, false
local drives, trucks, offers = {}, {}, {}

local function persist(property, extra)
    return exports.ox_property:saveDealership(property.id, property, extra)
end
local function propertyData(id)
    return exports.ox_property:getPropertyData(id)
end
local function manager(source, property)
    if DealerAdmin(source) then
        return true
    end
    local player = Ox.GetPlayer(source)
    return player
            and (property.owner == player.charId or property.group and player.getGroup(property.group) or property.dealerEmployees and property.dealerEmployees[tostring(
                player.charId
            )] == 'manager')
        or false
end
local function staff(source, property)
    local player = Ox.GetPlayer(source)
    return manager(source, property)
        or player and property.dealerEmployees and property.dealerEmployees[tostring(player.charId)] ~= nil
end
local function currentPosition(source)
    local coords = GetEntityCoords(GetPlayerPed(source))
    return { x = coords.x, y = coords.y, z = coords.z, w = GetEntityHeading(GetPlayerPed(source)) }
end
local function sameCharacter(source, player)
    local current = Ox.GetPlayer(source)
    return current and current.charId == player.charId
end
local function clearPosition(point)
    if not point then
        return false
    end
    for _, vehicle in ipairs(GetAllVehicles()) do
        if #(GetEntityCoords(vehicle) - DealerPosition(point)) < 3 then
            return false
        end
    end
    return true
end
local function accountChange(player, amount, message, refund)
    local account = player.getAccount()
    if not account then
        return false
    end
    local method = refund and account.addBalance or account.removeBalance
    local ok, result = pcall(method, { amount = amount, message = message })
    local success = ok and type(result) == 'table' and result.success == true
    if not ok or refund and not success then
        print(
            ('Dealership bank operation failed: character %s, amount %s, %s: %s'):format(
                player.charId,
                amount,
                message,
                tostring(result)
            )
        )
    end
    return success
end
local function revenue(property, amount, seller)
    local commission = seller and math.floor(amount * DealerConfig.commissionPercent / 100) or 0
    property.dealerBalance = (property.dealerBalance or 0) + amount - commission
    if commission > 0 then
        property.dealerCommissions = property.dealerCommissions or {}
        property.dealerCommissions[tostring(seller)] = (property.dealerCommissions[tostring(seller)] or 0) + commission
    end
end
local function finishDrive(source)
    local drive = drives[source]
    if not drive then
        return
    end
    drives[source] = nil
    if GetPlayerName(source) then
        SetPlayerRoutingBucket(source, 0)
        local ped = GetPlayerPed(source)
        SetEntityCoords(ped, drive.origin.x, drive.origin.y, drive.origin.z, false, false, false, false)
        SetEntityHeading(ped, drive.origin.w)
        TriggerClientEvent('ox_vehicledealer:driveEnded', source)
    end
    drive.vehicle.delete()
end

lib.callback.register('ox_vehicledealer:creator', function(source, action, data)
    if not ready or not DealerAdmin(source) then
        return false, 'not_permitted'
    end
    if action == 'list' then
        local result = {}
        for id, property in pairs(GlobalState.ox_properties or {}) do
            if id:match('^ox_vehicledealer:') then
                result[#result + 1] = { id = id, label = property.label }
            end
        end
        return result
    end
    if creatorBusy or type(data) ~= 'table' or data.id and DealerBusy[data.id] then
        return false, 'dealer_busy'
    end
    creatorBusy = true
    if data.id then
        DealerBusy[data.id] = true
    end
    local success, result, message = pcall(function()
        local property = data.id and propertyData(data.id)
        if action == 'create' then
            if type(data.label) ~= 'string' or #data.label < 1 or #data.label > 80 then
                return false, 'invalid_name'
            end
            local point = currentPosition(source)
            local id = 'ox_vehicledealer:custom_' .. os.time() .. '_' .. source
            if propertyData(id) then
                return false, 'dealer_exists'
            end
            property = {
                id = id,
                label = data.label,
                sprite = 326,
                blip = point,
                dealerMode = 'public',
                dealerBalance = 0,
                components = {
                    {
                        type = 'showroom',
                        name = data.label,
                        point = point,
                        radius = 4,
                        catalog = {},
                        showcase = {},
                        spawns = {},
                        delivery = point,
                    },
                },
            }
        elseif not property or not data.id:match('^ox_vehicledealer:') then
            return false, 'dealer_not_found'
        elseif action == 'toggle' then
            property.dealerClosed = not property.dealerClosed
        elseif action == 'settings' then
            if type(data.label) ~= 'string' or #data.label < 1 or #data.label > 80 then
                return false, 'invalid_name'
            end
            if data.mode ~= 'public' and data.mode ~= 'owned' then
                return false, 'invalid_mode'
            end
            local owner = data.owner and tonumber(data.owner)
            if
                owner
                and (
                    owner % 1 ~= 0
                    or not MySQL.scalar.await('SELECT charId FROM characters WHERE charId = ?', { owner })
                )
            then
                return false, 'invalid_character'
            end
            local group = type(data.group) == 'string' and data.group ~= '' and data.group or nil
            if group and not Ox.GetGroup(group) then
                return false, 'invalid_group'
            end
            if data.mode == 'owned' and not owner and not group then
                return false, 'owner_required'
            end
            property.label, property.dealerMode, property.owner, property.group = data.label, data.mode, owner, group
        elseif action == 'point' then
            local component = property.components[tonumber(data.componentId)]
            if not component or component.type ~= 'showroom' then
                return false, 'component_mismatch'
            end
            component.point, component.points, component.box, component.size = currentPosition(source), nil, nil, nil
            property.blip = component.point
        elseif action == 'delivery' then
            local component = property.components[tonumber(data.componentId)]
            if not component or component.type ~= 'showroom' then
                return false, 'component_mismatch'
            end
            component.delivery = currentPosition(source)
        elseif action == 'display' then
            local component = property.components[tonumber(data.componentId)]
            local slot = tonumber(data.slot)
            if
                not component
                or not slot
                or slot % 1 ~= 0
                or slot < 1
                or slot > 20
                or not component.catalog
                or not component.catalog[data.model]
            then
                return false, 'invalid_display'
            end
            for _, displayed in pairs(DisplayedVehicles) do
                if
                    displayed.property == property.id
                    and displayed.component == data.componentId
                    and displayed.slot == slot
                then
                    return false, 'slot_has_owned_vehicle'
                end
            end
            component.spawns[slot] = currentPosition(source)
            component.showcase = component.showcase or {}
            component.showcase[slot] = data.model
        elseif action == 'remove_display' then
            local component = property.components[tonumber(data.componentId)]
            if not component or not component.showcase or not tonumber(data.slot) then
                return false, 'invalid_display'
            end
            component.showcase[tonumber(data.slot)] = nil
        elseif action == 'remove_model' then
            local component = property.components[tonumber(data.componentId)]
            if not component or not component.catalog or not component.catalog[data.model] then
                return false, 'invalid_model'
            end
            if
                MySQL.scalar.await(
                    "SELECT COUNT(*) FROM ox_dealer_orders WHERE dealer = ? AND model = ? AND status = 'pending'",
                    { property.id, data.model }
                ) > 0
            then
                return false, 'pending_orders'
            end
            component.catalog[data.model] = nil
            for slot, model in pairs(component.showcase or {}) do
                if model == data.model then
                    component.showcase[slot] = nil
                end
            end
        elseif action == 'catalog' then
            local component = property.components[tonumber(data.componentId)]
            local model = type(data.model) == 'string' and data.model:lower()
            if
                not component
                or component.type ~= 'showroom'
                or not model
                or not Ox.GetVehicleData(model)
                or ImportBlacklist[model]
            then
                return false, 'invalid_model'
            end
            local stock = tonumber(data.stock)
            if
                not ValidDealerPrice(tonumber(data.price))
                or not stock
                or stock % 1 ~= 0
                or stock < 0
                or stock > 10000
            then
                return false, 'invalid_stock'
            end
            component.catalog = component.catalog or {}
            component.catalog[model] = { price = tonumber(data.price), stock = stock }
        else
            return false, 'invalid_action'
        end
        return persist(property), 'dealer_saved', property.id
    end)
    creatorBusy = false
    if data.id then
        DealerBusy[data.id] = nil
    end
    if not success then
        print(result)
        return false, 'dealer_error'
    end
    return result, message
end)

local function purchase(source, property, component, data)
    local player = Ox.GetPlayer(source)
    local item = component.catalog[data.model]
    if not item or item.stock < 1 then
        return false, 'out_of_stock'
    end
    if not ValidDealerPrice(item.price) or not component.delivery or not clearPosition(component.delivery) then
        return false, 'delivery_blocked'
    end
    local seller
    if data.offer then
        local offer = offers[source]
        if
            not offer
            or offer.expires < os.time()
            or offer.property ~= property.id
            or offer.buyer ~= player.charId
            or offer.model ~= data.model
        then
            return false, 'offer_expired'
        end
        seller = offer.seller
        offers[source] = nil
    end
    local financeDeposit, financeBalance, financePayment = DealerFinanceTerms(item.price)
    local deposit = data.finance and financeDeposit or item.price
    if
        data.finance
        and MySQL.scalar.await(
                'SELECT COUNT(*) FROM ox_dealer_loans WHERE charId = ? AND balance > 0 AND due <= ?',
                { player.charId, os.time() }
            )
            > 0
    then
        return false, 'finance_overdue'
    end
    if
        data.finance
        and MySQL.scalar.await(
                'SELECT COUNT(*) FROM ox_dealer_loans WHERE charId = ? AND balance > 0',
                { player.charId }
            )
            >= 3
    then
        return false, 'finance_limit'
    end
    item.stock = item.stock - 1
    if not persist(property) then
        return false, 'save_failed'
    end
    if not accountChange(player, deposit, property.label .. ' purchase') then
        item.stock = item.stock + 1
        persist(property)
        return false, 'insufficient_funds'
    end
    local created, vehicle = pcall(
        Ox.CreateVehicle,
        { model = data.model, owner = player.charId },
        DealerPosition(component.delivery),
        component.delivery.w
    )
    if not created or not vehicle then
        accountChange(player, deposit, 'Vehicle purchase refund', true)
        item.stock = item.stock + 1
        persist(property)
        return false, 'vehicle_failed_to_create'
    end
    if data.finance then
        local balance, payment = financeBalance, financePayment
        local ok, err = pcall(
            MySQL.insert.await,
            'INSERT INTO ox_dealer_loans (vehicleId, charId, dealer, balance, payment, due, seller) VALUES (?, ?, ?, ?, ?, ?, ?)',
            {
                vehicle.id,
                player.charId,
                property.id,
                balance,
                payment,
                os.time() + DealerConfig.financeInterval,
                seller or 0,
            }
        )
        if not ok then
            vehicle.delete()
            accountChange(player, deposit, 'Finance creation refund', true)
            item.stock = item.stock + 1
            persist(property)
            print(err)
            return false, 'finance_failed'
        end
        vehicle.set('dealerFinance', true)
        vehicle.save()
    end
    revenue(property, deposit, seller)
    persist(property)
    local recorded, recordError = pcall(
        MySQL.insert.await,
        'INSERT INTO ox_dealer_sales (dealer, charId, model, amount, kind) VALUES (?, ?, ?, ?, ?)',
        { property.id, player.charId, data.model, deposit, data.finance and 'finance' or 'sale' }
    )
    if not recorded then
        print(recordError)
    end
    if sameCharacter(source, player) then
        SetPedIntoVehicle(player.ped, vehicle.entity, -1)
        TriggerClientEvent('ox_vehicledealer:vehicleReady', source, vehicle.netid)
    end
    return true, 'vehicle_purchased'
end

RegisterDealerCallback('ox_vehicledealer:catalog', function(source, action, data)
    if not ready then
        return false, 'dealer_loading'
    end
    local property = propertyData(data.property)
    local component = property and property.components[tonumber(data.componentId)]
    local player = Ox.GetPlayer(source)
    if not player or not player.charId or not component or type(component.catalog) ~= 'table' then
        return false, 'component_mismatch'
    end
    local access = exports.ox_property:isPermitted(source, data.property, data.componentId, 'showroom')
    if not access then
        return false, 'too_far_away'
    end
    if action == 'access' then
        return { manager = manager(source, property), staff = staff(source, property) }
    elseif action == 'buy' then
        return purchase(source, property, component, data)
    elseif action == 'testdrive' then
        if drives[source] or GetVehiclePedIsIn(player.ped, false) ~= 0 or not component.catalog[data.model] then
            return false, 'test_drive_unavailable'
        end
        local origin = currentPosition(source)
        local vehicle =
            Ox.CreateVehicle({ model = data.model }, DealerPosition(component.delivery), component.delivery.w)
        if not vehicle then
            return false, 'vehicle_failed_to_create'
        end
        if not sameCharacter(source, player) then
            vehicle.delete()
            return false, 'player_not_found'
        end
        drives[source] = { vehicle = vehicle, origin = origin }
        SetEntityRoutingBucket(vehicle.entity, 30000 + source)
        SetPlayerRoutingBucket(source, 30000 + source)
        SetPedIntoVehicle(player.ped, vehicle.entity, -1)
        TriggerClientEvent('ox_vehicledealer:vehicleReady', source, vehicle.netid)
        SetTimeout(DealerConfig.testDriveSeconds * 1000, function()
            if drives[source] and drives[source].vehicle == vehicle then
                finishDrive(source)
            end
        end)
        TriggerClientEvent('ox_vehicledealer:driveStarted', source, DealerConfig.testDriveSeconds)
        return true, 'test_drive_started'
    elseif action == 'offer' then
        if not staff(source, property) or not component.catalog[data.model] then
            return false, 'not_permitted'
        end
        local target = tonumber(data.target)
        local buyer = target and Ox.GetPlayer(target)
        if
            not buyer
            or target == source
            or GetPlayerRoutingBucket(target) ~= 0
            or #(GetEntityCoords(buyer.ped) - GetEntityCoords(player.ped)) > 5
        then
            return false, 'buyer_not_nearby'
        end
        offers[target] = {
            property = property.id,
            model = data.model,
            seller = player.charId,
            buyer = buyer.charId,
            expires = os.time() + 120,
        }
        TriggerClientEvent('ox_vehicledealer:saleOffer', target, {
            property = property.id,
            componentId = data.componentId,
            model = data.model,
            price = component.catalog[data.model].price,
            label = property.label,
        })
        return true, 'offer_sent'
    elseif action == 'commission' then
        local amount = property.dealerCommissions and property.dealerCommissions[tostring(player.charId)] or 0
        if amount < 1 then
            return false, 'no_commission'
        end
        property.dealerCommissions[tostring(player.charId)] = 0
        if not persist(property) then
            return false, 'save_failed'
        end
        if not accountChange(player, amount, 'Dealer commission', true) then
            property.dealerCommissions[tostring(player.charId)] = amount
            persist(property)
            return false, 'payment_failed'
        end
        return true, 'commission_paid'
    elseif action == 'employees' then
        if not manager(source, property) then
            return false, 'not_permitted'
        end
        local charId = tonumber(data.charId)
        if
            not charId
            or charId % 1 ~= 0
            or not MySQL.scalar.await('SELECT charId FROM characters WHERE charId = ?', { charId })
        then
            return false, 'invalid_character'
        end
        if data.role ~= 'manager' and data.role ~= 'sales' and data.role ~= 'remove' then
            return false, 'invalid_role'
        end
        property.dealerEmployees = property.dealerEmployees or {}
        property.dealerEmployees[tostring(charId)] = data.role ~= 'remove' and data.role or nil
        return persist(property), 'employees_updated'
    elseif action == 'withdraw' then
        if not manager(source, property) then
            return false, 'not_permitted'
        end
        local amount = tonumber(data.amount)
        if not ValidDealerPrice(amount) or amount > (property.dealerBalance or 0) then
            return false, 'invalid_amount'
        end
        property.dealerBalance = property.dealerBalance - amount
        if not persist(property) then
            return false, 'save_failed'
        end
        if not accountChange(player, amount, 'Dealership withdrawal', true) then
            property.dealerBalance = property.dealerBalance + amount
            persist(property)
            return false, 'payment_failed'
        end
        return true, 'withdrawn'
    elseif action == 'history' then
        if not staff(source, property) then
            return false, 'not_permitted'
        end
        return MySQL.query.await(
            'SELECT charId, model, amount, kind, createdAt FROM ox_dealer_sales WHERE dealer = ? ORDER BY id DESC LIMIT 50',
            { property.id }
        )
    elseif action == 'order' then
        if not manager(source, property) or not component.catalog[data.model] then
            return false, 'not_permitted'
        end
        local quantity = tonumber(data.quantity)
        if not quantity or quantity % 1 ~= 0 or quantity < 1 or quantity > 10 then
            return false, 'invalid_quantity'
        end
        if
            MySQL.scalar.await(
                "SELECT COUNT(*) FROM ox_dealer_orders WHERE charId = ? AND status = 'pending'",
                { player.charId }
            ) >= 3
        then
            return false, 'order_limit'
        end
        local cost = Ox.GetVehicleData(data.model).price * quantity
        if not ValidDealerPrice(cost) or not accountChange(player, cost, 'Dealership stock order') then
            return false, 'insufficient_funds'
        end
        local ok, id = pcall(
            MySQL.insert.await,
            'INSERT INTO ox_dealer_orders (dealer, componentId, charId, model, quantity, cost) VALUES (?, ?, ?, ?, ?, ?)',
            { property.id, data.componentId, player.charId, data.model, quantity, cost }
        )
        if not ok then
            accountChange(player, cost, 'Order refund', true)
            return false, 'order_failed'
        end
        return true, 'order_created'
    end
    return false, 'invalid_action'
end)

local function orderFor(source, id)
    local player = Ox.GetPlayer(source)
    if not player or not player.charId then
        return
    end
    return MySQL.single.await(
        "SELECT * FROM ox_dealer_orders WHERE id = ? AND charId = ? AND status = 'pending'",
        { id, player.charId }
    ),
        player
end
local function handleOrder(source, action, id)
    if not ready then
        return false, 'dealer_loading'
    end
    local player = Ox.GetPlayer(source)
    if not player or not player.charId then
        return false, 'player_not_found'
    end
    if action == 'list' then
        return MySQL.query.await(
            "SELECT * FROM ox_dealer_orders WHERE charId = ? AND status = 'pending'",
            { player.charId }
        )
    end
    local order = orderFor(source, tonumber(id))
    if not order then
        return false, 'order_not_found'
    end
    if trucks[source] and trucks[source].busy then
        return false, 'delivery_busy'
    end
    if action == 'pickup' then
        local previous = trucks[source]
        if
            previous
            and previous.vehicle
            and (not DoesEntityExist(previous.vehicle.entity) or GetEntityHealth(previous.vehicle.entity) <= 0)
        then
            previous.vehicle.delete()
            trucks[source] = nil
        end
        if
            trucks[source]
            or GetPlayerRoutingBucket(source) ~= 0
            or #(GetEntityCoords(player.ped) - DealerPosition(DealerConfig.deliveryPickup)) > 8
            or not clearPosition(DealerConfig.deliveryPickup)
        then
            return false, 'pickup_unavailable'
        end
        trucks[source] = { busy = true }
        local ok, vehicle = pcall(
            Ox.CreateVehicle,
            { model = DealerConfig.deliveryTruck },
            DealerPosition(DealerConfig.deliveryPickup),
            DealerConfig.deliveryPickup.w
        )
        if not ok or not vehicle then
            trucks[source] = nil
            return false, 'vehicle_failed_to_create'
        end
        if not sameCharacter(source, player) then
            vehicle.delete()
            trucks[source] = nil
            return false, 'player_not_found'
        end
        trucks[source] = { vehicle = vehicle, order = order.id }
        SetPedIntoVehicle(player.ped, vehicle.entity, -1)
        TriggerClientEvent('ox_vehicledealer:vehicleReady', source, vehicle.netid)
        local property = propertyData(order.dealer)
        local component = property and property.components[order.componentId]
        return true, component and component.delivery
    elseif action == 'deliver' then
        local truck = trucks[source]
        local property = propertyData(order.dealer)
        local component = property and property.components[order.componentId]
        if
            not truck
            or truck.order ~= order.id
            or not component
            or not component.catalog[order.model]
            or not manager(source, property)
            or GetVehiclePedIsIn(player.ped, false) ~= truck.vehicle.entity
            or GetPedInVehicleSeat(truck.vehicle.entity, -1) ~= player.ped
            or GetPlayerRoutingBucket(source) ~= 0
            or #(GetEntityCoords(truck.vehicle.entity) - DealerPosition(component.delivery)) > 8
        then
            return false, 'delivery_not_ready'
        end
        truck.busy = true
        component.catalog[order.model].stock = component.catalog[order.model].stock + order.quantity
        if
            not persist(property, {
                {
                    query = "UPDATE ox_dealer_orders SET status = 'delivered' WHERE id = ? AND status = 'pending'",
                    values = { order.id },
                },
            })
        then
            truck.busy = false
            return false, 'save_failed'
        end
        local recorded, recordError = pcall(
            MySQL.insert.await,
            'INSERT INTO ox_dealer_sales (dealer, charId, model, amount, kind) VALUES (?, ?, ?, ?, ?)',
            { order.dealer, player.charId, order.model, order.cost, 'import' }
        )
        if not recorded then
            print(recordError)
        end
        truck.vehicle.delete()
        trucks[source] = nil
        return true, 'stock_delivered'
    elseif action == 'cancel' then
        local changed = MySQL.update.await(
            "UPDATE ox_dealer_orders SET status = 'cancelled' WHERE id = ? AND status = 'pending'",
            { order.id }
        )
        if changed ~= 1 then
            return false, 'order_not_found'
        end
        local refunded, paid = pcall(accountChange, player, order.cost, 'Cancelled stock order refund', true)
        if not refunded or not paid then
            MySQL.update.await("UPDATE ox_dealer_orders SET status = 'pending' WHERE id = ?", { order.id })
            return false, 'refund_failed'
        end
        if trucks[source] then
            trucks[source].vehicle.delete()
            trucks[source] = nil
        end
        return true, 'order_cancelled'
    end
    return false, 'invalid_action'
end
local orderBusy = {}
lib.callback.register('ox_vehicledealer:orders', function(source, action, id)
    if not ready then
        return false, 'dealer_loading'
    end
    if action == 'list' then
        return handleOrder(source, action, id)
    end
    local order = orderFor(source, tonumber(id))
    if not order or orderBusy[order.id] or DealerBusy[order.dealer] then
        return false, 'order_busy'
    end
    orderBusy[order.id], DealerBusy[order.dealer] = true, true
    local result = table.pack(pcall(handleOrder, source, action, id))
    orderBusy[order.id], DealerBusy[order.dealer] = nil, nil
    if not result[1] then
        if trucks[source] then
            trucks[source].busy = false
        end
        print(result[2])
        return false, 'delivery_error'
    end
    return table.unpack(result, 2, result.n)
end)

local loanBusy = {}
local function payLoan(row)
    if loanBusy[row.vehicleId] or DealerBusy[row.dealer] then
        return false
    end
    loanBusy[row.vehicleId], DealerBusy[row.dealer] = true, true
    local account = Ox.GetCharacterAccount(row.charId)
    local amount = math.min(row.payment, row.balance)
    local result = account and account.removeBalance({ amount = amount, message = 'Vehicle finance installment' })
    if not result or not result.success then
        loanBusy[row.vehicleId], DealerBusy[row.dealer] = nil, nil
        return false
    end
    local changed = MySQL.update.await(
        'UPDATE ox_dealer_loans SET balance = balance - ?, due = ? WHERE vehicleId = ? AND balance = ?',
        { amount, os.time() + DealerConfig.financeInterval, row.vehicleId, row.balance }
    )
    if changed ~= 1 then
        account.addBalance({ amount = amount, message = 'Finance installment refund' })
        loanBusy[row.vehicleId], DealerBusy[row.dealer] = nil, nil
        return false
    end
    local property = propertyData(row.dealer)
    if property then
        revenue(property, amount, row.seller ~= 0 and row.seller or nil)
        persist(property)
    end
    loanBusy[row.vehicleId], DealerBusy[row.dealer] = nil, nil
    return true
end
lib.callback.register('ox_vehicledealer:finance', function(source, action, id)
    if not ready then
        return false, 'dealer_loading'
    end
    local player = Ox.GetPlayer(source)
    if not player or not player.charId then
        return false, 'player_not_found'
    end
    if action == 'list' then
        return MySQL.query.await(
            'SELECT l.*, v.model, v.plate FROM ox_dealer_loans l JOIN vehicles v ON v.id=l.vehicleId WHERE l.charId = ? AND l.balance > 0',
            { player.charId }
        )
    end
    if action ~= 'pay' and action ~= 'settle' then
        return false, 'invalid_action'
    end
    local row = MySQL.single.await(
        'SELECT * FROM ox_dealer_loans WHERE vehicleId = ? AND charId = ? AND balance > 0',
        { tonumber(id), player.charId }
    )
    if not row then
        return false, 'finance_not_found'
    end
    if action == 'settle' and row then
        row.payment = row.balance
    end
    local ok, result = pcall(payLoan, row)
    if not ok then
        loanBusy[row.vehicleId], DealerBusy[row.dealer] = nil, nil
        print(result)
    end
    return ok and result or false, ok and result and 'finance_payment_processed' or 'finance_payment_failed'
end)

AddEventHandler('ox:playerLogout', function(playerId)
    finishDrive(playerId)
    if trucks[playerId] and trucks[playerId].vehicle then
        trucks[playerId].vehicle.delete()
    end
    trucks[playerId], offers[playerId] = nil, nil
end)
RegisterNetEvent('ox_vehicledealer:endDrive', function()
    finishDrive(source)
end)
AddEventHandler('playerDropped', function()
    local source = source
    if drives[source] then
        drives[source].vehicle.delete()
        drives[source] = nil
    end
    if trucks[source] and trucks[source].vehicle then
        trucks[source].vehicle.delete()
    end
    trucks[source], offers[source] = nil, nil
end)
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then
        return
    end
    for source in pairs(drives) do
        finishDrive(source)
    end
    for _, truck in pairs(trucks) do
        if truck.vehicle then
            truck.vehicle.delete()
        end
    end
end)

MySQL.ready(function()
    MySQL.query.await(
        [[CREATE TABLE IF NOT EXISTS ox_dealer_sales (id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, dealer VARCHAR(100) NOT NULL, charId INT UNSIGNED NOT NULL, model VARCHAR(30) NOT NULL, amount BIGINT UNSIGNED NOT NULL, kind VARCHAR(20) NOT NULL, createdAt TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX (dealer))]]
    )
    MySQL.query.await(
        [[CREATE TABLE IF NOT EXISTS ox_dealer_loans (vehicleId INT UNSIGNED PRIMARY KEY, charId INT UNSIGNED NOT NULL, dealer VARCHAR(100) NOT NULL, balance BIGINT UNSIGNED NOT NULL, payment BIGINT UNSIGNED NOT NULL, due BIGINT UNSIGNED NOT NULL, seller INT UNSIGNED NOT NULL DEFAULT 0, INDEX (charId), INDEX (due))]]
    )
    MySQL.query.await(
        [[CREATE TABLE IF NOT EXISTS ox_dealer_orders (id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, dealer VARCHAR(100) NOT NULL, componentId INT UNSIGNED NOT NULL, charId INT UNSIGNED NOT NULL, model VARCHAR(30) NOT NULL, quantity INT UNSIGNED NOT NULL, cost BIGINT UNSIGNED NOT NULL, status VARCHAR(20) NOT NULL DEFAULT 'pending', INDEX (charId))]]
    )
    while
        not GlobalState.ox_properties or not GlobalState.ox_properties['ox_vehicledealer:premium_deluxe_motorsport']
    do
        Wait(100)
    end
    local property = propertyData('ox_vehicledealer:premium_deluxe_motorsport')
    local component = property.components[4]
    if not component.catalog then
        property.dealerMode = 'public'
        component.catalog, component.showcase = {}, {}
        component.delivery = { x = -28.6, y = -1081.5, z = 26.1, w = 70.0 }
        for index, model in ipairs(DealerConfig.starterModels) do
            local vehicle = Ox.GetVehicleData(model)
            if vehicle then
                component.catalog[model] = { price = vehicle.price, stock = 5 }
                component.showcase[index] = model
            end
        end
        persist(property)
    end
    ready = true
    CreateThread(function()
        while true do
            local queried, rows =
                pcall(MySQL.query.await, 'SELECT * FROM ox_dealer_loans WHERE balance > 0 AND due <= ?', { os.time() })
            if queried and type(rows) == 'table' then
                for _, row in ipairs(rows) do
                    local ok, err = pcall(payLoan, row)
                    if not ok then
                        loanBusy[row.vehicleId], DealerBusy[row.dealer] = nil, nil
                        print(err)
                    end
                end
            else
                print(rows)
            end
            Wait(60000)
        end
    end)
end)
