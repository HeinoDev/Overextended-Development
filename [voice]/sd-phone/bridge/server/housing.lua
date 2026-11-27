 
local config = require 'configs.config'
 
local framework = require 'bridge.shared.framework'

local player = require 'bridge.server.player'
 
local aicore = framework.aicore and require 'bridge.server.aicore' or nil

local housing = {}

local H = config.Housing or { Enabled = false }

local function detectSystem()
    if H.System and H.System ~= 'auto' then return H.System end
    for _, name in ipairs(H.Resources or {}) do
        if GetResourceState(name) == 'started' then return name end
    end
    return nil
end

local ACTIVE = detectSystem()

AddEventHandler('onResourceStart', function(name)
    if ACTIVE or not lib.table.contains(H.Resources or {}, name) then return end

    SetTimeout(0, function() ACTIVE = detectSystem() end)
end)

local function dbQuery(sql, params)
    local ok, rows = pcall(function() return MySQL.query.await(sql, params) end)
    if ok and type(rows) == 'table' then return rows end
    return nil
end

local function decodeJson(raw)
    if type(raw) == 'table' then return raw end
    if type(raw) == 'string' and (lib.string.startsWith(raw, '{') or lib.string.startsWith(raw, '[')) then
        local ok, d = pcall(json.decode, raw)
        if ok and type(d) == 'table' then return d end
    end
    return nil
end

local function num(v) return tonumber(v) or 0 end
 
local function truthy(v) return v ~= nil and v ~= 0 and v ~= false and v ~= '0' end
 
local function s(v) return (type(v) == 'string' and v ~= '') and v or nil end

local function asXY(v)
    if type(v) == 'string' then v = decodeJson(v) end
    if type(v) ~= 'table' then return nil end
    local x = v.x or v[1]
    local y = v.y or v[2]
    if x and y then return { x = num(x), y = num(y) } end
    return nil
end

local function coordsFrom(row, ...)
    if type(row) ~= 'table' then return nil end
    for _, k in ipairs({ ... }) do
        local xy = asXY(row[k])
        if xy then return xy end
    end
    return nil
end

local function pid(id) return tonumber(id) or id end

local function offlineName(cid)
    if framework.name == 'ox' then
        local ok, names = pcall(require('bridge.server.records').namesFor, { tostring(cid) })
        return ok and names[tostring(cid)] or nil
    end
    if framework.name == 'esx' then
        local ok, rows = pcall(function()
            return MySQL.query.await(
                'SELECT firstname, lastname FROM users WHERE identifier = ? LIMIT 1', { cid }
            )
        end)
        if ok and rows and rows[1] then
            local r = rows[1]
            local first = s(r.firstname)
            local last  = s(r.lastname)
            if first or last then return (first or '') .. ' ' .. (last or '') end
        end
    elseif framework.name == 'nd' then
        local ok, rows = pcall(function()
            return MySQL.query.await(
                'SELECT firstname, lastname FROM nd_characters WHERE charid = ? LIMIT 1',
                { tonumber(cid) }
            )
        end)
        if ok and rows and rows[1] then
            local r = rows[1]
            local first = s(r.firstname)
            local last  = s(r.lastname)
            if first or last then return (first or '') .. ' ' .. (last or '') end
        end
    elseif aicore then
        return aicore.name(cid)
    else
        local ok, rows = pcall(function()
            return MySQL.query.await(
                'SELECT charinfo FROM players WHERE citizenid = ? LIMIT 1', { cid }
            )
        end)
        if ok and rows and rows[1] then
            local ci = decodeJson(rows[1].charinfo)
            if ci then
                local first = s(ci.firstname)
                local last  = s(ci.lastname)
                if first or last then return (first or '') .. ' ' .. (last or '') end
            end
        end
    end
    return nil
end

local function resolveCids(list)
    if type(list) ~= 'table' then return {} end
    local online = player.onlineCidMap()
    local out = {}
    for _, v in pairs(list) do
        local cid = type(v) == 'table' and (v.citizenid or v.identifier or v.cid or v.id) or v
        if cid ~= nil and cid ~= '' then
            cid = tostring(cid)
            local osrc = online[cid]
            local name
            if osrc then
                name = player.getName(osrc)
            elseif type(v) == 'table' and s(v.name) then
                name = s(v.name)
            else
                name = offlineName(cid) or 'Unknown Resident'
            end
            out[#out + 1] = { id = cid, name = name }
        end
    end
    return out
end

local function home(o)
    return {
        id      = tostring(o.id or o.address or ''),
        address = o.address or 'Property',
        type    = o.type or 'Property',
        area    = o.area or '',
        value   = num(o.value),
        status  = o.status == 'rented' and 'rented' or 'owned',
        coords  = o.coords or nil,
        locked  = o.locked,
    }
end

local function clientExec(src, action, ...)
    local args = { ... }
    local ok, res = pcall(function()
        return lib.callback.await('sd-phone:client:housing:exec', src, ACTIVE, action, table.unpack(args))
    end)
    if ok then return res end
    return nil
end

local ADAPTERS = {}

ADAPTERS['ps-housing'] = function(_source, id)
    local rows = dbQuery('SELECT * FROM `properties` WHERE `owner_citizenid` = ?', { id })
    if not rows then return {} end
    local out = {}
    for _, r in ipairs(rows) do
        local apt = s(r.apartment)
        out[#out + 1] = home{
            id      = r.property_id or r.id,
            address = s(r.street) or s(r.description),
            type    = apt and 'Apartment' or 'House',
            area    = s(r.region),
            value   = r.price,
            status  = 'owned',
            coords  = coordsFrom(r, 'door_data'),
        }
    end
    return out
end

local function qsHouseName(id)
    local rows = dbQuery('SELECT `house` FROM `player_houses` WHERE `id` = ? OR `house` = ? LIMIT 1', { id, id })
    return rows and rows[1] and s(rows[1].house)
end

local function qsHasKey(target, house)
    local ok, has = pcall(function() return exports['qs-housing']:CheckHasMetaKey(target, house) end)
    if not ok then return nil end
    return has == true
end

local function qsLockStates(source)
    local out = {}
    local ok, rows = pcall(function() return exports['qs-housing']:GetPlayerHouses(source) end)
    if not ok or type(rows) ~= 'table' then return out end
    for _, r in pairs(rows) do
        if type(r) == 'table' then
            local name = s(r.house) or s(r.name)
            if name and type(r.locked) == 'boolean' then out[name] = r.locked end
        end
    end
    return out
end

ADAPTERS['qs-housing'] = function(source, id)
    local rows = dbQuery([[
        SELECT ph.*, hl.label AS hl_label, hl.name AS hl_name, hl.price AS hl_price, hl.coords AS hl_coords
        FROM `player_houses` ph
        LEFT JOIN `houselocations` hl ON hl.name = ph.house
        WHERE ph.owner = ?
    ]], { id }) or dbQuery('SELECT * FROM `player_houses` WHERE `owner` = ?', { id })
    if not rows then return {} end
    local locks = qsLockStates(source)
    local out = {}
    for _, r in ipairs(rows) do
        out[#out + 1] = home{
            id      = r.id or r.house,
            address = s(r.hl_label) or s(r.hl_name) or s(r.house) or s(r.label),
            type    = 'Property',
            area    = s(r.zone) or s(r.region),
            value   = r.hl_price or r.price,
            status  = truthy(r.rented) and 'rented' or 'owned',
            coords  = coordsFrom(r, 'hl_coords', 'coords'),
            locked  = locks[s(r.house) or ''],
        }
    end
    return out
end

local function vmsHomeType(objectId)
    if not objectId then return 'House' end
    local ok, prop = pcall(function() return exports['vms_housing']:GetProperty(objectId) end)
    if not ok or type(prop) ~= 'table' then return 'House' end
    if prop.type == 'motel' then return 'Motel Room' end
    if prop.type then return 'Apartment' end
    return 'House'
end

ADAPTERS['vms_housing'] = function(_source, id)
    local rows = dbQuery('SELECT * FROM `houses` WHERE `owner` = ? OR `renter` = ?', { id, id })
                 or dbQuery('SELECT * FROM `houses` WHERE `owner` = ?', { id })
    if not rows then return {} end
    local out = {}
    for _, r in ipairs(rows) do
        local meta = decodeJson(r.metadata)
        local sale = decodeJson(r.sale)
        out[#out + 1] = home{
            id      = r.id,
            address = s(r.address) or s(r.name),
            type    = vmsHomeType(r.object_id),
            area    = s(r.region),
            value   = (sale and sale.price) or r.price or (meta and (meta.price or meta.value)),
            status  = (s(r.renter) == id) and 'rented' or 'owned',
            coords  = (meta and (asXY(meta.enter) or asXY(meta.menu) or asXY(meta.coords)))
                      or coordsFrom(r, 'enter', 'menu', 'coords'),
        }
    end
    return out
end

ADAPTERS['rtx_housing'] = function(source, id)
    local props
    local ok, res = pcall(function() return exports['rtx_housing']:GetPlayerOwnedProperties(source) end)
    if ok and type(res) == 'table' then props = res end
    if not props then props = dbQuery('SELECT * FROM `houses` WHERE `owneridentifier` = ?', { id }) end
    if not props then return {} end
    local out = {}
    for _, r in pairs(props) do
        local hid    = r.id or r.adress or r.address
        local enter  = r.enter
        local coords = (type(enter) == 'table' and (asXY(enter.coords) or asXY(enter))) or coordsFrom(r, 'coords')
        local locked
        local okl, lk = pcall(function() return exports['rtx_housing']:GetPropertyLockStatus(hid) end)
        if okl and type(lk) == 'boolean' then locked = lk end
        out[#out + 1] = home{
            id      = hid,
            address = s(r.adress) or s(r.address) or s(r.label),
            type    = s(r.housetype) or s(r.type) or 'House',
            area    = s(r.region) or s(r.area),
            value   = r.houseprice or r.price,
            status  = truthy(r.rented) and 'rented' or 'owned',
            coords  = coords,
            locked  = locked,
        }
    end
    return out
end

ADAPTERS['bcs_housing'] = function(_source, id)
    local props
    local ok, res = pcall(function() return exports.bcs_housing:GetOwnedHomes(id) end)
    if ok and type(res) == 'table' then props = res end
    if not props then return {} end
    local out = {}
    for _, h in pairs(props) do
        local hid = h.identifier or h.id
        local coords, locked
        local okh, full = pcall(function() return exports.bcs_housing:GetHome(hid) end)
        if okh and type(full) == 'table' and type(full.properties) == 'table' then
            coords = asXY(full.properties.entry)
                or (type(full.properties.data) == 'table' and type(full.properties.data.flat) == 'table' and asXY(full.properties.data.flat.coords))
        end
        local okl, lk = pcall(function() return exports.bcs_housing:isLocked(hid) end)
        if okl and type(lk) == 'boolean' then locked = lk end
        out[#out + 1] = home{
            id      = hid,
            address = s(h.name) or s(h.label),
            type    = s(h.type),
            area    = s(h.complex),
            value   = h.price,
            status  = (h.payment == 'Rent') and 'rented' or 'owned',
            coords  = coords,
            locked  = locked,
        }
    end
    return out
end

ADAPTERS['tk_housing'] = function(_source, id)
    local props
    local ok, res = pcall(function() return exports.tk_housing:getPropertiesByIdentifier(id) end)
    if ok and type(res) == 'table' then props = res end
    if not props then return {} end
    local out = {}
    for _, p in pairs(props) do
        out[#out + 1] = home{
            id      = p.id,
            address = s(p.address) or s(p.name),
            type    = s(p.type),
            value   = p.price,
            status  = (s(p.owner) == id) and 'owned' or 'rented',
        }
    end
    return out
end

ADAPTERS['RxHousing'] = function(_source, id)
    local props
    local ok, res = pcall(function() return exports['RxHousing']:GetOwnedProperties(id) end)
    if ok and type(res) == 'table' then props = res end
    if not props then return {} end
    local out = {}
    for _, p in pairs(props) do
        out[#out + 1] = home{
            id      = p.id or p.propertyId or p.label,
            address = s(p.label) or s(p.address) or s(p.name),
            type    = s(p.type) or s(p.propertyType),
            area    = s(p.region) or s(p.area),
            value   = p.price or p.value,
            status  = 'owned',
            coords  = coordsFrom(p, 'coords', 'enter', 'entrance', 'entryCoords', 'location'),
        }
    end
    return out
end

local loafExportWarned = false
 
local loafHasHouses

local function loafFromDb(id)
    local rows = dbQuery(
        'SELECT `id`, `propertyid`, `rent` FROM `loaf_properties` WHERE `owner` = ?', { id }
    )
    if not rows or #rows == 0 then return {} end

    local houses = {}
    local ids = {}
    for _, r in ipairs(rows) do
        if r.propertyid ~= nil then ids[#ids + 1] = r.propertyid end
    end
    if loafHasHouses == nil then
        local found = dbQuery([[
            SELECT 1 FROM information_schema.tables
            WHERE table_schema = DATABASE() AND table_name = 'loaf_houses' LIMIT 1
        ]], {})
        loafHasHouses = found ~= nil and found[1] ~= nil
    end
    if loafHasHouses and #ids > 0 then
        local defs = dbQuery('SELECT * FROM `loaf_houses` WHERE `id` IN (?)', { ids })
        for _, h in ipairs(defs or {}) do houses[tostring(h.id)] = h end
    end

    local out = {}
    for _, r in ipairs(rows) do
        local def = houses[tostring(r.propertyid)] or {}
        local rent = s(r.rent)
        out[#out + 1] = home{
            id      = r.id or r.propertyid,
            address = s(r.id) or s(def.label) or s(def.name),
            type    = s(def.type),
            area    = s(def.zone) or s(def.region),
            value   = def.price or def.value,
            status  = (rent and rent ~= '0') and 'rented' or 'owned',
            coords  = coordsFrom(def, 'entrance', 'coords', 'location', 'enter'),
        }
    end
    return out
end

ADAPTERS['loaf_housing'] = function(source, id)
    local props
    local ok, res = pcall(function() return exports['loaf_housing']:GetPlayerHouses(source) end)
    if ok and type(res) == 'table' then props = res end
    if not props or next(props) == nil then
        local ok2, res2 = pcall(function() return exports['loaf_housing']:GetPlayerHouses(id) end)
        if ok2 and type(res2) == 'table' then props = res2 end
    end
    if not props or next(props) == nil then
        if not ok and not loafExportWarned then
            loafExportWarned = true
            print('^3[sd-phone:housing]^0 loaf_housing has no GetPlayerHouses export, reading `loaf_properties` instead')
        end
        return loafFromDb(id)
    end
    local out = {}
    for _, p in pairs(props) do
        out[#out + 1] = home{
            id      = p.id or p.identifier or p.label,
            address = s(p.label) or s(p.name) or s(p.address),
            type    = s(p.type),
            area    = s(p.zone) or s(p.region),
            value   = p.price or p.value,
            status  = 'owned',
            coords  = coordsFrom(p, 'entrance', 'coords', 'location', 'enter'),
        }
    end
    return out
end

ADAPTERS['origen_housing'] = function(source, id)
    local props
    for _, attempt in ipairs({
        function() return exports['origen_housing']:GetPlayerProperties(source) end,
        function() return exports['origen_housing']:GetOwnedProperties(id) end,
    }) do
        local ok, res = pcall(attempt)
        if ok and type(res) == 'table' then props = res; break end
    end
    if not props then return {} end
    local out = {}
    for _, p in pairs(props) do
        out[#out + 1] = home{
            id      = p.id or p.identifier or p.label,
            address = s(p.label) or s(p.name) or s(p.address) or s(p.street),
            type    = s(p.type) or s(p.propertyType),
            area    = s(p.region) or s(p.area) or s(p.zone),
            value   = p.price or p.value,
            status  = 'owned',
            coords  = coordsFrom(p, 'entryCoords', 'location', 'coords', 'enter'),
        }
    end
    return out
end

ADAPTERS['LNS_Housing'] = function(source, id)
    local ok, props = pcall(function() return exports.LNS_Housing:GetProperties() end)
    if not ok or type(props) ~= 'table' then return {} end
    local out = {}
    for _, p in pairs(props) do
        local isOwner = (p.owner == id)
        local isKeyholder = false
        if not isOwner and p.permissions and type(p.permissions.entry) == 'table' then
            isKeyholder = lib.table.contains(p.permissions.entry, id)
        end
        if isOwner or isKeyholder then
            local coords = nil
            if p.metadata and p.metadata.entrance then
                coords = asXY(p.metadata.entrance)
            end
            if not coords then
                local doorId = p.door_id
                if (not doorId or doorId == 0) and p.doors and #p.doors > 0 then
                    doorId = p.doors[1]
                end
                if doorId and doorId ~= 0 then
                    local okD, door = pcall(function() return exports.ox_doorlock:getDoor(doorId) end)
                    if okD and door and door.coords then
                        coords = asXY(door.coords)
                    end
                end
            end
            if not coords and p.zone_data and p.zone_data.points and #p.zone_data.points > 0 then
                local sumX, sumY, sumZ, count = 0, 0, 0, #p.zone_data.points
                for _, pt in ipairs(p.zone_data.points) do
                    sumX = sumX + pt.x; sumY = sumY + pt.y; sumZ = sumZ + (pt.z or 0)
                end
                coords = asXY({ x = sumX / count, y = sumY / count, z = sumZ / count })
            end
            local area = ''
            if coords then
                local zone = clientExec(source, 'zone', coords)
                if type(zone) == 'string' then area = zone end
            end
            out[#out + 1] = home{
                id      = p.id,
                address = s(p.label),
                type    = 'House',
                area    = area,
                value   = p.price,
                status  = isOwner and ((p.sale_type == 'rent') and 'rented' or 'owned') or 'rented',
                coords  = coords,
                locked  = (p.metadata ~= nil) and (p.metadata.locked == true) or nil,
            }
        end
    end
    return out
end

ADAPTERS['nolag_properties'] = function(source, id)
    local props
    local ok, res = pcall(function() return exports.nolag_properties:GetAllProperties(id, 'user', true) end)
    if ok and type(res) == 'table' then props = res end
    if not props then return {} end
    local out = {}
    for _, p in pairs(props) do
        local coords = asXY(p.coords)
        local area = ''
        if coords then
            local zone = clientExec(source, 'zone', coords)
            if type(zone) == 'string' then area = zone end
        end
        out[#out + 1] = home{
            id      = p.id,
            address = s(p.label),
            type    = s(p.type),
            area    = area,
            value   = p.price,
            status  = 'owned',
            coords  = coords,
            locked  = p.doorLocked,
        }
    end
    return out
end

ADAPTERS['kartik-properties'] = function(source, id)
    local ok, raw = pcall(function() return exports['kartik-properties']:GetPlayerHousingData(id) end)
    if not ok or type(raw) ~= 'table' then return {} end
    local out = {}
    for _, p in ipairs(raw) do
        local coords = asXY(p.coords)
        local isOwner = (tostring(p.owner) == tostring(id))
        out[#out + 1] = home{
            id      = p.houseId,
            address = s(p.label),
            type    = isOwner and 'House' or 'Leased',
            area    = '',
            value   = 0,
            status  = isOwner and 'owned' or 'rented',
            coords  = coords,
            locked  = p.locked,
        }
    end
    return out
end

ADAPTERS['qbx_properties'] = function(source, id)
    local rows = dbQuery(
        'SELECT `id`, `property_name`, `coords`, `price`, `interior`, `rent_interval` FROM `properties` WHERE `owner` = ?',
        { id }
    )
    if not rows then return {} end

    local out = {}
    for _, r in ipairs(rows) do
        local coords = coordsFrom(r, 'coords')
        local zone = coords and clientExec(source, 'zone', coords)
        local interior = tostring(r.interior or ''):lower()
        local isApartment = interior:find('apt', 1, true) or interior:find('apart', 1, true)
        out[#out + 1] = home{
            id      = r.id,
            address = s(r.property_name),
            type    = isApartment and 'Apartment' or 'House',
            area    = type(zone) == 'string' and zone or '',
            value   = r.price,
            status  = r.rent_interval and 'rented' or 'owned',
            coords  = coords,
        }
    end
    return out
end

local function aiPropertyDefs()
    local raw = LoadResourceFile('ai-properties', 'data/properties.json')
    local ok, data = pcall(json.decode, raw or '')
    if not ok or type(data) ~= 'table' then return {} end
    data['$schema'] = nil
    return data
end

ADAPTERS['ai-properties'] = function(source, id)
    local charId = aicore and aicore.charId(id)
    if not charId then return {} end

    local rows = dbQuery('SELECT `property`, `price` FROM `ai_properties_owned` WHERE `char_id` = ?', { charId })
    if not rows then return {} end

    local defs = aiPropertyDefs()
    local out = {}
    for _, r in ipairs(rows) do
        local def = type(defs[r.property]) == 'table' and defs[r.property] or {}
        local coords = coordsFrom(def, 'door')
        local zone = coords and clientExec(source, 'zone', coords)
        local apartment = tostring(r.property):lower():find('apart', 1, true)
        out[#out + 1] = home{
            id      = r.property,
            address = s(def.label) or tostring(r.property),
            type    = apartment and 'Apartment' or 'House',
            area    = type(zone) == 'string' and zone or '',
            value   = r.price or def.price,
            coords  = coords,
        }
    end
    return out
end

local CAPS = {
    ['bcs_housing']    = { lock = true,  keyList = true,  keyManage = true  },
    ['ps-housing']     = { lock = false, keyList = true,  keyManage = true  },
    ['rtx_housing']    = { lock = true,  keyList = false, keyManage = false },
    ['tk_housing']     = { lock = false, keyList = false, keyManage = false },
    ['origen_housing'] = { lock = true,  keyList = false, keyManage = true  },
    ['RxHousing']      = { lock = false, keyList = true,  keyManage = true  },
    ['qs-housing']     = { lock = false, keyList = true,  keyManage = true  },
    ['vms_housing']    = { lock = false, keyList = false, keyManage = true  },
    ['loaf_housing']   = { lock = false, keyList = false, keyManage = false },
    ['LNS_Housing']    = { lock = true,  keyList = true,  keyManage = true  },
    ['nolag_properties'] = { lock = true,  keyList = true,  keyManage = true  },
    ['kartik-properties'] = { lock = true,  keyList = true,  keyManage = true  },
    ['qbx_properties'] = { lock = false, keyList = true,  keyManage = false },
    ['ai-properties']  = { lock = false, keyList = true,  keyManage = false },
}

local function caps() return CAPS[ACTIVE or ''] or { lock = false, keyList = false, keyManage = false } end

local function bcsDefaultKey(id)
    local ok, keys = pcall(function() return exports.bcs_housing:GetKeyList(id) end)
    if ok and type(keys) == 'table' then
        for _, k in pairs(keys) do
            if type(k) == 'table' then return k.name or k.key or k.label or 'Resident' end
            if type(k) == 'string' then return k end
        end
    end
    return 'Resident'
end

local function refreshHomes(src, holderId)
    TriggerClientEvent('sd-phone:client:homes:refresh', src)
    if holderId == nil then return end
    local targetSrc = tonumber(holderId)
    if not targetSrc or targetSrc < 1 or targetSrc % 1 ~= 0 then
        targetSrc = player.getSourceByIdentifier(tostring(holderId))
    end
    if targetSrc then
        TriggerClientEvent('sd-phone:client:homes:refresh', targetSrc)
    end
end

function housing.activeSystem() return ACTIVE end

function housing.capabilities()
    local c = caps()
    return { lock = c.lock, keyList = c.keyList, keyManage = c.keyManage }
end

function housing.list(source)
    if not H.Enabled then return {} end
    local id = player.getRealIdentifier(source)
    if not id then return {} end

    local adapter = ADAPTERS[ACTIVE or '']
    if not adapter then return {} end

    local ok, list = pcall(adapter, source, id)
    if not ok or type(list) ~= 'table' then
        print(('^1[sd-phone:housing]^0 adapter failed for `%s` — check the housing system / its exports'):format(ACTIVE or '?'))
        return {}
    end
    return list
end

local function ownsProperty(src, id)
    if id == nil then return false end
    local key = tostring(id)
    for _, h in ipairs(housing.list(src)) do
        if h.id == key then return true end
    end
    return false
end

function housing.lock(src, id, want)
    if not caps().lock or not ownsProperty(src, id) then return nil end
    want = want and true or false
    local p = pid(id)
    if ACTIVE == 'rtx_housing' then
        pcall(function() exports['rtx_housing']:SetPropertyLockStatus(p, want) end)
        refreshHomes(src)
        return want
    elseif ACTIVE == 'bcs_housing' then
        local ok, cur = pcall(function() return exports.bcs_housing:isLocked(p) end)
        if (ok and type(cur) == 'boolean' and cur ~= want) or not ok then
            pcall(function() exports.bcs_housing:LockHome(p) end)
        end
        refreshHomes(src)
        return want
    elseif ACTIVE == 'origen_housing' then
        local r = clientExec(src, 'lock', p, want)
        if r == nil then return nil end
        refreshHomes(src)
        return r and true or false
    elseif ACTIVE == 'LNS_Housing' then
        local okPerm, allowed = pcall(function()
            return exports.LNS_Housing:CheckPermission(src, 'house', p, 'manage')
        end)
        if not okPerm or not allowed then return nil end
        local okProp, prop = pcall(function() return exports.LNS_Housing:GetProperty(p) end)
        local cur = okProp and type(prop) == 'table' and prop.metadata and prop.metadata.locked
        if cur ~= want then
            local okT, newState = pcall(function() return exports.LNS_Housing:ToggleLock(p) end)
            if okT and type(newState) == 'boolean' then
                refreshHomes(src)
                return newState
            end
        end
        refreshHomes(src)
        return want
    elseif ACTIVE == 'nolag_properties' then
        local okT, res = pcall(function() return exports.nolag_properties:ToggleDoorlock(src, p, want) end)
        if okT and res then
            refreshHomes(src)
            return want
        end
    elseif ACTIVE == 'kartik-properties' then
        local ok = pcall(function() exports['kartik-properties']:SetPropertyLocked(p, want) end)
        if ok then
            refreshHomes(src)
            return want
        end
    end
    return nil
end

function housing.keyHolders(src, id)
    if not caps().keyList then return {} end
    local p = pid(id)
    if ACTIVE == 'bcs_housing' then
        if not ownsProperty(src, id) then return {} end
        local ok, list = pcall(function() return exports.bcs_housing:GetKeyHolders(p) end)
        if not ok or type(list) ~= 'table' then return {} end
        local out = {}
        for _, k in pairs(list) do
            out[#out + 1] = { id = tostring(k.identifier or k.id or ''), name = s(k.name) or 'Resident' }
        end
        return out
    elseif ACTIVE == 'RxHousing' then
        if not ownsProperty(src, id) then return {} end
        local ok, list = pcall(function() return exports['RxHousing']:GetPropertyKeyholders(p) end)
        return ok and resolveCids(list) or {}
    elseif ACTIVE == 'qs-housing' then
        if not ownsProperty(src, id) then return {} end
        local rows = dbQuery('SELECT `keyholders` FROM `player_houses` WHERE `id` = ? OR `house` = ?', { id, id })
        local raw  = rows and rows[1] and rows[1].keyholders
        return resolveCids(decodeJson(raw))
    elseif ACTIVE == 'ps-housing' then
        if not ownsProperty(src, id) then return {} end
        local r = clientExec(src, 'keyHolders', p)
        return type(r) == 'table' and r or {}
    elseif ACTIVE == 'LNS_Housing' then
        local okProp, prop = pcall(function() return exports.LNS_Housing:GetProperty(p) end)
        if not okProp or type(prop) ~= 'table' then return {} end

        local callerCid = player.getRealIdentifier(src)
        if not callerCid then return {} end

        local isOwner  = (prop.owner == callerCid)
        local isHolder = false
        if not isOwner and prop.permissions and type(prop.permissions.entry) == 'table' then
            isHolder = lib.table.contains(prop.permissions.entry, callerCid)
        end
        if not isOwner and not isHolder then return {} end

        local out = {}
        if prop.owner and prop.owner ~= '' then
            local ownerOnline = player.onlineCidMap()[prop.owner]
            local ownerName
            if ownerOnline then
                ownerName = player.getName(ownerOnline)
            else
                ownerName = offlineName(prop.owner) or 'Unknown Resident'
            end
            out[#out + 1] = { id = prop.owner, name = ownerName }
        end
        local entry = prop.permissions and prop.permissions.entry
        if type(entry) == 'table' then
            for _, cid in ipairs(entry) do
                if cid ~= prop.owner then
                    local online = player.onlineCidMap()[cid]
                    local name
                    if online then
                        name = player.getName(online)
                    else
                        name = offlineName(cid) or 'Unknown Resident'
                    end
                    out[#out + 1] = { id = cid, name = name }
                end
            end
        end
        return out
    elseif ACTIVE == 'nolag_properties' then
        if not ownsProperty(src, id) then return {} end
        local okH, holders = pcall(function() return exports.nolag_properties:GetKeyHolders(p) end)
        if not okH or type(holders) ~= 'table' then return {} end
        local cids = {}
        for cid, _ in pairs(holders) do
            cids[#cids + 1] = cid
        end
        return resolveCids(cids)
    elseif ACTIVE == 'kartik-properties' then
        if not ownsProperty(src, id) then return {} end
        local ok, house = pcall(function() return exports['kartik-properties']:GetPropertyHousingData(p) end)
        if not ok or type(house) ~= 'table' or not house.keyholders then return {} end
        local out = {}
        for _, kh in ipairs(house.keyholders) do
            if not kh.isowner then
                out[#out + 1] = { id = tostring(kh.identifier), name = kh.name or 'Resident' }
            end
        end
        return out
    elseif ACTIVE == 'qbx_properties' then
        if not ownsProperty(src, id) then return {} end
        local rows = dbQuery('SELECT `keyholders` FROM `properties` WHERE `id` = ?', { p })
        return resolveCids(decodeJson(rows and rows[1] and rows[1].keyholders))
    elseif ACTIVE == 'ai-properties' then
        if not ownsProperty(src, id) then return {} end
        local holders = {}
        for _, r in ipairs(dbQuery('SELECT `char_id`, `name` FROM `ai_properties_keys` WHERE `property` = ?', { tostring(id) }) or {}) do
            local cid = aicore and aicore.citizenId(r.char_id)
            if cid then holders[#holders + 1] = { citizenid = cid, name = r.name } end
        end
        return resolveCids(holders)
    end
    return {}
end

function housing.giveKey(src, id, targetSrc)
    if not caps().keyManage or not ownsProperty(src, id) then return false end
    targetSrc = tonumber(targetSrc)
    if not targetSrc or targetSrc < 1 or targetSrc % 1 ~= 0 then return false end
    local p = pid(id)
    if ACTIVE == 'bcs_housing' then
        local ok = pcall(function() exports.bcs_housing:AddKeyHolder(p, targetSrc, bcsDefaultKey(p)) end)
        if ok then refreshHomes(src, targetSrc) end
        return ok
    elseif ACTIVE == 'RxHousing' then
        local cid = player.getRealIdentifier(targetSrc)
        if not cid then return false end
        local ok, res = pcall(function() return exports['RxHousing']:AddKeyholder(p, cid) end)
        if ok and res ~= false then refreshHomes(src, targetSrc) end
        return ok and res ~= false
    elseif ACTIVE == 'ps-housing' or ACTIVE == 'origen_housing' or ACTIVE == 'vms_housing' then
        local res = clientExec(src, 'give', p, targetSrc)
        if res then refreshHomes(src, targetSrc) end
        return res and true or false
    elseif ACTIVE == 'qs-housing' then
        local house = qsHouseName(p)
        if not house then return false end

        local gave = pcall(function() exports['qs-housing']:GiveMetaKey(targetSrc, house, house) end)
        local has  = qsHasKey(targetSrc, house)
        if has ~= true and (has == false or not gave) then

            gave = clientExec(src, 'give', house, targetSrc) and true or false
            has  = qsHasKey(targetSrc, house)
        end
         
        if has == true or (has == nil and gave) then
            refreshHomes(src, targetSrc)
            return true
        end
        return false
    elseif ACTIVE == 'LNS_Housing' then
        local okPerm, allowed = pcall(function()
            return exports.LNS_Housing:CheckPermission(src, 'house', p, 'manage')
        end)
        if not okPerm or not allowed then return false end
         
        local ok, res = pcall(function() return exports.LNS_Housing:GiveKey(p, targetSrc) end)
        if ok and res ~= false then
            refreshHomes(src, targetSrc)
            return true
        end
    elseif ACTIVE == 'nolag_properties' then
        local cid = player.getRealIdentifier(targetSrc)
        if not cid then return false end
        local ok, res = pcall(function() return exports.nolag_properties:AddKey(src, p, cid) end)
        if ok and res then
            refreshHomes(src, targetSrc)
            return true
        end
    elseif ACTIVE == 'kartik-properties' then
        local cid = player.getRealIdentifier(targetSrc)
        local ownerCid = player.getRealIdentifier(src)
        if not cid then return false end
        local ok, res = pcall(function() return exports['kartik-properties']:GrantHousingKey(p, cid, ownerCid) end)
        if ok and res and res.success then
            refreshHomes(src, targetSrc)
            return true
        end
        return false
    end
    return false
end

function housing.removeKey(src, id, holderId)
    if not caps().keyManage or not ownsProperty(src, id) then return false end
    if (type(holderId) ~= 'string' and type(holderId) ~= 'number') or holderId == '' then return false end
    local p = pid(id)
    if ACTIVE == 'bcs_housing' then
        local ok = pcall(function() exports.bcs_housing:RemoveKeyHolder(p, holderId) end)
        if ok then refreshHomes(src, holderId) end
        return ok
    elseif ACTIVE == 'RxHousing' then
        local ok = pcall(function() exports['RxHousing']:RemoveKeyholder(p, holderId) end)
        if ok then refreshHomes(src, holderId) end
        return ok
    elseif ACTIVE == 'ps-housing' or ACTIVE == 'origen_housing' or ACTIVE == 'vms_housing' then
        local res = clientExec(src, 'remove', p, holderId) and true or false
        if res then refreshHomes(src, holderId) end
        return res
    elseif ACTIVE == 'qs-housing' then
        local house = qsHouseName(p)
        if not house then return false end

        local holderSrc = tonumber(holderId)
        if not holderSrc or holderSrc < 1 or holderSrc % 1 ~= 0 then
            holderSrc = player.getSourceByIdentifier(tostring(holderId))
        end
        if not holderSrc then return false end
        local ok = pcall(function() exports['qs-housing']:RemoveMetaKey(holderSrc, house) end)
        if not ok then return false end
        if qsHasKey(holderSrc, house) == true then return false end
        refreshHomes(src, holderId)
        return true
    elseif ACTIVE == 'LNS_Housing' then
        local okPerm, allowed = pcall(function()
            return exports.LNS_Housing:CheckPermission(src, 'house', p, 'manage')
        end)
        if not okPerm or not allowed then return false end

        local holderSrc = tonumber(holderId)
        if not holderSrc or holderSrc < 1 or holderSrc % 1 ~= 0 then
            holderSrc = player.getSourceByIdentifier(tostring(holderId))
        end
        if not holderSrc then return false end
        local ok, res = pcall(function() return exports.LNS_Housing:RemoveKey(p, holderSrc) end)
        if ok and res ~= false then
            refreshHomes(src, holderId)
            return true
        end
    elseif ACTIVE == 'nolag_properties' then
        local ok, res = pcall(function() return exports.nolag_properties:RemoveKey(src, p, tostring(holderId)) end)
        if ok and res then
            refreshHomes(src, holderId)
            return true
        end
    elseif ACTIVE == 'kartik-properties' then
        local ownerCid = player.getRealIdentifier(src)
        local ok, res = pcall(function() return exports['kartik-properties']:RevokeHousingKey(p, tostring(holderId), ownerCid) end)
        if ok and res and res.success then
            refreshHomes(src, holderId)
            return true
        end
        return false
    end
    return false
end

return housing