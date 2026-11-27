 
local player = require 'bridge.server.player'

local settings = require 'server.settings.store'
 
local config = require 'configs.config'

local callring = require 'shared.callring'

local statebags = {}

local disabled = {}

local published = {}

local function put(source, key, value)
    if not source or not GetPlayerName(source) then return end
    local mine = published[source]
    if mine and mine[key] == value and value ~= nil then return end
    local ok = pcall(function() Player(source).state:set(key, value, true) end)
    if not ok then return end
    if not mine then mine = {}; published[source] = mine end
    mine[key] = value
end

function statebags.setOpen(source, open)
    put(source, 'phoneOpen', open == true)
end

function statebags.setSoftOpen(source, soft)
    put(source, 'softOpen', soft == true)
end

function statebags.setBattery(source, level)
    local n = tonumber(level)
    if not n or n ~= n or n == math.huge or n == -math.huge then return end
    put(source, 'batteryLevel', math.max(0, math.min(100, math.floor(n))))
end

function statebags.syncAirplane(source)
    local cid = player.getIdentifier(source)
    put(source, 'airplaneMode', cid ~= nil and settings.isAirplane(cid) == true)
end

function statebags.setDisabled(source, off)
    local value = off == true
    disabled[source] = value or nil
    TriggerClientEvent('sd-phone:client:setDisabled', source, value)
    put(source, 'phoneDisabled', value)
end

function statebags.isDisabled(source)
    return disabled[source] == true
end

local function putCall(source, call)
    put(source, 'inCall', call ~= nil)
    put(source, 'callId', call and call.channel or nil)
    put(source, 'callStatus', call and { callId = call.channel, status = call.status } or nil)
end

local rung = {}

local function partySources(call)
    local out, seen = {}, {}

    local function add(party)
        local src = party and tonumber(party.source or party.src)
        if not src or seen[src] then return end
        seen[src] = true
        out[#out + 1] = src
    end

    local function addAll(list)
        if type(list) ~= 'table' then return end
        for _, party in ipairs(list) do add(party) end
    end

    add(call.caller)
    add(call.callee)
    addAll(call.merged)
    addAll(call.targets)
    return out, seen
end

local function applyCall(call, status)
    if type(call) ~= 'table' then return end

    local sources, seen = partySources(call)
    for _, src in ipairs(sources) do
        putCall(src, status and { channel = call.channel, status = status } or nil)
    end

    if status ~= 'ringing' or call.channel == nil then return end
    local set = rung[call.channel] or {}
    for src in pairs(seen) do set[src] = true end
    rung[call.channel] = set
end

local function releaseUnlisted(call)
    if type(call) ~= 'table' or call.channel == nil then return end
    local set = rung[call.channel]
    rung[call.channel] = nil
    if not set then return end

    local _, seen = partySources(call)
    for src in pairs(set) do
        if not seen[src] then
            putCall(src, nil)
            put(src, 'phoneRinging', nil)
        end
    end
end

local function applyAudibleRing(call, ringing)
    if type(call) ~= 'table' then return end
    local cfg = config.Phone.AudibleRing
    if type(cfg) ~= 'table' or cfg.Enabled == false then return end

    local pending = rung[call.channel]
    local function stillRinging(src)
        return pending and rung[call.channel] == pending and pending[src] == true
    end

    for _, src in ipairs(callring.ringRecipients(call)) do
        local tone
        if ringing then
            if stillRinging(src) then
                local cid = player.getIdentifier(src)
                if cid and not (cfg.RespectDnd ~= false and settings.isDnd(cid)) then
                    if stillRinging(src) then
                        tone = callring.playableTone(settings.getTones(cid).ringtone)
                    end
                end
                if stillRinging(src) then put(src, 'phoneRinging', tone) end
            end
        else
            put(src, 'phoneRinging', nil)
        end
    end
end

function statebags.dropRinger(channel, source)
    local set = rung[channel]
    if set then set[source] = nil end
    putCall(source, nil)
    put(source, 'phoneRinging', nil)
end

AddEventHandler('sd-phone:server:call:started', function(call)
    applyCall(call, 'ringing')
    applyAudibleRing(call, true)
end)
AddEventHandler('sd-phone:server:call:answered', function(call)
    applyCall(call, 'active')
    applyAudibleRing(call, false)
    releaseUnlisted(call)
end)
AddEventHandler('sd-phone:server:call:ended', function(call)
    applyCall(call, nil)
    applyAudibleRing(call, false)
    releaseUnlisted(call)
end)

AddEventHandler('playerDropped', function()
    local src = source
    disabled[src] = nil
    for _, set in pairs(rung) do set[src] = nil end
    putCall(src, nil)
    put(src, 'phoneOpen', false)
    put(src, 'softOpen', false)
    put(src, 'phoneDisabled', false)
    put(src, 'phoneRinging', nil)
    published[src] = nil
end)

RegisterNetEvent('sd-phone:server:statebags:report', function(payload)
    local src = source
    if type(payload) ~= 'table' then return end
    if payload.open ~= nil then statebags.setOpen(src, payload.open) end
    if payload.soft ~= nil then statebags.setSoftOpen(src, payload.soft) end
    if payload.battery ~= nil then statebags.setBattery(src, payload.battery) end
    statebags.syncAirplane(src)
end)

RegisterNetEvent('sd-phone:server:statebags:prop', function(value)
    local src = source
    if value == false then put(src, 'sdPhone', false) return end
    if not config.Phone.PropVisibleToOthers then return end
    if type(value) ~= 'string' and type(value) ~= 'table' then return end
    if #msgpack.pack(value) > 8192 then return end
    local colours = require 'client.framecolors'
    local colour = type(value) == 'table' and value.c or value
    if type(colour) ~= 'string' or not colours[colour] then return end
    if type(value) == 'table' then
        local cases = require 'shared.cases'
        value = { c = colour, f = value.f == true or nil, h = value.h == true or nil,
            k = cases.public(cases.clean(value.k)), s = cases.style(value.s) }
    end
    put(src, 'sdPhone', value)
end)

RegisterNetEvent('sd-phone:server:statebags:compat', function(key, value)
    local src = source
    if key == 'phoneOpen' and type(value) == 'boolean' then
        statebags.setOpen(src, value)
    elseif key == 'phoneBattery' then
        local level = tonumber(value)
        if level and level == level and level ~= math.huge and level ~= -math.huge then
            put(src, key, math.max(0, math.min(100, math.floor(level))))
        end
    elseif key == 'phoneSignal' and type(value) == 'boolean' then
        put(src, key, value)
    elseif key == 'phoneNumber' then
        local cid = player.getIdentifier(src)
        if cid then put(src, key, settings.getPhoneNumber(cid)) end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, src in ipairs(GetPlayers()) do
        put(tonumber(src), 'sdPhone', false)
        put(tonumber(src), 'phoneOpen', false)
        put(tonumber(src), 'softOpen', false)
    end
end)

return statebags
