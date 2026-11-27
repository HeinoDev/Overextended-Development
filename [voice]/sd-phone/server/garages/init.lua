 
 
local garages = require 'bridge.server.garages'
 
local player  = require 'bridge.server.player'
 
local util    = require 'server.util'
 
local images  = require 'server.garages.images'
 
local G       = require 'configs.garages'

local CUSTOM_IMAGES = G.Enabled ~= false and G.CustomImages ~= false

if CUSTOM_IMAGES then
    CreateThread(function()
        local ok, err = pcall(images.ensureSchema)
        if not ok then
            print(('^1[sd-phone:garages]^0 custom image schema failed, the option is off: %s'):format(tostring(err)))
            CUSTOM_IMAGES = false
        end
    end)
end

local LIST_TTL = 2

local listCache = {}

util.onCleanup(function(_src, cid) if cid then listCache[cid] = nil end end)

local function sweep(now)
    for cid, entry in pairs(listCache) do
        if (now - entry.at) >= LIST_TTL then listCache[cid] = nil end
    end
end

lib.callback.register('sd-phone:server:garages:list', function(src)
    local cid = player.getRealIdentifier(src)
    local hit = cid and listCache[cid]
    if hit and (os.time() - hit.at) < LIST_TTL then return { success = true, data = hit.data } end
    sweep(os.time())

    local data = garages.list(src)
    if CUSTOM_IMAGES and cid and type(data) == 'table' then
        local byPlate = images.forCitizen(cid)
        if next(byPlate) then
            for i = 1, #data do
                local key = images.key(data[i].plate)
                if key and byPlate[key] then data[i].customImage = byPlate[key] end
            end
        end
    end
    if cid then listCache[cid] = { at = os.time(), data = data } end
    return { success = true, data = data }
end)

local function ownsPlate(src, key)
    local list = garages.list(src)
    for i = 1, #(list or {}) do
        if images.key(list[i].plate) == key then return true end
    end
    return false
end

lib.callback.register('sd-phone:server:garages:setImage', function(src, payload)
    if not CUSTOM_IMAGES then return util.fail('garages.customImagesOff', 'Custom vehicle photos are turned off') end
    local cid = player.getRealIdentifier(src)
    if not cid then return util.fail('common.notAuthorized', 'Not authorized') end

    local key = images.key(type(payload) == 'table' and payload.plate or nil)
    if not key then return util.fail('garages.invalidPlate', 'Invalid plate') end
    if not ownsPlate(src, key) then return util.fail('garages.notYourVehicle', 'That is not one of your vehicles') end

    local url = type(payload) == 'table' and payload.url or nil
    if url == nil or url == '' then
        images.clear(cid, key)
    elseif not images.set(cid, key, url) then
        return util.fail('garages.photoNotYours', 'Pick a photo from your own library')
    end

    listCache[cid] = nil
    return util.ok({ plate = key, url = (url ~= '' and url) or nil })
end)

lib.callback.register('sd-phone:server:garages:setLock', function(src, netId, locked)
    local ai = GetResourceState('ai-vehiclekeys') == 'started'
    local renewed = GetResourceState('Renewed-Vehiclekeys') == 'started'
    if not ai and not renewed then return nil end
    if type(locked) ~= 'boolean' then return nil end

    local veh = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if not veh or veh == 0 or GetEntityType(veh) ~= 2 then return nil end

    if ai then
        if exports['ai-core']:HasVehicleKeys(src, veh) ~= true then return nil end
        exports['ai-vehiclekeys']:SetLockState(veh, locked and 'lock' or 'unlock')
    else
        local plate = images.key(GetVehicleNumberPlateText(veh))
        if not plate or not ownsPlate(src, plate) then return nil end
        Entity(veh).state:set('vehicleLock', { lock = locked and 2 or 1, sound = true }, true)
    end
    return locked == true
end)

local function diagnosticLines(src)
    local d = garages.diagnose(src)
    return {
        ('system      : %s'):format(d.system),
        ('table       : %s (%d row(s) for you)'):format(d.table, d.rows),
        ('garage col  : %s'):format(d.garageCol or 'NONE of the profile candidates'),
        ('state col   : %s'):format(d.stateCol or 'NONE of the profile candidates'),
        ('parked table: %s'):format(d.parkedTable and (d.parkedTable .. (d.parkedCols and ' (present)' or ' (MISSING)')) or 'n/a'),
        ('garages     : %d with usable coords'):format(d.garages),
        ('row columns : %s'):format(table.concat(d.columns, ', ')),
    }
end

lib.addCommand('garagediag', {
    help = 'Print what the sd-phone garage bridge detected: system, table, resolved columns and garage coords',
    restricted = 'group.admin',
}, function(source)
    local lines = diagnosticLines(source)
    for i = 1, #lines do
        print('^5[sd-phone:garagediag]^0 ' .. lines[i])
        if source and source > 0 then
            TriggerClientEvent('chat:addMessage', source, { args = { 'garagediag', lines[i] } })
        end
    end
end)
