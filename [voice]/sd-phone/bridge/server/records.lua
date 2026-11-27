 
local framework = require 'bridge.shared.framework'

local garages = require 'bridge.server.garages'

local aicore = framework.aicore and require 'bridge.server.aicore' or nil

local records = {}

local PEOPLE
if framework.name == 'esx' then
    PEOPLE = { table = 'users',         idCol = 'identifier' }
elseif framework.name == 'ox' then
    PEOPLE = { table = 'characters',    idCol = 'charId' }
elseif framework.name == 'nd' then
    PEOPLE = { table = 'nd_characters', idCol = 'charid' }
else
    PEOPLE = { table = 'players',       idCol = 'citizenid' }
end

local VEHICLES
if framework.name == 'esx' then
    VEHICLES = { table = 'owned_vehicles',  idCol = 'owner' }
elseif framework.name == 'ox' then
    VEHICLES = { table = 'vehicles',        idCol = 'owner' }
elseif framework.name == 'nd' then
    VEHICLES = { table = 'nd_vehicles',     idCol = 'owner' }
else
    VEHICLES = { table = 'player_vehicles', idCol = 'citizenid' }
end

local MODEL_COLS = { 'model', 'vehicle_name', 'name', 'vehicle' }

local MIN_TERM <const> = 2

local columnCache = {}

local function columnsOf(tbl)
    local hit = columnCache[tbl]
    if hit then return hit end
    local out = {}
    local ok, rows = pcall(function()
        return MySQL.query.await([[
            SELECT COLUMN_NAME AS name FROM information_schema.columns
            WHERE table_schema = DATABASE() AND table_name = ?
        ]], { tbl })
    end)
    if ok and type(rows) == 'table' then
        for i = 1, #rows do out[rows[i].name] = true end
    end
    columnCache[tbl] = out
    return out
end

local function citizenOrder(tbl, recent, fallback)
    if columnsOf(tbl)[recent] then return ('`%s` DESC'):format(recent) end
    return ('`%s` ASC'):format(fallback)
end

local function modelColumn()
    local have = columnsOf(VEHICLES.table)
    for i = 1, #MODEL_COLS do
        if have[MODEL_COLS[i]] then return MODEL_COLS[i] end
    end
    return nil
end

local function str(v)
    if type(v) ~= 'string' then return v ~= nil and tostring(v) or '' end
    return (v:gsub('^%s+', ''):gsub('%s+$', ''))
end

local function decode(raw)
    if type(raw) == 'table' then return raw end
    if type(raw) ~= 'string' or raw == '' then return {} end
    local ok, out = pcall(json.decode, raw)
    return (ok and type(out) == 'table') and out or {}
end

local function licencesOf(meta)
    local licences = {}
    if type(meta.licences) == 'table' then
        for key, held in pairs(meta.licences) do
            if held == true and type(key) == 'string' then licences[#licences + 1] = key end
        end
    end
    if type(meta.licenses) == 'table' then
        for key, held in pairs(meta.licenses) do
            if held == true and type(key) == 'string' then licences[#licences + 1] = key end
        end
    end
    return licences
end

local function qbCitizen(row)
    local info = decode(row.charinfo)
    local meta = decode(row.metadata)
    local jb   = decode(row.job)

    local first = str(info.firstname)
    local last  = str(info.lastname)
    local name  = str((first .. ' ' .. last))

    local licences = licencesOf(meta)

    return {
        citizenid   = row.citizenid,
        name        = name ~= '' and name or row.citizenid,
        firstname   = first,
        lastname    = last,
        dob         = str(info.birthdate) ~= '' and str(info.birthdate) or str(info.dateofbirth),
        sex         = str(info.gender) ~= '' and str(info.gender) or str(info.sex),
        phone       = str(info.phone),
        nationality = str(info.nationality),
        job         = str(jb.name),
        jobGrade    = type(jb.grade) == 'table' and (tonumber(jb.grade.level) or 0) or (tonumber(jb.grade) or 0),
        licences    = licences,
        fingerprint = str(meta.fingerprint),
        bloodtype   = str(meta.bloodtype),
        callsign    = str(meta.callsign),
    }
end

local function esxLicences(identifier)
    if not next(columnsOf('user_licenses')) then return {} end
    local ok, rows = pcall(function()
        return MySQL.query.await('SELECT `type` FROM user_licenses WHERE owner = ?', { identifier })
    end)
    if not ok or type(rows) ~= 'table' then return {} end
    local seen, out = {}, {}
    for i = 1, #rows do
        local key = str(rows[i].type)
        if key:sub(1, 5) == 'drive' then key = 'driver' end
        if key ~= '' and not seen[key] then
            seen[key] = true
            out[#out + 1] = key
        end
    end
    return out
end

local function esxCitizen(row)
    local first = str(row.firstname)
    local last  = str(row.lastname)
    local name  = str(first .. ' ' .. last)
    local meta  = decode(row.metadata)

    return {
        citizenid   = row.identifier,
        name        = name ~= '' and name or row.identifier,
        firstname   = first,
        lastname    = last,
        dob         = str(row.dateofbirth),
        sex         = str(row.sex),
        phone       = str(row.phone_number),
        nationality = '',
        job         = str(row.job),
        jobGrade    = tonumber(row.job_grade) or 0,
        licences    = {},
        fingerprint = str(meta.fingerprint),
        bloodtype   = '',
        callsign    = '',
    }
end

local function ndCitizen(row)
    local cid   = tostring(row.charid)
    local first = str(row.firstname)
    local last  = str(row.lastname)
    local name  = str(first .. ' ' .. last)
    local meta  = decode(row.metadata)

    local activeJob, activeRank = '', 0
    for groupName, group in pairs(decode(row.groups)) do
        if type(groupName) == 'string' and type(group) == 'table' and group.isJob then
            activeJob, activeRank = groupName, tonumber(group.rank) or 0
            break
        end
    end

    return {
        citizenid   = cid,
        name        = name ~= '' and name or cid,
        firstname   = first,
        lastname    = last,
        dob         = str(row.dob),
        sex         = str(row.gender),
        phone       = str(row.phonenumber),
        nationality = '',
        job         = activeJob,
        jobGrade    = activeRank,
        licences    = {},
        fingerprint = str(meta.fingerprint),
        bloodtype   = str(meta.bloodtype),
        callsign    = str(meta.callsign),
    }
end

local function phoneNumbersOf(cids)
    local out = {}
    if #cids == 0 then return out end

    local marks = ('?,'):rep(#cids):sub(1, -2)
    local rows = MySQL.query.await(
        ("SELECT citizenid, phone_number FROM phone_settings WHERE device = 'phone' AND citizenid IN (%s)"):format(marks),
        cids) or {}
    for i = 1, #rows do out[rows[i].citizenid] = str(rows[i].phone_number) end
    return out
end

local function aiCitizen(character, phone)
    local info  = character.info
    local meta  = type(character.metadata) == 'table' and character.metadata or {}
    local first = str(info.firstname)
    local last  = str(info.lastname)
    local name  = str(first .. ' ' .. last)

    local job, grade = '', 0
    for _, held in ipairs(type(character.jobs) == 'table' and character.jobs or {}) do
        local g = tonumber(held.grade) or 0
        if job == '' or g > grade then job, grade = str(held.job), g end
    end

    return {
        citizenid   = info.citizenid,
        name        = name ~= '' and name or info.citizenid,
        firstname   = first,
        lastname    = last,
        dob         = str(info.birthdate),
        sex         = str(info.sex),
        phone       = str(phone),
        nationality = str(info.nationality),
        job         = job,
        jobGrade    = grade,
        licences    = licencesOf(meta),
        fingerprint = str(meta.fingerprint),
        bloodtype   = str(meta.bloodtype),
        callsign    = str(meta.callsign),
    }
end

local function aiCitizens(cids)
    local characters = aicore.characters(cids)
    local phones = phoneNumbersOf(cids)

    local out = {}
    for i = 1, #cids do
        local character = characters[cids[i]]
        if character then out[#out + 1] = aiCitizen(character, phones[cids[i]]) end
    end
    return out
end

local function aiLoadedCids()
    local loaded = {}
    local ok, sources = pcall(function() return exports['ai-core']:GetLoadedSources() end)
    for _, src in ipairs(ok and type(sources) == 'table' and sources or {}) do
        local info = exports['ai-core']:GetCharacter(src)
        if type(info) == 'table' and type(info.citizenid) == 'string' then
            loaded[#loaded + 1] = { cid = info.citizenid, name = str(str(info.firstname) .. ' ' .. str(info.lastname)):lower() }
        end
    end
    table.sort(loaded, function(a, b) return a.name < b.name end)

    local out = {}
    for i = 1, #loaded do out[i] = loaded[i].cid end
    return out
end

local function aiSearchCitizens(term, like, browse, limit, offset)
    local cids
    if browse then
        cids = aiLoadedCids()
    else
        local want, seen = offset + limit + 1, {}
        cids = {}
        local function add(cid)
            if type(cid) ~= 'string' or cid == '' or seen[cid] or #cids >= want then return end
            seen[cid] = true
            cids[#cids + 1] = cid
        end

        for _, c in ipairs((aicore.search(term, want))) do add(c.citizenid) end
        local rows = MySQL.query.await(
            "SELECT citizenid FROM phone_settings WHERE device = 'phone' AND phone_number LIKE ? LIMIT ?",
            { like, want }) or {}
        for i = 1, #rows do add(rows[i].citizenid) end
    end

    local page = {}
    for i = offset + 1, math.min(#cids, offset + limit) do page[#page + 1] = cids[i] end
    return aiCitizens(page), #cids
end

local OX_CITIZEN_COLS = 'charId, stateId, firstName, lastName, dateOfBirth, gender, phoneNumber'

local function oxCitizen(row)
    local cid = tostring(row.charId)
    local first, last = str(row.firstName), str(row.lastName)
    local name = str(first .. ' ' .. last)
    return { citizenid = cid, name = name ~= '' and name or cid, firstname = first, lastname = last,
        dob = str(row.dateOfBirth), sex = str(row.gender), phone = str(row.phoneNumber),
        nationality = '', job = '', jobGrade = 0, licences = {}, fingerprint = '', bloodtype = '', callsign = '' }
end

local QB_CITIZEN_COLS = 'citizenid, charinfo, metadata, job'
 
local ESX_CITIZEN_COLS = 'identifier, firstname, lastname, dateofbirth, sex, phone_number, job, job_grade'

local ND_CITIZEN_COLS = 'charid, firstname, lastname, dob, gender, phonenumber, `groups`, metadata'

function records.getCitizen(cid)
    if type(cid) ~= 'string' or cid == '' then return nil end

    if aicore then return aiCitizens({ cid })[1] end

    if framework.name == 'ox' then
        local row = MySQL.single.await(('SELECT %s FROM characters WHERE charId = ? AND deleted IS NULL LIMIT 1'):format(OX_CITIZEN_COLS), { cid })
        return row and oxCitizen(row) or nil
    end

    if framework.qb then
        local row = MySQL.single.await(
            ('SELECT %s FROM players WHERE citizenid = ? LIMIT 1'):format(QB_CITIZEN_COLS), { cid })
        return row and qbCitizen(row) or nil
    end

    if framework.name == 'nd' then
        local row = MySQL.single.await(
            ('SELECT %s FROM nd_characters WHERE charid = ? LIMIT 1'):format(ND_CITIZEN_COLS),
            { tonumber(cid) })
        return row and ndCitizen(row) or nil
    end

    local have = columnsOf('users')
    local cols = have.metadata and (ESX_CITIZEN_COLS .. ', metadata') or ESX_CITIZEN_COLS
    local row  = MySQL.single.await(
        ('SELECT %s FROM users WHERE identifier = ? LIMIT 1'):format(cols), { cid })
    if not row then return nil end
    local citizen = esxCitizen(row)
    citizen.licences = esxLicences(cid)
    return citizen
end

function records.namesFor(cids)
    local out = {}
    if type(cids) ~= 'table' or #cids == 0 then return out end
    if aicore then return aicore.names(cids) end

    local marks = {}
    for i = 1, #cids do marks[i] = '?' end
    local inClause = table.concat(marks, ',')

    if framework.name == 'ox' then
        local rows = MySQL.query.await(('SELECT charId, firstName, lastName FROM characters WHERE deleted IS NULL AND charId IN (%s)'):format(inClause), cids) or {}
        for _, row in ipairs(rows) do
            local cid = tostring(row.charId)
            local name = str(str(row.firstName) .. ' ' .. str(row.lastName))
            out[cid] = name ~= '' and name or cid
        end
        return out
    end

    if framework.qb then
        local rows = MySQL.query.await(
            ('SELECT citizenid, charinfo FROM players WHERE citizenid IN (%s)'):format(inClause), cids) or {}
        for i = 1, #rows do
            local info = decode(rows[i].charinfo)
            local name = str(str(info.firstname) .. ' ' .. str(info.lastname))
            out[rows[i].citizenid] = name ~= '' and name or rows[i].citizenid
        end
        return out
    end

    if framework.name == 'nd' then
        local ids = {}
        for i = 1, #cids do ids[i] = tonumber(cids[i]) end
        local rows = MySQL.query.await(
            ('SELECT charid, firstname, lastname FROM nd_characters WHERE charid IN (%s)'):format(inClause), ids) or {}
        for i = 1, #rows do
            local cid  = tostring(rows[i].charid)
            local name = str(str(rows[i].firstname) .. ' ' .. str(rows[i].lastname))
            out[cid] = name ~= '' and name or cid
        end
        return out
    end

    local rows = MySQL.query.await(
        ('SELECT identifier, firstname, lastname FROM users WHERE identifier IN (%s)'):format(inClause), cids) or {}
    for i = 1, #rows do
        local name = str(str(rows[i].firstname) .. ' ' .. str(rows[i].lastname))
        out[rows[i].identifier] = name ~= '' and name or rows[i].identifier
    end
    return out
end

function records.searchCitizens(term, page, pageSize)
    term = str(term)

    local limit  = math.max(1, math.floor(tonumber(pageSize) or 25))
    local offset = math.max(0, (math.max(1, math.floor(tonumber(page) or 1)) - 1) * limit)
    local like   = '%' .. term:gsub('([%%_\\])', '\\%1') .. '%'
    local browse = #term < MIN_TERM

    if aicore then return aiSearchCitizens(term, like, browse, limit, offset) end

    if framework.name == 'ox' then
        local where, args = 'WHERE deleted IS NULL', {}
        if not browse then
            where = where .. ' AND (charId LIKE ? OR stateId LIKE ? OR firstName LIKE ? OR lastName LIKE ? OR fullName LIKE ? OR phoneNumber LIKE ?)'
            args = { like, like, like, like, like, like }
        end
        local total = MySQL.scalar.await(('SELECT COUNT(*) FROM characters %s'):format(where), args)
        local rows = MySQL.query.await(('SELECT %s FROM characters %s ORDER BY lastPlayed DESC, charId ASC LIMIT %d OFFSET %d')
            :format(OX_CITIZEN_COLS, where, limit, offset), args) or {}
        local out = {}
        for i, row in ipairs(rows) do out[i] = oxCitizen(row) end
        return out, tonumber(total) or 0
    end

    if framework.qb then
        local where, args = '', {}
        if not browse then

            where = [[
                WHERE citizenid LIKE ?
                   OR JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.firstname')) COLLATE utf8mb4_general_ci LIKE ?
                   OR JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.lastname'))  COLLATE utf8mb4_general_ci LIKE ?
                   OR JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.phone'))     COLLATE utf8mb4_general_ci LIKE ?
            ]]
            args = { like, like, like, like }
        end
        local order = citizenOrder('players', 'last_updated', 'citizenid')
        local total = MySQL.scalar.await(('SELECT COUNT(*) FROM players %s'):format(where), args)
        local rows  = MySQL.query.await(
            ('SELECT %s FROM players %s ORDER BY %s LIMIT %d OFFSET %d')
                :format(QB_CITIZEN_COLS, where, order, limit, offset), args) or {}

        local out = {}
        for i = 1, #rows do out[i] = qbCitizen(rows[i]) end
        return out, tonumber(total) or 0
    end

    if framework.name == 'nd' then
        local where, args = '', {}
        if not browse then
            where = 'WHERE charid LIKE ? OR firstname LIKE ? OR lastname LIKE ? OR phonenumber LIKE ?'
            args  = { like, like, like, like }
        end
        local order = citizenOrder('nd_characters', 'charid', 'charid')
        local total = MySQL.scalar.await(
            ('SELECT COUNT(*) FROM nd_characters %s'):format(where), args)
        local rows  = MySQL.query.await(
            ('SELECT %s FROM nd_characters %s ORDER BY %s LIMIT %d OFFSET %d')
                :format(ND_CITIZEN_COLS, where, order, limit, offset), args) or {}

        local out = {}
        for i = 1, #rows do out[i] = ndCitizen(rows[i]) end
        return out, tonumber(total) or 0
    end

    local where, args = '', {}
    if not browse then
        where = 'WHERE identifier LIKE ? OR firstname LIKE ? OR lastname LIKE ? OR phone_number LIKE ?'
        args  = { like, like, like, like }
    end
    local have  = columnsOf('users')
    local cols  = have.metadata and (ESX_CITIZEN_COLS .. ', metadata') or ESX_CITIZEN_COLS
    local order = citizenOrder('users', 'last_seen', 'identifier')
    local total = MySQL.scalar.await(('SELECT COUNT(*) FROM users %s'):format(where), args)
    local rows  = MySQL.query.await(
        ('SELECT %s FROM users %s ORDER BY %s LIMIT %d OFFSET %d')
            :format(cols, where, order, limit, offset), args) or {}

    local out = {}
    for i = 1, #rows do out[i] = esxCitizen(rows[i]) end
    return out, tonumber(total) or 0
end

local function vehicleOf(row, modelCol)
    local props = decode(row.vehicle)
    if next(props) == nil then props = decode(row.properties) end
    local model = modelCol and str(row[modelCol]) or ''

    if model:sub(1, 1) == '{' then model = '' end
    if model == '' then model = str(props.model or props.modelName) end
    if model == '' then model = str(row.hash) end

    local garage, stored, impound = garages.locationOf(row)

    return {
        plate   = str(row.plate):upper(),
        model   = model,
        owner   = row[VEHICLES.idCol],
        garage  = garage,
        state   = stored and 1 or 0,
        impound = impound,
    }
end

local function aiVehicles(name, ...)
    local args = table.pack(...)
    local ok, res = pcall(function()
        return exports['ai-vehicles'][name](exports['ai-vehicles'], table.unpack(args, 1, args.n))
    end)
    return ok and res or nil
end

local function aiVehicle(v, ownerCid)
    local props = type(v.props) == 'table' and v.props or {}
    local model = str(v.model)
    if model == '' then model = str(props.model) end

    local owner = ownerCid
    if not owner and type(v.owner) == 'table' and v.owner.type == 'character' then
        owner = aicore.citizenId(v.owner.id)
    end

    local garage, stored, impound = garages.locationOf(v)
    return {
        plate   = str(v.plate):upper(),
        model   = model,
        owner   = owner,
        garage  = garage,
        state   = stored and 1 or 0,
        impound = impound,
    }
end

local function plateKey(plate)
    return (str(plate):upper():gsub('%s', ''))
end

local fleet = {}

local fleetSorted

local function fleetPut(plate)
    local key = plateKey(plate)
    if key == '' or fleet[key] then return end

    local v = aiVehicles('GetVehicle', plate)
    fleet[key] = { plate = plate, key = key, model = type(v) == 'table' and str(v.model):upper() or '' }
    fleetSorted = nil
end

local function fleetSeed()
    local rows = aiVehicles('GetPlateOwners') or {}
    for i, row in ipairs(rows) do
        if type(row) == 'table' then fleetPut(row[1]) end
        if i % 200 == 0 then Wait(0) end
    end
end

if aicore then
    CreateThread(function()
        if GetResourceState('ai-vehicles') == 'started' then fleetSeed() end
    end)

    AddEventHandler('ai-vehicles:owners', function(puts, removes)
        for _, row in ipairs(type(puts) == 'table' and puts or {}) do
            if type(row) == 'table' then fleetPut(row[1]) end
        end
        for _, plate in ipairs(type(removes) == 'table' and removes or {}) do
            fleet[plateKey(plate)] = nil
        end
        fleetSorted = nil
    end)

    AddEventHandler('onResourceStart', function(resource)
        if resource ~= 'ai-vehicles' then return end
        fleet, fleetSorted = {}, nil
        CreateThread(fleetSeed)
    end)

    AddEventHandler('onResourceStop', function(resource)
        if resource == 'ai-vehicles' then fleet, fleetSorted = {}, nil end
    end)
end

local function sortedFleet()
    if fleetSorted then return fleetSorted end

    fleetSorted = {}
    for _, entry in pairs(fleet) do fleetSorted[#fleetSorted + 1] = entry end
    table.sort(fleetSorted, function(a, b) return a.key < b.key end)
    return fleetSorted
end

local function aiSearchVehicles(term, browse, limit, offset)
    local needle = plateKey(term)
    local model  = str(term):upper()

    local hits, exact = {}, false
    for _, entry in ipairs(sortedFleet()) do
        local byPlate = entry.key:find(needle, 1, true) ~= nil
        local byModel = entry.model ~= '' and entry.model:find(model, 1, true) ~= nil
        if browse or byPlate or byModel then
            hits[#hits + 1] = { plate = entry.plate }
            if entry.key == needle then exact = true end
        end
    end

    if not browse and not exact then
        local v = aicore.awaitOn('ai-vehicles', 'FindVehicle', term, aicore.ANSWER, 'framework')
        if type(v) == 'table' then hits[#hits + 1] = { plate = str(v.plate), v = v } end
    end

    local out = {}
    for i = offset + 1, math.min(#hits, offset + limit) do
        local v = hits[i].v or aiVehicles('GetVehicle', hits[i].plate, 'framework')
        if type(v) == 'table' then out[#out + 1] = aiVehicle(v) end
    end
    return out, #hits
end

function records.vehicleByPlate(plate)
    plate = str(plate):upper()
    if plate == '' then return nil end

    if aicore then
        local v = aicore.awaitOn('ai-vehicles', 'FindVehicle', plate, aicore.ANSWER, 'framework')
        return type(v) == 'table' and aiVehicle(v) or nil
    end

    local row = MySQL.single.await(
        ('SELECT * FROM `%s` WHERE REPLACE(UPPER(plate), " ", "") = ? LIMIT 1'):format(VEHICLES.table),
        { (plate:gsub('%s', '')) })
    if not row then return nil end
    return vehicleOf(row, modelColumn())
end

function records.vehiclesByOwner(cid)
    if type(cid) ~= 'string' or cid == '' then return {} end

    if aicore then
        local owner = aicore.vehicleOwner(cid)
        local list = owner and aicore.awaitOn('ai-vehicles', 'GetVehiclesOf', owner, aicore.ANSWER, 'framework')
        local out = {}
        for _, v in ipairs(type(list) == 'table' and list or {}) do
            if type(v) == 'table' then out[#out + 1] = aiVehicle(v, cid) end
        end
        table.sort(out, function(a, b) return a.plate < b.plate end)
        while #out > 60 do out[#out] = nil end
        return out
    end

    local rows = MySQL.query.await(
        ('SELECT * FROM `%s` WHERE `%s` = ? ORDER BY plate ASC LIMIT 60'):format(VEHICLES.table, VEHICLES.idCol),
        { cid }) or {}

    local modelCol, out = modelColumn(), {}
    for i = 1, #rows do out[i] = vehicleOf(rows[i], modelCol) end
    return out
end

function records.searchVehicles(term, page, pageSize)
    term = str(term)

    local limit  = math.max(1, math.floor(tonumber(pageSize) or 25))
    local offset = math.max(0, (math.max(1, math.floor(tonumber(page) or 1)) - 1) * limit)
    local like   = '%' .. term:gsub('([%%_\\])', '\\%1') .. '%'

    if aicore then return aiSearchVehicles(term, #term < MIN_TERM, limit, offset) end

    local modelCol = modelColumn()
    local where, args = '', {}
    if #term >= MIN_TERM then
        if modelCol then
            where = ('WHERE plate LIKE ? OR `%s` LIKE ?'):format(modelCol)
            args  = { like, like }
        else
            where = 'WHERE plate LIKE ?'
            args  = { like }
        end
    end

    local total = MySQL.scalar.await(
        ('SELECT COUNT(*) FROM `%s` %s'):format(VEHICLES.table, where), args)
    local rows = MySQL.query.await(
        ('SELECT * FROM `%s` %s ORDER BY plate ASC LIMIT %d OFFSET %d')
            :format(VEHICLES.table, where, limit, offset), args) or {}

    local out = {}
    for i = 1, #rows do out[i] = vehicleOf(rows[i], modelCol) end
    return out, tonumber(total) or 0
end

return records
