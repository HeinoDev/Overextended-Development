 

local companion = require 'client.companion'

local propScreen = require 'client.propscreen'
 
local config = require 'configs.config'
 
local locale = require 'bridge.shared.locale'
 
local notify = require 'bridge.client.notify'
 
local playerstate = require 'bridge.client.playerstate'

local FIRST_PAGE_APPS = math.max(0, math.floor(tonumber(config.Apps.FirstPageApps) or 12))

local ENABLED_APPS = {}
 
local ENABLED_DOCK = {}
do
    local ids = {}
    for _, app in ipairs(config.Apps.Apps or {}) do
        if app.enabled ~= false then
            ENABLED_APPS[#ENABLED_APPS + 1] = app
            if app.id then ids[app.id] = true end
        end
    end
    for _, id in ipairs(config.Apps.Dock or {}) do
        if ids[id] then ENABLED_DOCK[#ENABLED_DOCK + 1] = id end
    end
end

local function visibleApps()
    local hidden = lib.callback.await('sd-phone:server:apps:hidden', false)
    if type(hidden) ~= 'table' or #hidden == 0 then return ENABLED_APPS, ENABLED_DOCK end

    local drop = {}
    for i = 1, #hidden do drop[hidden[i]] = true end

    local apps, dock = {}, {}
    for i = 1, #ENABLED_APPS do
        local app = ENABLED_APPS[i]
        if not drop[app.id] then apps[#apps + 1] = app end
    end
    for i = 1, #ENABLED_DOCK do
        if not drop[ENABLED_DOCK[i]] then dock[#dock + 1] = ENABLED_DOCK[i] end
    end
    return apps, dock
end

local NUMBER_FORMAT = {}
do
    local cfg = type(config.Phone.Number) == 'table' and config.Phone.Number or {}
    local formats = {}
    for length, pattern in pairs(type(cfg.Formats) == 'table' and cfg.Formats or {}) do
        if type(pattern) == 'string' and pattern ~= '' then formats[tostring(length)] = pattern end
    end
    NUMBER_FORMAT = { formats = formats, length = math.floor(tonumber(cfg.Length) or 10) }

    if type(cfg.Custom) == 'table' then
        local min = math.floor(tonumber(cfg.Custom.MinLength) or 0)
        local max = math.floor(tonumber(cfg.Custom.MaxLength) or 0)
        if min >= 2 and max <= 15 and min <= max then NUMBER_FORMAT.custom = { min = min, max = max } end
    end
end

local MUSIC_SOURCES = {}

local CASINO_GAMES = {}
for _, id in ipairs({ 'blackjack', 'holdem', 'crash', 'baccarat', 'roulette', 'slots' }) do
    if (((config.Casino or {}).Games or {})[id]) ~= false then
        CASINO_GAMES[#CASINO_GAMES + 1] = id
    end
end
do
    local cfg = type(config.Music) == 'table' and config.Music or {}
    local hosts = {}
    for _, host in ipairs(type(cfg.AllowedHosts) == 'table' and cfg.AllowedHosts or {}) do
        if type(host) == 'string' and host ~= '' then hosts[#hosts + 1] = host:lower() end
    end
    local videos = {}
    for _, video in ipairs(type(cfg.AllowedVideos) == 'table' and cfg.AllowedVideos or {}) do
        if type(video) == 'string' and video ~= '' then videos[#videos + 1] = video end
    end

    local tracks = {}
    for _, entry in ipairs(type(cfg.AllowedTracks) == 'table' and cfg.AllowedTracks or {}) do
        local url = type(entry) == 'string' and entry or (type(entry) == 'table' and entry.url)
        if type(url) == 'string' and url ~= '' then
            tracks[#tracks + 1] = {
                url    = url,
                title  = type(entry) == 'table' and entry.title or nil,
                artist = type(entry) == 'table' and entry.artist or nil,
            }
        end
    end
    MUSIC_SOURCES = {
        youtube  = cfg.AllowYouTube == true,
        anyAudio = cfg.AllowAnyAudioLink == true,
        hosts    = hosts,
        videos   = videos,
        tracks   = tracks,
    }
end

local weatherBridge = require 'bridge.client.weather'
 
local customApps = require 'client.customapps'
 
local cameraUse = require 'client.camerause'
 
local pose = require 'client.pose'
 
local phonecam = require 'client.phonecam'
 
local service = require 'client.service'
 
local wifiClient = require 'client.wifi'
 
local bluetoothClient = require 'client.bluetooth'
 
local gameclock = require 'client.gameclock'

require 'client.apps.groups'
require 'client.apps.health'
require 'client.apps.medical'
require 'client.apps.mail'
require 'client.apps.messages'
require 'client.apps.camera'
require 'client.apps.photos'
require 'client.apps.birdy'
require 'client.apps.accounts'
require 'client.apps.contacts'
require 'client.apps.appstore'
require 'client.apps.calls'
require 'client.apps.gifs'
require 'client.apps.garages'
require 'client.apps.darkchat'
require 'client.apps.marketplace'
require 'client.apps.pages'
require 'client.apps.weazelnews'
require 'client.apps.banking'
require 'client.apps.services'
require 'client.apps.voicememos'
require 'client.apps.callrec'
require 'client.apps.voicemail'
require 'client.apps.music'
require 'client.lockscreenwidgets'
require 'client.apps.share'
require 'client.apps.notifications'
require 'client.apps.notes'
require 'client.apps.search'
require 'client.apps.calendar'
require 'client.apps.documents'
require 'client.apps.homes'
require 'client.apps.maps'
require 'client.apps.compass'
require 'client.apps.findfriends'
require 'client.apps.cherry'
require 'client.apps.photogram'
require 'client.apps.vibez'
require 'client.apps.voice'
require 'client.apps.streaks'
require 'client.apps.id'
require 'client.apps.mdt'
require 'client.apps.cctv'
require 'client.cctvplace'
require 'client.apps.bodycam'
require 'client.apps.racing'
require 'client.apps.ryde'
require 'client.apps.radio'
require 'client.apps.clock'
require 'client.apps.casino'
require 'client.apps.cookie'
require 'client.apps.stocks'
require 'client.apps.cases'
require 'client.casestore'
require 'client.apps.games'
require 'client.apps.settings'
require 'client.apps.sim'
require 'client.admin'
require 'client.payphone'
require 'client.celltowerblips'
require 'client.media'
require 'client.callring'

local phoneState = {
    open       = false,   
    locked     = true,    
    battery    = config.StatusBar.BatteryStart,  
}

local phoneDisabled = false

local currentSimState = nil

local currentFrameColor = config.Phone.DefaultColor or 'black'

local currentFold = false
 
local currentLook = 'classic'

local function setPhoneKind(fold, look)
    currentFold = fold == true
    currentLook = type(look) == 'string' and look or 'classic'
    require('client.cases').setLook(currentLook)
end
 
local FRAME_COLORS = require 'client.framecolors'

local SESSION_START_MS = GetCloudTimeAsInt() * 1000

function phoneState.isOpen() return phoneState.open end

function phoneState.isLocked() return phoneState.locked end

local function debugPrint(...)
    if config.Debug then return lib.print.info(...) end
    lib.print.debug(...)
end

local pushWeather

local ClosePhone

local remoteprops = require 'client.remoteprops'
 
local flashlightOn = false
 
local cameraActive = false
 
local cameraSurface = 'camera'
 
local videoView = false
 
local cameraCursorFree = false
 
local callActive = false

local callMinimised = false
 
local typingInPhone = false

local typingNumeric = false
 
local lookMode = false

local function cameraFrozen()
    if not cameraActive then return false end
    if cameraSurface == 'video' then return config.Phone.AllowMovementInVideoCall == false end
    return config.Phone.AllowMovementInCamera == false
end

local function broadcastHoldState()
    if not config.Phone.PropVisibleToOthers then return end
    if not pose.shouldHold() then
        TriggerServerEvent('sd-phone:server:statebags:prop', false)
        return
    end

    local unfolded = pose.isFolded() and pose.foldChangesProp()
    local cases = require 'client.cases'
    local case, style = cases.broadcast(currentFrameColor), cases.style()
    local hinged = currentFold and config.Phone.Foldable == true
    TriggerServerEvent('sd-phone:server:statebags:prop',
        (unfolded or case or style or hinged)
            and { c = currentFrameColor, f = unfolded or nil, k = case, s = style, h = hinged or nil }
            or currentFrameColor)
end

AddEventHandler('sd-phone:client:cases:changed', function()
    pose.reweld()
    broadcastHoldState()
    SendNUIMessage({ action = 'sd-phone:phoneLook', data = { look = currentLook } })
end)

local function updatePose()
    pose.refresh({
        open   = phoneState.open,
        torch  = flashlightOn,
        camera = cameraActive,
        color  = currentFrameColor,
        fold   = currentFold,
        call   = callActive,
        callUi = not callMinimised,
    })
    broadcastHoldState()
end

local CONTROLS_PAUSE <const> = { 199, 200 }

local CONTROLS_MOVEMENT <const> = {
    24, 25, 37, 106, 245, 246, 257, 263, 264, 140, 141, 142, 143,
    14, 15, 16, 17, 81, 82, 83, 84, 85, 99, 100,
}

local CONTROLS_LOOK <const> = { 1, 2 }

local CONTROLS_DIGITS <const> = { 157, 158, 159, 160, 161, 162, 163, 164, 165, 166 }

local CONTROLS_JUMP <const> = { 22 }

local appliedControls = {}

local function setControlGroup(group, wanted)
    if wanted == (appliedControls[group] or false) then return end
    appliedControls[group] = wanted or nil
    if wanted then
        lib.disableControls:Add(group)
    else
        lib.disableControls:Remove(group)
    end
end

local inputThreadRunning = false

local PAUSE_TAIL <const> = 15

local function surfaceUp()
    return cameraActive or videoView or phonecam.active()
end

local function startInputThread()
    if inputThreadRunning then return end
    inputThreadRunning = true
    CreateThread(function()
        local tail = 0
        while true do
            if phoneState.open then
                tail = PAUSE_TAIL
                setControlGroup(CONTROLS_PAUSE, true)

                local suppress = false
                if config.Phone.AllowMovement then
                    if IsPauseMenuActive() then
                        if ClosePhone then ClosePhone() end
                    else
                        suppress = (not typingInPhone or typingNumeric) and not cameraFrozen()
                    end
                end

                setControlGroup(CONTROLS_MOVEMENT, suppress)
                setControlGroup(CONTROLS_LOOK, suppress and not lookMode and not cameraCursorFree)
                setControlGroup(CONTROLS_DIGITS, suppress and typingNumeric)
                setControlGroup(CONTROLS_JUMP, phoneState.locked)

                if suppress then DisablePlayerFiring(cache.playerId, true) end
            else
                setControlGroup(CONTROLS_MOVEMENT, false)
                setControlGroup(CONTROLS_LOOK, false)
                setControlGroup(CONTROLS_DIGITS, false)
                setControlGroup(CONTROLS_JUMP, false)

                local held = tail > 0
                if held then tail = tail - 1 end
                setControlGroup(CONTROLS_PAUSE, held)
                if not held and not surfaceUp() then break end
            end

            if videoView then HideHudAndRadarThisFrame() end
            lib.disableControls()
            Wait(0)
        end
        inputThreadRunning = false
    end)
end

local function syncKeepInput()
    if phoneState.open and config.Phone.AllowMovement then
        SetNuiFocusKeepInput((not typingInPhone or typingNumeric) and not cameraFrozen())
    end
end

local function enterLookMode()
    if lookMode or not phoneState.open or not config.Phone.AllowMovement then return end
    if typingInPhone or cameraFrozen() then return end
    lookMode = true
    SetNuiFocus(false, false)
end

local function exitLookMode()
    if not lookMode then return end
    lookMode = false

    if phoneState.open and not cameraCursorFree then
        SetNuiFocus(true, true)
        syncKeepInput()
    end
end

AddEventHandler('sd-phone:client:cameraMode', function(on, surface)
    cameraActive  = on and true or false
    cameraSurface = surface == 'video' and 'video' or 'camera'
    if cameraSurface == 'video' then videoView = cameraActive end
    if not cameraActive then cameraCursorFree = false end
    updatePose()
    syncKeepInput()
    if cameraActive then startInputThread() end
end)

AddEventHandler('sd-phone:client:callPose', function(on, minimised)
    callActive    = on and true or false
    callMinimised = minimised and true or false
    updatePose()
end)

AddEventHandler('sd-phone:client:cameraCursor', function(on)
    cameraCursorFree = not (on and true or false)
    syncKeepInput()
end)

local function blockedReason()
    local ped = cache.ped
    if config.Phone.BlockWhileDead and IsEntityDead(ped) then
        return locale.t('phone.blocked_dead', 'You can\'t use your phone right now.')
    end
    if config.Phone.BlockWhileDowned and playerstate.isDowned() then
        return locale.t('phone.blocked_downed', 'You can\'t use your phone while you are down.')
    end
    if config.Phone.BlockWhileCuffed and playerstate.isCuffed() then
        return locale.t('phone.blocked_cuffed', 'You can\'t use your phone while restrained.')
    end
    if config.Phone.BlockWhileSwimming and IsPedSwimming(ped) then
        return locale.t('phone.blocked_swim', 'You can\'t use your phone while swimming.')
    end
    return nil
end

local function seizesOpenPhone()
    if config.Phone.BlockWhileCuffed and playerstate.isCuffed() then return true end
    if config.Phone.BlockWhileDowned and playerstate.isDowned() then return true end
    return false
end

local function RevealPhone()
    if phoneState.open then return end

    if phoneDisabled then
        notify.show({ description = locale.t('phone.blocked_dead', 'You can\'t use your phone right now.'), type = 'error' })
        return
    end

    local visibleAppList, visibleDock = visibleApps()

    customApps.refreshGates()

    local blocked = blockedReason()
    if blocked then
        notify.show({ description = blocked, type = 'error' })
        return
    end

    if companion.companionOpen then TriggerEvent('sd-phone:client:companion:close') end

    phoneState.open   = true
    phoneState.locked = true
    companion.phoneOpen = true
    gameclock.push()

    updatePose()

    TriggerEvent('sd-phone:client:openState', true)
    TriggerServerEvent('sd-phone:server:phone:setOpen', true)

    SetNuiFocus(true, true)
    if config.Phone.AllowMovement then
        typingInPhone = false
        typingNumeric = false
        SetNuiFocusKeepInput(true)
    end
    startInputThread()
    SendNUIMessage({
        action = 'sd-phone:open',
        data   = {
            locale    = config.Locale,
            locales   = locale.available(),
            forceLtr  = config.ForceLeftToRight == true,
            locked    = phoneState.locked,
            battery   = phoneState.battery,
            frameColor = currentFrameColor,
            phoneLook = currentLook,
            shellFollowsPhone = (config.Shells or {}).FollowPhone ~= false,
            carrier   = config.StatusBar.Carrier,
            signal    = service.active() and service.bars() or config.StatusBar.SignalBars,
            showWifi  = config.StatusBar.ShowWifi,
            wifiConfigured = wifiClient.configured(),
            bluetoothConfigured = bluetoothClient.configured(),
            use24h    = config.Lockscreen.Use24Hour,
            showDate  = config.Lockscreen.ShowDate,
            dock      = visibleDock,
            apps      = visibleAppList,
            firstPageApps = FIRST_PAGE_APPS,
            mailDomain = config.Mail.Domain,
            number    = NUMBER_FORMAT,
            music     = MUSIC_SOURCES,
            casino    = { games = CASINO_GAMES },
            bootScreen = config.Phone.BootScreen ~= false,
            wallpaper = {
                lock = config.Lockscreen.Wallpaper,
                home = config.Apps.Wallpaper,
            },
            sim = currentSimState and {
                enabled = true,
                hasSim  = currentSimState.hasSim == true,
                number  = currentSimState.number,
                device  = currentSimState.device == true,
                profile = currentSimState.profile,
            } or { enabled = false },
        },
    })

    pushWeather()

    SendNUIMessage({
        action = 'sd-phone:session',
        data   = { startMs = SESSION_START_MS },
    })

    debugPrint('phone opened')

    CreateThread(PushInstalledApps)
end

local function appsProfileOf(simState)
    return simState and (simState.profile or simState.number) or nil
end

function PushInstalledApps()
    local profile = appsProfileOf(currentSimState)
    local installedRes = lib.callback.await('sd-phone:server:apps:list', false)

    if not (phoneState.open or companion.companionOpen) then return end
    if profile ~= appsProfileOf(currentSimState) then return end
    SendNUIMessage({
        action = 'sd-phone:apps',
        data   = {
            profile       = installedRes and installedRes.data and installedRes.data.profile or nil,
            installedApps = (installedRes and installedRes.success and installedRes.data and installedRes.data.installed) or {},
            homeLayout    = (installedRes and installedRes.success and installedRes.data and installedRes.data.layout) or nil,
        },
    })
end

function ClosePhone()
    if not phoneState.open then return end

    phoneState.open = false
    companion.phoneOpen = false
    TriggerServerEvent('sd-phone:server:phone:setOpen', false)
    SetNuiFocus(false, false)

    TriggerEvent('sd-phone:client:openState', false)
    typingInPhone = false
    typingNumeric = false
    lookMode = false
    SendNUIMessage({ action = 'sd-phone:close' })

    updatePose()

    debugPrint('phone closed')
end

local function OpenPhone(silent)
    if phoneState.open then return true end

    local res, fold, look = lib.callback.await('sd-phone:server:phone:resolveOpen', false, currentFrameColor, currentFold, currentLook)
    if not res then
        if not silent then
            notify.show({ description = locale.t('phone.noPhone', 'You don\'t have a phone.'), type = 'error' })
        end
        return false
    end
    local color = res
    if type(res) == 'table' then
        color = res.color
        if res.pending then
            currentSimState = currentSimState or { hasSim = true, number = nil }
        else
            currentSimState = { hasSim = res.hasSim == true, number = res.number }
        end
    else
        currentSimState = nil
    end
    if FRAME_COLORS[color] then currentFrameColor = color end
    setPhoneKind(fold, look)
    RevealPhone()
    return phoneState.open
end

local function TogglePhone()
    if phoneState.open then ClosePhone() return end
    OpenPhone()
end

propScreen.bind(ClosePhone, OpenPhone)

lib.addKeybind({
    name        = 'sdphone_toggle',
    description = 'Toggle Phone',
    defaultKey  = config.Phone.Keybind,
    onPressed   = TogglePhone,
})

lib.addKeybind({
    name        = 'sdphone_look',
    description = 'Phone: Hold to look around',
    defaultKey  = config.Phone.LookKeybind,
    onPressed   = enterLookMode,
    onReleased  = exitLookMode,
})

local function pushLensState(action, on)
    local surface = cameraSurface == 'video' and 'video' or 'camera'
    SendNUIMessage({ action = ('sd-phone:%s:%s'):format(surface, action), data = { on = on } })
end

lib.addKeybind({
    name        = 'sdphone_camlock',
    description = 'Phone: Move the selfie camera instead of yourself',
    defaultKey  = config.Phone.CameraLockKeybind,
    onPressed   = function()
        if not cameraActive then return end
        local locked = phonecam.toggleLock()
        if locked == nil then return end
        pushLensState('lock', locked)
    end,
})

lib.addKeybind({
    name        = 'sdphone_camface',
    description = 'Phone: Look at the selfie camera',
    defaultKey  = config.Phone.CameraFaceKeybind,
    onPressed   = function()
        if not cameraActive then return end
        local facing = phonecam.toggleFaceCam()
        if facing == nil then return end
        pushLensState('faceCam', facing)
    end,
})

RegisterNetEvent('sd-phone:client:openFromItem', function(color, sim, simPending, deviceHint, fold, look)

    if type(source) ~= 'number' then
        OpenPhone()
        return
    end
    if color and FRAME_COLORS[color] then currentFrameColor = color end
    setPhoneKind(fold, look)
    if sim then
        currentSimState = { hasSim = sim.hasSim == true, number = sim.number }
    elseif simPending then
        if deviceHint and not (currentSimState and currentSimState.profile == deviceHint) then

            currentSimState = { hasSim = true, number = nil, device = true, profile = deviceHint }
        else

            currentSimState = currentSimState or { hasSim = true, number = nil }
        end
    else
        currentSimState = nil
    end
    RevealPhone()
end)

RegisterNetEvent('sd-phone:client:simState', function(state)
    if type(state) ~= 'table' then return end
    local previousProfile = appsProfileOf(currentSimState)
    currentSimState = state.enabled and {
        hasSim  = state.hasSim == true,
        number  = state.number,
        device  = state.device == true,
        profile = state.profile,
    } or nil

    if state.color and FRAME_COLORS[state.color] then
        local fold, look = currentFold, currentLook
        if state.fold ~= nil then fold = state.fold == true end
        if type(state.look) == 'string' then look = state.look end
        if state.color ~= currentFrameColor or fold ~= currentFold or look ~= currentLook then
            currentFrameColor = state.color
            setPhoneKind(fold, look)
            SendNUIMessage({ action = 'sd-phone:phoneLook', data = { look = currentLook } })

            updatePose()
            pose.reweld()
        end

        SendNUIMessage({ action = 'sd-phone:frameColor', data = { color = state.color } })
    end

    if phoneState.open or companion.companionOpen then
        SendNUIMessage({
            action = 'sd-phone:simState',
            data   = {
                enabled = state.enabled == true,
                hasSim  = state.hasSim == true,
                number  = state.number,
                device  = state.device == true,
                profile = state.profile,
            },
        })
        if appsProfileOf(currentSimState) ~= previousProfile then
            CreateThread(PushInstalledApps)
        end
    end
end)

RegisterNetEvent('sd-phone:client:profileReset', function()
    SendNUIMessage({ action = 'sd-phone:profileReset' })
    if phoneState.open or companion.companionOpen then CreateThread(PushInstalledApps) end
end)

RegisterNetEvent('sd-phone:client:wipe', function()
    TriggerEvent('sd-phone:client:wipeFocus')
    if phoneState.open then ClosePhone() end
    SendNUIMessage({ action = 'sd-phone:wipe' })
    SetNuiFocus(false, false)
end)

RegisterNUICallback('sd-phone:close', function(_, cb)
    ClosePhone()
    cb({ ok = true })
end)

RegisterNUICallback('sd-phone:unlock', function(_, cb)
    phoneState.locked = false
    cb({ ok = true })
end)

local MASK_COMPONENT <const> = 1

local function faceCovered()
    if not config.Lockscreen.MaskBlocksFaceUnlock then return false end
    local ped = cache.ped
    if not ped or ped == 0 or not DoesEntityExist(ped) then return false end
    return GetPedDrawableVariation(ped, MASK_COMPONENT) > 0
end

RegisterNUICallback('sd-phone:face:check', function(_, cb)
    cb({ covered = faceCovered() })
end)

RegisterNUICallback('sd-phone:requestOpen', function(_, cb)
    OpenPhone()
    cb({ ok = true })
end)

RegisterNUICallback('sd-phone:typing', function(data, cb)
    typingInPhone = data and data.typing and true or false
    typingNumeric = typingInPhone and data and data.numeric and true or false
    pose.setTyping(typingInPhone)
    syncKeepInput()
    cb({ ok = true })
end)

RegisterNUICallback('sd-phone:openApp', function(data, cb)
    debugPrint('openApp:', data and data.id or '?')
    cb({ ok = true })
end)

RegisterNUICallback('sd-phone:flashlight:toggle', function(_, cb)
    flashlightOn = not flashlightOn
    updatePose()
    TriggerEvent('sd-phone:client:flashlight', flashlightOn)
    cb({ on = flashlightOn })
end)

RegisterNUICallback('sd-phone:flashlight:state', function(_, cb)
    cb({ on = flashlightOn })
end)

pushWeather = function()
    SendNUIMessage({
        action = 'sd-phone:weather',
        data   = weatherBridge.read(),
    })
end

CreateThread(function()
    while true do
        if phoneState.open or companion.companionOpen then pushWeather() end
        Wait(5000)
    end
end)

weatherBridge.onChange(function()
    if phoneState.open or companion.companionOpen then pushWeather() end
end)

RegisterNUICallback('sd-phone:weather:get', function(_data, cb)
    cb(weatherBridge.read())
end)

gameclock.start(phoneState.isOpen)

local BATTERY_DRAIN_MS = math.floor(math.max(1, tonumber(config.StatusBar.BatteryDrainSeconds) or 30) * 1000)

if config.StatusBar.BatteryDrain then
     
    CreateThread(function()
        while true do
            Wait(BATTERY_DRAIN_MS)
            if phoneState.open and phoneState.battery > 0 then
                phoneState.battery = phoneState.battery - 1
                SendNUIMessage({ action = 'sd-phone:battery', data = phoneState.battery })
                 
                TriggerEvent('sd-phone:client:battery', phoneState.battery)
            end
        end
    end)
end

CreateThread(function()
    while true do
        Wait(500)
        if (phoneState.open or companion.companionOpen) and seizesOpenPhone() then
            if companion.companionOpen then TriggerEvent('sd-phone:client:companion:close') end
            if phoneState.open then ClosePhone() end
        end
    end
end)

CreateThread(function()
    local fl = config.Phone.Flashlight
    while true do
        if flashlightOn then
            local ped = cache.ped
            local pos = GetPedBoneCoords(ped, config.Phone.PropBone, 0.0, 0.0, 0.0)
            local fwd = GetEntityForwardVector(ped)
            DrawSpotLight(
                pos.x, pos.y, pos.z,
                fwd.x, fwd.y, fwd.z,
                fl.Color[1], fl.Color[2], fl.Color[3],
                fl.Distance, fl.Brightness, 0.0, fl.Radius, 1.0
            )
            Wait(0)
        else
            Wait(300)
        end
    end
end)

local function OpenApp(appId, link)
    if type(appId) ~= 'string' or appId == '' then return false end
    if link ~= nil and type(link) ~= 'table' then return false end
    if not phoneState.open then
        OpenPhone()
        if not phoneState.open then return false end
    end
    SendNUIMessage({
        action = 'sd-phone:launchApp',
        data   = { id = appId, link = link },
    })
    return true
end

exports('isOpen',   phoneState.isOpen)
exports('isLocked', phoneState.isLocked)
exports('open',     function(opts) return OpenPhone(type(opts) == 'table' and opts.silent == true) end)
exports('close',    ClosePhone)
exports('openApp',  OpenApp)

local foldOpen = false

local FOLDABLE <const> = config.Phone.Foldable == true

local FOLD_OPEN_W <const> = math.max(440, math.floor(tonumber(config.Phone.FoldOpenWidth) or 880))

local FOLD_KVP <const> = 'sd-phone:fold'

local function LoadFold()
    return GetResourceKvpInt(FOLD_KVP) == 1
end

local function SaveFold(open)
    SetResourceKvpInt(FOLD_KVP, open and 1 or 0)
end

local function SetFolded(open)
    if not FOLDABLE or not currentFold or not phoneState.open then return foldOpen end
    if open == nil then open = not foldOpen end
    foldOpen = open == true
    SendNUIMessage({
        action = 'sd-phone:fold',
        data   = { foldable = FOLDABLE, openW = FOLD_OPEN_W, open = foldOpen },
    })

    pose.setFolded(foldOpen)
    broadcastHoldState()
    SaveFold(foldOpen)
    return foldOpen
end

local function AnnounceFold()
    if not FOLDABLE then return end
    if not currentFold then
        foldOpen = false
        SendNUIMessage({
            action = 'sd-phone:fold',
            data   = { foldable = false, openW = FOLD_OPEN_W, open = false, restore = true },
        })
        pose.setFolded(false)
        broadcastHoldState()
        return
    end
    foldOpen = LoadFold()
    SendNUIMessage({
        action = 'sd-phone:fold',
        data   = { foldable = true, openW = FOLD_OPEN_W, open = foldOpen, restore = true },
    })
    pose.setFolded(foldOpen)
    broadcastHoldState()
end

AddEventHandler('sd-phone:client:openState', function(open)
    if open and phoneState.open then AnnounceFold() end
end)

RegisterNUICallback('sd-phone:fold:set', function(data, cb)
    if FOLDABLE and currentFold then
        foldOpen = data ~= nil and data.open == true
        pose.setFolded(foldOpen)
        broadcastHoldState()
        SaveFold(foldOpen)
    end
    cb({})
end)

exports('setFolded', SetFolded)
exports('isFolded',  function() return foldOpen end)

if FOLDABLE then
    RegisterCommand('fold', function()
        if not phoneState.open then
            print('^3[sd-phone]^0 open the phone first, then /fold')
            return
        end
        print(('^2[sd-phone]^0 phone is now %s')
            :format(SetFolded(nil) and ('unfolded (' .. FOLD_OPEN_W .. ')') or 'folded (440)'))
    end, false)
end

exports('getServiceLevel', function() return service.level() end)

exports('getServiceBars', function() return service.bars() end)

exports('getCellTowers', function() return service.towers() end)

exports('hasService', function(capability)
    return service.allows(capability or 'data')
end)

exports('isOnWifi', function() return wifiClient.connected() end)

exports('getWifi', function()
    local c = wifiClient.current()
    return c and c.id or nil
end)

exports('getWifiNetwork', function() return wifiClient.current() end)

exports('getWifiNetworks', function() return wifiClient.networks() end)

exports('getNearbyWifi', function() return wifiClient.nearby() end)

exports('isBluetoothOn', function() return bluetoothClient.enabled() end)

exports('isBluetoothConnected', function(deviceId) return bluetoothClient.isConnected(deviceId) end)

exports('getConnectedDevices', function() return bluetoothClient.devices() end)

exports('addCustomApp', function(data)
    return customApps.add(data, GetInvokingResource())
end)

exports('removeCustomApp', function(identifier)
    return customApps.remove(identifier, GetInvokingResource())
end)

exports('sendCustomAppMessage', function(identifier, message)
    return customApps.sendMessage(identifier, message, GetInvokingResource())
end)

exports('useCamera', function(identifier, options)
    local resource = GetInvokingResource()
    local ok, err = cameraUse.start(identifier, options, resource)

    if not ok then return false, err end

    if not OpenApp(identifier) then
        cameraUse.stop(resource)

        return false, 'the phone could not be opened'
    end

    return true
end)

exports('closeCamera', function()
    return cameraUse.stop(GetInvokingResource())
end)

exports('sendCameraMessage', function(message)
    return cameraUse.send(message, GetInvokingResource())
end)

exports('setDisabled', function(disabled)
    phoneDisabled = disabled == true
    if not phoneDisabled then return end
    local wasLit = flashlightOn
    flashlightOn = false
    if phoneState.open then ClosePhone() else updatePose() end
    if wasLit then TriggerEvent('sd-phone:client:flashlight', false) end
end)

exports('isDisabled', function() return phoneDisabled end)

exports('getBattery', function() return phoneState.battery end)

local function pushCharacterLoaded()
    SESSION_START_MS = GetCloudTimeAsInt() * 1000
    SendNUIMessage({ action = 'sd-phone:client:characterLoaded' })
    SendNUIMessage({ action = 'sd-phone:session', data = { startMs = SESSION_START_MS } })

    SetTimeout(2000, function() TriggerServerEvent('sd-phone:server:sim:requestPush') end)
end

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', pushCharacterLoaded)
RegisterNetEvent('esx:playerLoaded', pushCharacterLoaded)
RegisterNetEvent('ND:characterLoaded', pushCharacterLoaded)
AddEventHandler('ox:playerLoaded', pushCharacterLoaded)

RegisterNetEvent('sd-phone:client:rehydrate', pushCharacterLoaded)

AddEventHandler('onClientResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    SetTimeout(5000, pushCharacterLoaded)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if phoneState.open then SetNuiFocus(false, false) end
    pose.stop()
    if config.Phone.PropVisibleToOthers then TriggerServerEvent('sd-phone:server:statebags:prop', false) end
    remoteprops.clear()
end)

require 'client.statebags'
require 'client.compat.lbphone'
require 'client.compat.lbtablet'
require 'client.compat.yseries'
require 'client.compat.qssmartphone'
require 'client.compat.gksphone'
require 'client.compat.roadphone'
require 'client.compat.qbphone'

CreateThread(function()
    TriggerEvent('sd-phone:ready')
end)
