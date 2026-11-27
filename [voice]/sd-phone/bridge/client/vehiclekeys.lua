 
local framework = require 'bridge.shared.framework'

local RESOURCES = {
    'ai-vehiclekeys', 'qbx_vehiclekeys', 'qb-vehiclekeys', 'qs-vehiclekeys', 'Renewed-Vehiclekeys',
    'dusa_vehiclekeys', 'wasabi_carlock', 'vehicles_keys', 'mk_vehiclekeys',
}

local M = {}

function M.active()
    for i = 1, #RESOURCES do
        if GetResourceState(RESOURCES[i]) == 'started' then return RESOURCES[i] end
    end
    return nil
end

local function norm(p)
    return type(p) == 'string' and (p:gsub('%s+$', ''):upper()) or ''
end

local function findByPlate(plate)
    local want = norm(plate)
    if want == '' then return nil end
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        if DoesEntityExist(veh) and norm(GetVehicleNumberPlateText(veh)) == want then
            return veh
        end
    end
    return nil
end

function M.isLocked(plate)
    if not M.active() then return nil end
    local veh = findByPlate(plate)
    if not veh then return nil end
    local status = GetVehicleDoorLockStatus(veh)
    if type(status) ~= 'number' or status == 0 then return nil end
    return status >= 2
end

local function blip(veh, locked)
    local flashes = locked and 2 or 1
    CreateThread(function()
        for i = 1, flashes do
            SetVehicleIndicatorLights(veh, 0, true)
            SetVehicleIndicatorLights(veh, 1, true)
            Wait(190)
            SetVehicleIndicatorLights(veh, 0, false)
            SetVehicleIndicatorLights(veh, 1, false)
            if i < flashes then Wait(150) end
        end
    end)
end

local function fobLights(veh)
    CreateThread(function()
        SetVehicleLights(veh, 2)
        Wait(250)
        SetVehicleLights(veh, 1)
        Wait(200)
        SetVehicleLights(veh, 0)
    end)
end

function M.setLocked(plate, locked)
    local veh = findByPlate(plate)
    if not veh then return nil end
    if NetworkGetEntityIsNetworked(veh) and not NetworkHasControlOfEntity(veh) then
        NetworkRequestControlOfEntity(veh)
    end

    local sys       = M.active()
    local lockstate = locked and 2 or 1
    if sys == 'ai-vehiclekeys' then
        local applied = lib.callback.await('sd-phone:server:garages:setLock', false, NetworkGetNetworkIdFromEntity(veh), locked)
        if applied == nil then return nil end
        PlaySoundFromEntity(-1, 'Remote_Control_Fob', veh, 'PI_Menu_Sounds', false, 0)
        fobLights(veh)
        return applied
    elseif sys == 'qbx_vehiclekeys' then
        TriggerServerEvent('qb-vehiclekeys:server:setVehLockState', NetworkGetNetworkIdFromEntity(veh), lockstate)
        PlaySoundFromEntity(-1, 'Remote_Control_Fob', veh, 'PI_Menu_Sounds', false, 0)
        fobLights(veh)
    elseif sys == 'Renewed-Vehiclekeys' then
        local applied = lib.callback.await('sd-phone:server:garages:setLock', false, NetworkGetNetworkIdFromEntity(veh), locked)
        if applied == nil then return nil end
        fobLights(veh)
        return applied
    else
        SetVehicleDoorsLocked(veh, lockstate)
        blip(veh, locked)
    end
    return locked
end

function M.giveKeys(plate, veh)
    if framework.aicore then return end

    local sys = M.active()
    if not sys or type(plate) ~= 'string' or plate == '' or not DoesEntityExist(veh) then return end

    pcall(function()
        if sys == 'qbx_vehiclekeys' or sys == 'qb-vehiclekeys' then
            TriggerEvent('vehiclekeys:client:SetOwner', plate)
        elseif sys == 'qs-vehiclekeys' then
            exports['qs-vehiclekeys']:GiveKeys(plate, GetEntityArchetypeName(veh))
        elseif sys == 'Renewed-Vehiclekeys' then
            exports['Renewed-Vehiclekeys']:addKey(plate)
        elseif sys == 'dusa_vehiclekeys' then
            exports['dusa_vehiclekeys']:AddKey(plate)
        elseif sys == 'wasabi_carlock' then
            exports['wasabi_carlock']:GiveKey(plate)
        elseif sys == 'vehicles_keys' then
            TriggerServerEvent('vehicles_keys:selfGiveVehicleKeys', plate)
        elseif sys == 'mk_vehiclekeys' then
            exports['mk_vehiclekeys']:AddKey(veh)
        end
    end)
end

return M
