local config = require 'config'

if not config then return end

if config.versionCheck then lib.versionCheck('overextended/ox_fuel') end

local ox_inventory = exports.ox_inventory

---@param vehicle number
---@param fuel number
---@param reduceOnly? boolean
local function setFuelState(vehicle, fuel, reduceOnly)
	if vehicle == 0 or GetEntityType(vehicle) ~= 2 then
		return
	end

	local state = Entity(vehicle).state
	fuel = math.clamp(fuel, 0, reduceOnly and state.fuel or 100)

	state:set('fuel', fuel, true)
end

---@param playerId number
---@param price number
---@return boolean?
local function defaultPaymentMethod(playerId, price)
	local success = ox_inventory:RemoveItem(playerId, 'money', price)

	if success then return true end

	local money = ox_inventory:GetItemCount(playerId, 'money')

	TriggerClientEvent('ox_lib:notify', playerId, {
		type = 'error',
		description = locale('not_enough_money', price - money)
	})
end

local payMoney = defaultPaymentMethod

exports('setPaymentMethod', function(fn)
	payMoney = fn or defaultPaymentMethod
end)

local sessions = {}
local stations = loadfile('data.stations')()

local function validNumber(value)
    return type(value) == 'number' and value == value and value ~= math.huge and value ~= -math.huge
end

local function nearPump(ped)
    local coords = GetEntityCoords(ped)

    for _, pumps in pairs(stations) do
        for i = 1, #pumps do
            if #(coords - pumps[i]) <= 5 then return true end
        end
    end
end

local function nearbyVehicle(playerId, netid)
    if not validNumber(netid) then return end

    local ped = GetPlayerPed(playerId)
    local vehicle = NetworkGetEntityFromNetworkId(netid)

    if ped == 0 or vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then return end
    if #(GetEntityCoords(ped) - GetEntityCoords(vehicle)) > 6 then return end

    return vehicle, ped
end

RegisterNetEvent('ox_fuel:startFueling', function(netid, isPump, initialFuel)
    local playerId = source
    sessions[playerId] = nil
    if type(isPump) ~= 'boolean' or not validNumber(initialFuel) then return end

    local vehicle, ped = nearbyVehicle(playerId, netid)
    if not vehicle or (isPump and not nearPump(ped)) then return end

    local item = not isPump and ox_inventory:GetCurrentWeapon(playerId)
    if not isPump and (not item or item.name ~= 'WEAPON_PETROLCAN') then return end

    local storedFuel = Entity(vehicle).state.fuel
    sessions[playerId] = {
        vehicle = vehicle,
        netid = netid,
        isPump = isPump,
        fuel = math.clamp(validNumber(storedFuel) and storedFuel or initialFuel, 0, 100),
        started = GetGameTimer(),
        slot = item and item.slot,
    }
end)

local function finishFueling(playerId, netid, isPump, requestedFuel)
    local session = sessions[playerId]
    sessions[playerId] = nil
    if not session or session.netid ~= netid or session.isPump ~= isPump or not validNumber(requestedFuel) then return end

    local vehicle, ped = nearbyVehicle(playerId, netid)
    if vehicle ~= session.vehicle or (isPump and not nearPump(ped)) then return end

    local elapsed = GetGameTimer() - session.started
    if elapsed < 0 or elapsed > 600000 then return end

    local ticks = math.ceil(math.max(0, requestedFuel - session.fuel) / config.refillValue - 0.000001)
    local maxTicks = math.floor(elapsed / config.refillTick) + 1
    if ticks <= 0 or ticks > maxTicks then return end

    local current = Entity(vehicle).state.fuel
    if validNumber(current) and math.abs(current - session.fuel) > 0.01 then return end

    return session, vehicle, ticks
end

RegisterNetEvent('ox_fuel:pay', function(_, fuel, netid)
    local playerId = source
    local session, vehicle, ticks = finishFueling(playerId, netid, true, fuel)
    if not session then return end

    local price = ticks * config.priceTick
    if not payMoney(playerId, price) then return end

    fuel = math.min(100, session.fuel + ticks * config.refillValue)
    setFuelState(vehicle, fuel)
    TriggerClientEvent('ox_lib:notify', playerId, {
        type = 'success',
        description = locale('fuel_success', math.floor(fuel), price)
    })
end)

RegisterNetEvent('ox_fuel:fuelCan', function(hasCan)
    local playerId = source
    local ped = GetPlayerPed(playerId)
    if not config.petrolCan.enabled or type(hasCan) ~= 'boolean' or ped == 0 or not nearPump(ped) then return end

    local price = hasCan and config.petrolCan.refillPrice or config.petrolCan.price
    if hasCan then
        local item = ox_inventory:GetCurrentWeapon(playerId)
        if not item or item.name ~= 'WEAPON_PETROLCAN' or not payMoney(playerId, price) then return end

        item.metadata.durability = 100
        item.metadata.ammo = 100
        ox_inventory:SetMetadata(playerId, item.slot, item.metadata)
        TriggerClientEvent('ox_lib:notify', playerId, {
            type = 'success',
            description = locale('petrolcan_refill', price)
        })
    else
        if not ox_inventory:CanCarryItem(playerId, 'WEAPON_PETROLCAN', 1) then
            return TriggerClientEvent('ox_lib:notify', playerId, {
                type = 'error',
                description = locale('petrolcan_cannot_carry')
            })
        end

        if not payMoney(playerId, price) then return end
        ox_inventory:AddItem(playerId, 'WEAPON_PETROLCAN', 1)
        TriggerClientEvent('ox_lib:notify', playerId, {
            type = 'success',
            description = locale('petrolcan_buy', price)
        })
    end
end)

RegisterNetEvent('ox_fuel:updateFuelCan', function(_, netid, fuel)
    local playerId = source
    local session, vehicle, ticks = finishFueling(playerId, netid, false, fuel)
    if not session then return end

    local item = ox_inventory:GetCurrentWeapon(playerId)
    if not item or item.name ~= 'WEAPON_PETROLCAN' or item.slot ~= session.slot then return end

    local durability = tonumber(item.metadata.durability) or 0
    local used = ticks * config.durabilityTick
    if used > durability then return end

    durability = math.floor(durability - used)
    item.metadata.durability = durability
    item.metadata.ammo = durability
    ox_inventory:SetMetadata(playerId, item.slot, item.metadata)
    setFuelState(vehicle, math.min(100, session.fuel + ticks * config.refillValue))
end)

AddEventHandler('playerDropped', function()
    sessions[source] = nil
end)
RegisterNetEvent('ox_fuel:setFuel', function(fuel)
    if not validNumber(fuel) then return end
	local playerPed = GetPlayerPed(source)
	local handle = GetVehiclePedIsIn(playerPed, false)

	setFuelState(handle, fuel, true)
end)