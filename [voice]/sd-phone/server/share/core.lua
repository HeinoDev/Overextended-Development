local config = require 'configs.config'
local player = require 'bridge.server.player'
local settings = require 'server.settings.store'
local contacts = require 'server.contacts.store'
local util = require 'server.util'

local core = {}

local openPhones = {}

function core.setOpen(src, open)
    if open then openPhones[src] = true else openPhones[src] = nil end
end

local requests  = {}
local handlers  = {}
local nextReqId = 1
local REQUEST_COOLDOWN = 2000
local MAX_PENDING = 5
local MAX_PAYLOAD_BYTES = 4 * 1024 * 1024

function core.registerHandler(kind, fn) handlers[kind] = fn end

local function kindLabel(kind)
    if kind == 'wishlist' then return 'wishlist' end
    if kind == 'voice' then return 'voice memo' end
    if kind == 'note'  then return 'note' end
    if kind == 'pin'   then return 'map pin' end
    if kind == 'music-track'    then return 'song' end
    if kind == 'music-playlist' then return 'playlist' end
    if kind == 'document' then return 'document' end
    if kind == 'photo'    then return 'photo' end
    if kind == 'signature-request' then return 'signature request' end
    if kind == 'id-card' then return 'ID card' end
    if kind == 'photogram-profile' then return 'Photogram profile' end
    return 'contact'
end

local function nameFor(viewerSrc, subjectSrc, viewerContacts)
    local mode = config.Share.DisplayName or 'card'
    if mode == 'character' then return player.getName(subjectSrc) end

    local subjectCid = player.getIdentifier(subjectSrc)
    local number = subjectCid and settings.getPhoneNumber(subjectCid)
    local numberDigits = number and util.digits(number) or ''

    if numberDigits ~= '' then
        if not viewerContacts then
            local viewerCid = player.getIdentifier(viewerSrc)
            viewerContacts = viewerCid and contacts.listContacts(viewerCid) or {}
        end
        for _, row in ipairs(viewerContacts) do
            if util.digits(row.phone) == numberDigits then return row.name end
        end
    end

    if mode ~= 'number' then
        local cardName = subjectCid and util.trim(settings.getCard(subjectCid).name or '') or ''
        if cardName ~= '' then return cardName end
    end
    if numberDigits ~= '' then return util.formatNumber(number) end
    return player.getName(subjectSrc)
end

local function pruneExpired(fromSrc, target)
    local now = os.time()
    local sent, inbound = 0, 0
    for id, req in pairs(requests) do
        if now > req.expires then
            requests[id] = nil
        else
            if req.fromSrc == fromSrc then sent = sent + 1 end
            if req.target == target then inbound = inbound + 1 end
        end
    end
    return sent, inbound
end

function core.request(src, target, kind, payload, opts)
    target = tonumber(target)
    if not target then return false, util.fail('share.invalidRecipient', 'Invalid recipient') end
    if target == src then return false, util.fail('share.invalidRecipient', 'Invalid recipient') end
    if not handlers[kind] then return false, util.fail('share.unknownShareType', 'Unknown share type') end
    if not core.canShareTo(src, target, opts and opts.pocketed == true) then
        return false, util.fail('share.recipientNoLongerNearby', 'Recipient is no longer nearby')
    end

    if not util.cooldown(player.getIdentifier(src), 'airshare', REQUEST_COOLDOWN) then
        return false, util.fail('share.slowDownMoment', 'Slow down a moment')
    end
    local sent, inbound = pruneExpired(src, target)
    if sent >= MAX_PENDING then return false, util.fail('share.tooManyPendingShares', 'Too many pending shares') end
    if inbound >= MAX_PENDING then
        return false, util.fail('share.recipientHasTooManyPending', 'Recipient has too many pending shares')
    end
    if not util.encodedSize(payload, MAX_PAYLOAD_BYTES) then
        return false, util.fail('share.tooLargeShare', 'That is too large to share')
    end

    local id = ('as%d'):format(nextReqId)
    nextReqId = nextReqId + 1
    requests[id] = { kind = kind, fromSrc = src, target = target, payload = payload, expires = os.time() + 60 }

    TriggerClientEvent('sd-phone:client:airshare:request', target, {
        id = id, kind = kind, fromName = nameFor(target, src),
        detail = opts and type(opts.detail) == 'string' and opts.detail:sub(1, 64) or nil,
    })
    return true
end

function core.respond(src, id, accept)
    local req = requests[id]
    if not req or req.target ~= src then return { success = false } end
    requests[id] = nil
    if os.time() > req.expires then return { success = false, messageKey = 'share.requestExpired', message = 'Request expired' } end

    local who, what = nameFor(req.fromSrc, src), kindLabel(req.kind)

    if not accept then
        TriggerClientEvent('sd-phone:client:notify', req.fromSrc, {
            app = 'phone', title = 'AirShare',
            bodyKey = 'share.declinedYourShare', body = ('%s declined your %s.'):format(who, what),
            bodyVars = { name = who, kind = what },
        })
        return { success = true }
    end

    local handler = handlers[req.kind]
    local delivered, reason
    if handler then delivered, reason = handler(src, req.payload) end

    if delivered == true then
        TriggerClientEvent('sd-phone:client:notify', req.fromSrc, {
            app = 'phone', title = 'AirShare',
            bodyKey = 'share.acceptedYourShare', body = ('%s accepted your %s.'):format(who, what),
            bodyVars = { name = who, kind = what },
        })
        return { success = true }
    end

    local recipientNotice = {
        app = 'phone', title = 'AirShare',
        bodyKey = 'share.couldNotSaveSharedItem', body = ('That %s could not be saved.'):format(what),
        bodyVars = { kind = what },
    }
    if reason then
        recipientNotice.body, recipientNotice.bodyKey, recipientNotice.bodyVars = reason, nil, nil
    end
    TriggerClientEvent('sd-phone:client:notify', src, recipientNotice)
    TriggerClientEvent('sd-phone:client:notify', req.fromSrc, {
        app = 'phone', title = 'AirShare',
        bodyKey = 'share.couldNotSaveYourShare', body = ('%s could not save your %s.'):format(who, what),
        bodyVars = { name = who, kind = what },
    })
    return { success = false, message = reason }
end

function core.clear(src)
    openPhones[src] = nil
    for id, req in pairs(requests) do
        if req.fromSrc == src or req.target == src then requests[id] = nil end
    end
end

local function coordsOf(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped)
end

function core.nearby(src)
    local origin = coordsOf(src)
    if not origin then return {} end

    local range = config.Share.Range
    local found = {}
    for tgt in pairs(openPhones) do
        if tgt ~= src then
            local c = coordsOf(tgt)
            if c then
                local dist = #(origin - c)
                if dist <= range then
                    found[#found + 1] = { id = tgt, dist = dist }
                end
            end
        end
    end

    table.sort(found, function(a, b) return a.dist < b.dist end)

    local viewerCid = player.getIdentifier(src)
    local viewerContacts = viewerCid and contacts.listContacts(viewerCid) or {}
    local out = {}
    for i = 1, math.min(#found, config.Share.MaxTargets) do
        local cid = player.getIdentifier(found[i].id)
        out[#out + 1] = {
            id     = found[i].id,
            name   = nameFor(src, found[i].id, viewerContacts),
            number = cid and settings.getPhoneNumber(cid) or nil,
        }
    end
    return out
end

function core.canShareTo(src, target, pocketed)
    if not openPhones[target] and not pocketed then return false end
    local o, c = coordsOf(src), coordsOf(target)
    if not o or not c then return false end
    return #(o - c) <= config.Share.Range
end

return core
