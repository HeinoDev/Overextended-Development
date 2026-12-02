local config = require 'config'
local state = require 'client.state'
local utils = require 'client.utils'
local fuel = require 'client.fuel'

local pumpOptions = {
    {
        distance = 2,
        icon = 'fas fa-gas-pump',
        label = locale('start_fueling'),
        canInteract = function()
            return not state.isFueling and not cache.vehicle and not lib.progressActive()
                and state.lastVehicle and DoesEntityExist(state.lastVehicle) and DoesVehicleUseFuel(state.lastVehicle)
                and #(GetEntityCoords(state.lastVehicle) - GetEntityCoords(cache.ped)) <= 3
        end,
        onSelect = function()
            if utils.getMoney() < config.priceTick then
                return lib.notify({ type = 'error', description = locale('refuel_cannot_afford') })
            end

            fuel.startFueling(state.lastVehicle, true)
        end,
    }
}

if config.petrolCan.enabled then
    pumpOptions[#pumpOptions + 1] = {
        distance = 2,
        icon = 'fas fa-faucet',
        label = locale('petrolcan_buy_or_refill'),
        onSelect = function(data)
            local petrolCan = GetSelectedPedWeapon(cache.ped) == `WEAPON_PETROLCAN`
            local price = petrolCan and config.petrolCan.refillPrice or config.petrolCan.price

            if utils.getMoney() < price then
                return lib.notify({ type = 'error', description = locale('petrolcan_cannot_afford') })
            end

            fuel.getPetrolCan(data.coords, petrolCan)
        end,
    }

    exports.ox_target:addGlobalVehicle({
        distance = 2,
        icon = 'fas fa-gas-pump',
        label = locale('start_fueling'),
        canInteract = function(entity)
            return not state.isFueling and not cache.vehicle and not lib.progressActive()
                and DoesVehicleUseFuel(entity) and state.petrolCan
        end,
        onSelect = function(data)
            fuel.startFueling(data.entity, false)
        end,
    })
end

exports.ox_target:addModel(config.pumpModels, pumpOptions)