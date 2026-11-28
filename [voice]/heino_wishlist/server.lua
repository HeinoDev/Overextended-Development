local ready = false
local busy = {}
local shareReady = false
local phone = exports['sd-phone']

MySQL.ready(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS heino_wishlist_lists (
        id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        owner VARCHAR(80) NOT NULL,
        name VARCHAR(80) NOT NULL,
        occasion VARCHAR(40) NOT NULL,
        code VARCHAR(32) NOT NULL UNIQUE,
        INDEX (owner)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS heino_wishlist_members (
        list_id INT UNSIGNED NOT NULL,
        member VARCHAR(80) NOT NULL,
        PRIMARY KEY (list_id, member),
        FOREIGN KEY (list_id) REFERENCES heino_wishlist_lists(id) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS heino_wishlist_wishes (
        id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        list_id INT UNSIGNED NOT NULL,
        title VARCHAR(120) NOT NULL,
        price DECIMAL(12,2) NOT NULL DEFAULT 0,
        url VARCHAR(1000) NOT NULL DEFAULT '',
        image MEDIUMTEXT NOT NULL,
        note VARCHAR(500) NOT NULL DEFAULT '',
        reserved_by VARCHAR(80) NULL,
        FOREIGN KEY (list_id) REFERENCES heino_wishlist_lists(id) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS heino_wishlist_accounts (
        owner VARCHAR(80) PRIMARY KEY
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS heino_wishlist_profiles (
        owner VARCHAR(80) PRIMARY KEY, image MEDIUMTEXT NOT NULL
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS heino_wishlist_covers (
        list_id INT UNSIGNED PRIMARY KEY, image MEDIUMTEXT NOT NULL,
        FOREIGN KEY (list_id) REFERENCES heino_wishlist_lists(id) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    local imageType = MySQL.scalar.await([[SELECT DATA_TYPE FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'heino_wishlist_wishes' AND COLUMN_NAME = 'image']])
    if imageType ~= 'mediumtext' then
        MySQL.query.await('ALTER TABLE heino_wishlist_wishes MODIFY image MEDIUMTEXT NOT NULL')
    end
    ready = true
end)

local function text(value, max, optional)
    if type(value) ~= 'string' then return optional and '' or nil end
    value = value:match('^%s*(.-)%s*$')
    if #value > max or (not optional and value == '') then return nil end
    return value
end

local function url(value)
    value = text(value, 1000, true)
    if value and (value == '' or value:match('^https?://[^%s]+$')) then return value end
end

local function identity(src)
    local number = phone:getPhoneNumber(src)
    if number and number ~= '' then return tostring(number) end
    if GetResourceState('ox_core') == 'started' then
        local player = exports.ox_core:GetPlayer(src)
        if player and player.charId then return 'character:' .. tostring(player.charId) end
    end
end

local function image(value)
    if type(value) ~= 'string' then return value == nil and '' or nil end
    if #value <= 524288 and (value:match('^data:image/png;base64,[A-Za-z0-9+/=]+$')
        or value:match('^data:image/jpeg;base64,[A-Za-z0-9+/=]+$')
        or value:match('^data:image/webp;base64,[A-Za-z0-9+/=]+$')) then return value end
    return url(value)
end

local function request(src, data)
    if not ready then return { error = 'Appen starter. Prøv igen om lidt.' } end
    if type(data) ~= 'table' then return { error = 'Ugyldig forespørgsel.' } end
    local owner = identity(src)
    if not owner then return { error = 'Din karakter er ikke klar endnu. Åbn appen igen om lidt.' } end
    owner = tostring(owner)
    local action = data.action
    local firstName
    if GetResourceState('ox_core') == 'started' then
        local ok, name = pcall(function() return exports.ox_core:CallPlayer(src, 'get', 'firstName') end)
        if ok then firstName = text(name, 80) end
    end
    firstName = firstName or 'dig'
    local account = MySQL.scalar.await('SELECT 1 FROM heino_wishlist_accounts WHERE owner = ?', { owner })
    if not account then
        if action == 'createAccount' then
            MySQL.insert.await('INSERT IGNORE INTO heino_wishlist_accounts (owner) VALUES (?)', { owner })
        elseif action == 'load' then
            return { accountRequired = true, name = firstName }
        else
            return { error = 'Opret en konto for at bruge Ønskeskyen.' }
        end
    elseif action == 'createAccount' then
        action = 'load'
    end
    if action == 'createAccount' then action = 'load' end
    if (action == 'nearby' or action == 'share') and not shareReady then
        return { error = 'AirShare er ikke klar. Genstart sd-phone med den opdaterede integration.' }
    end
    if action == 'nearby' then return { targets = phone:getNearbyShareTargets(src) } end
    if action == 'saveProfile' then
        local picture = image(data.image)
        if not picture then return { error = 'Ugyldigt billede eller for stor fil.' } end
        MySQL.insert.await('INSERT INTO heino_wishlist_profiles (owner, image) VALUES (?, ?) ON DUPLICATE KEY UPDATE image = VALUES(image)', { owner, picture })
    elseif action == 'createList' then
        local name, occasion = text(data.name, 80), text(data.occasion, 40)
        if not name or not occasion then return { error = 'Udfyld navn og anledning.' } end
        local count = MySQL.scalar.await('SELECT COUNT(*) FROM heino_wishlist_lists WHERE owner = ?', { owner })
        if count >= 30 then return { error = 'Du kan højst have 30 lister.' } end
        MySQL.insert.await('INSERT INTO heino_wishlist_lists (owner, name, occasion, code) VALUES (?, ?, ?, REPLACE(UUID(), "-", ""))', { owner, name, occasion })
    elseif action == 'join' then
        local code = text(data.code, 32)
        local list = code and MySQL.single.await('SELECT id FROM heino_wishlist_lists WHERE code = ?', { code })
        if not list then return { error = 'Ingen liste fundet med denne kode.' } end
        MySQL.insert.await('INSERT IGNORE INTO heino_wishlist_members (list_id, member) VALUES (?, ?)', { list.id, owner })
    elseif action ~= 'load' then
        local id = tonumber(data.listId)
        local list = id and MySQL.single.await([[SELECT l.* FROM heino_wishlist_lists l WHERE l.id = ? AND
            (l.owner = ? OR EXISTS (SELECT 1 FROM heino_wishlist_members m WHERE m.list_id = l.id AND m.member = ?))]], { id, owner, owner })
        if not list then return { error = 'Du har ikke adgang til listen.' } end
        if action == 'share' then
            if list.owner ~= owner then return { error = 'Kun ejeren kan dele listen.' } end
            local ok, reason = phone:requestAirShare(src, data.target, 'wishlist', { listId = id, code = list.code }, { detail = list.name })
            return ok and { sent = true } or { error = reason and reason.message or 'Kunne ikke dele listen.' }
        elseif action == 'reserve' then
            if list.owner == owner then return { error = 'Du kan ikke reservere dine egne ønsker.' } end
            local changed = MySQL.update.await([[UPDATE heino_wishlist_wishes SET reserved_by = ? WHERE id = ? AND list_id = ? AND reserved_by IS NULL]], { owner, tonumber(data.wishId) or 0, id })
            if changed == 0 then return { error = 'Ønsket er allerede reserveret eller slettet.' } end
        elseif action == 'unreserve' then
            MySQL.update.await('UPDATE heino_wishlist_wishes SET reserved_by = NULL WHERE id = ? AND list_id = ? AND reserved_by = ?', { tonumber(data.wishId) or 0, id, owner })
        elseif action == 'leave' and list.owner ~= owner then
            MySQL.update.await('UPDATE heino_wishlist_wishes SET reserved_by = NULL WHERE list_id = ? AND reserved_by = ?', { id, owner })
            MySQL.update.await('DELETE FROM heino_wishlist_members WHERE list_id = ? AND member = ?', { id, owner })
        elseif list.owner ~= owner then
            return { error = 'Kun ejeren kan ændre listen.' }
        elseif action == 'saveCover' then
            local picture = image(data.image)
            if not picture then return { error = 'Ugyldigt billede eller for stor fil.' } end
            MySQL.insert.await('INSERT INTO heino_wishlist_covers (list_id, image) VALUES (?, ?) ON DUPLICATE KEY UPDATE image = VALUES(image)', { id, picture })
        elseif action == 'deleteList' then
            MySQL.update.await('DELETE FROM heino_wishlist_lists WHERE id = ?', { id })
        elseif action == 'renameList' then
            local name = text(data.name, 80)
            if not name then return { error = 'Udfyld listens navn.' } end
            MySQL.update.await('UPDATE heino_wishlist_lists SET name = ? WHERE id = ?', { name, id })
        elseif action == 'deleteWish' then
            MySQL.update.await('DELETE FROM heino_wishlist_wishes WHERE id = ? AND list_id = ?', { tonumber(data.wishId) or 0, id })
        elseif action == 'saveWish' then
            local title, note = text(data.title, 120), text(data.note, 500, true)
            local link, picture, price = url(data.url), image(data.image), tonumber(data.price)
            if not title or not note or not link or not picture or not price or price ~= price or price < 0 or price > 9999999999 then
                return { error = 'Kontrollér navn, pris og links (http/https).' }
            end
            if data.wishId then
                MySQL.update.await('UPDATE heino_wishlist_wishes SET title = ?, price = ?, url = ?, image = ?, note = ? WHERE id = ? AND list_id = ?', { title, price, link, picture, note, tonumber(data.wishId) or 0, id })
            else
                local count = MySQL.scalar.await('SELECT COUNT(*) FROM heino_wishlist_wishes WHERE list_id = ?', { id })
                if count >= 100 then return { error = 'Du kan højst have 100 ønsker på en liste.' } end
                MySQL.insert.await('INSERT INTO heino_wishlist_wishes (list_id, title, price, url, image, note) VALUES (?, ?, ?, ?, ?, ?)', { id, title, price, link, picture, note })
            end
        else
            return { error = 'Ukendt handling.' }
        end
    end
    local lists = MySQL.query.await([[SELECT l.id, l.name, l.occasion, l.owner = ? AS own,
        CASE WHEN l.owner = ? THEN l.code ELSE NULL END AS code
        FROM heino_wishlist_lists l WHERE l.owner = ? OR EXISTS
        (SELECT 1 FROM heino_wishlist_members m WHERE m.list_id = l.id AND m.member = ?) ORDER BY l.id DESC]], { owner, owner, owner, owner })
    for _, list in ipairs(lists) do
        list.image = MySQL.scalar.await('SELECT image FROM heino_wishlist_covers WHERE list_id = ?', { list.id })
        list.own = list.own == 1 or list.own == true
        list.wishes = MySQL.query.await([[SELECT id, title, price, url, image, note,
            CASE WHEN ? THEN 0 ELSE reserved_by IS NOT NULL END AS reserved,
            CASE WHEN ? THEN 0 ELSE reserved_by = ? END AS mine
            FROM heino_wishlist_wishes WHERE list_id = ? ORDER BY id DESC]], { list.own, list.own, owner, list.id })
    end
    return { lists = lists, name = firstName, profileImage = MySQL.scalar.await('SELECT image FROM heino_wishlist_profiles WHERE owner = ?', { owner }) }
end

lib.callback.register('heino_wishlist:request', function(src, data)
    if busy[src] then return { error = 'Vent et øjeblik og prøv igen.' } end
    busy[src] = true
    local ok, result = pcall(request, src, data)
    busy[src] = nil
    if not ok then
        print(('[heino_wishlist] %s'):format(result))
        return { error = 'Der opstod en serverfejl. Prøv igen.' }
    end
    return result
end)

local function deliverShare(src, payload)
    if not ready or type(payload) ~= 'table' then return false end
    local owner = identity(src)
    local list = MySQL.single.await('SELECT id, owner FROM heino_wishlist_lists WHERE id = ? AND code = ?', { payload.listId, payload.code })
    if not owner or not list or tostring(owner) == list.owner then return false end
    MySQL.insert.await('INSERT IGNORE INTO heino_wishlist_members (list_id, member) VALUES (?, ?)', { list.id, tostring(owner) })
    TriggerClientEvent('heino_wishlist:shared', src)
    return true
end

AddEventHandler('onResourceStart', function(resource)
    if resource == 'sd-phone' then shareReady = false end
end)

CreateThread(function()
    local warned = false
    while true do
        if GetResourceState('sd-phone') ~= 'started' then
            shareReady = false
        elseif not shareReady then
            local ok, registered = pcall(function()
                return phone:registerAirShareHandler('wishlist', deliverShare)
            end)
            shareReady = ok and registered == true
            if not shareReady and not warned then
                print('[heino_wishlist] AirShare afventer sd-phone. Genstart sd-phone med den opdaterede integration; lister kan stadig bruges.')
                warned = true
            elseif shareReady then
                warned = false
            end
        end
        Wait(5000)
    end
end)
