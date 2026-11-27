 

local function isShimGksphone()
    return GetResourceMetadata('gksphone', 'sd_phone_shim', 0) == 'yes'
end

local function realGksphoneStarted()
    for i = 0, GetNumResources() - 1 do
        if GetResourceByFindIndex(i) == 'gksphone' then return not isShimGksphone() end
    end
    return false
end

local compatConvar = GetConvar('sd_phone_gkscompat', 'true')
if compatConvar == 'false' or compatConvar == '0' or realGksphoneStarted() then return end

local sd = exports['sd-phone']

local customApps = require 'client.customapps'

local exportCookies = {}

local function registerExport(name, fn)
    exportCookies[#exportCookies + 1] = AddEventHandler(('__cfx_export_gksphone_%s'):format(name), function(setCB)
        setCB(fn)
    end)
end

local warned = {}

local function warnOnce(name, why)
    if warned[name] then return end
    warned[name] = true
    print(('^3[sd-phone]^0 gksphone compat: %s'):format(why))
end

local function stubExport(name, default, why)
    registerExport(name, function()
        warnOnce(name, ('%s %s'):format(name, why))
        return default
    end)
end

local function stubExportMulti(name, why, ...)
    local defaults = table.pack(...)
    registerExport(name, function()
        warnOnce(name, ('%s %s'):format(name, why))
        return table.unpack(defaults, 1, defaults.n)
    end)
end

local selfCache = { at = 0 }

local function selfInfo()
    if selfCache.phoneId and GetGameTimer() - selfCache.at < 60000 then return selfCache end

    local ok, info = pcall(lib.callback.await, 'sd-phone:server:compat:gks:self', false)
    if ok and type(info) == 'table' and info.phoneId then
        selfCache = { number = info.number, phoneId = info.phoneId, at = GetGameTimer() }
    end
    return selfCache
end

local function clearSelfCache() selfCache = { at = 0 } end
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', clearSelfCache)
RegisterNetEvent('QBCore:Client:OnPlayerUnload', clearSelfCache)
RegisterNetEvent('esx:playerLoaded', clearSelfCache)
RegisterNetEvent('esx:onPlayerLogout', clearSelfCache)

local cameraOpen = false
AddEventHandler('sd-phone:client:cameraMode', function(on) cameraOpen = on == true end)

local blockReason = nil

registerExport('isPhoneOpen', function() return sd:isOpen() end)
registerExport('CheckOpenPhone', function() return sd:isOpen() end)
registerExport('PhoneOpen', function() sd:open() end)
registerExport('OpenPhone', function() sd:open() end)
registerExport('PhoneClose', function() sd:close() end)
registerExport('ClosePhone', function() sd:close() end)

registerExport('PhoneOpenBlock', function(reason)
    if type(reason) == 'string' and reason ~= '' then
        blockReason = reason
        warnOnce('PhoneOpenBlock.reason', 'PhoneOpenBlock shows no reason text on sd-phone; the phone was blocked and the reason is readable through PhoneOpenBlockStatus')
    end
    sd:setDisabled(true)
end)

registerExport('PhoneOpenUnBlock', function()
    blockReason = nil
    sd:setDisabled(false)
end)

registerExport('PhoneOpenBlockStatus', function()
    return sd:isDisabled(), blockReason
end)

registerExport('BlockOpenPhone', function(state)
    if state == true then
        sd:setDisabled(true)
    else
        blockReason = nil
        sd:setDisabled(false)
    end
end)

registerExport('PhoneNumber', function() return selfInfo().number end)
registerExport('PhoneUniqueId', function() return selfInfo().phoneId end)
registerExport('IsCameraOpen', function() return cameraOpen end)
registerExport('CheckFlightMode', function() return LocalPlayer.state.airplaneMode == true end)

registerExport('CreateCall', function(data)
    if type(data) ~= 'table' then return false, 'invalid_data' end
    if data.videoCall then
        warnOnce('CreateCall.videoCall', 'CreateCall videoCall is not supported from a script on sd-phone; a voice call was placed instead')
    end

    local ok, result = pcall(lib.callback.await, 'sd-phone:server:compat:gks:call', false, data)
    if not ok or type(result) ~= 'table' then return false, 'invalid_data' end
    return result.ok == true, result.reason
end)

registerExport('StartingCall', function(number)
    pcall(lib.callback.await, 'sd-phone:server:compat:gks:call', false, { number = number })
end)

registerExport('EndCall', function() TriggerServerEvent('sd-phone:server:compat:gks:endCall') end)
registerExport('IsInCall', function() return LocalPlayer.state.inCall == true end)
registerExport('IsCall', function() return LocalPlayer.state.inCall == true end)

stubExportMulti('CreateCallNumber',
    'has no sd-phone equivalent: sd-phone has no script-owned virtual numbers, so nothing was registered. Add the number as a company in configs/services.lua to have the phone ring a job instead',
    false, 'not_supported')
stubExportMulti('RemoveCallNumber',
    'has no sd-phone equivalent: sd-phone has no script-owned virtual numbers, so there was nothing to remove',
    false, 'not_supported')
registerExport('CallEndCustom', function() TriggerServerEvent('sd-phone:server:compat:gks:endCall') end)

local function notify(data)
    if type(data) ~= 'table' then return end
    if data.buttonactive or data.button then
        warnOnce('Notification.button', 'notification tap buttons are not supported on sd-phone; the banner was shown without one')
    end

    sd:showNotification({
        title = type(data.title) == 'string' and data.title or 'Notification',
        body  = type(data.message) == 'string' and data.message or nil,
        image = type(data.icon) == 'string' and data.icon or (type(data.img) == 'string' and data.img or nil),
        time  = 'now',
    })
end

registerExport('Notification', notify)
registerExport('SendNotification', notify)

registerExport('SendNewMail', function(MailData)
    if type(MailData) ~= 'table' then return end
    TriggerServerEvent('sd-phone:server:compat:gks:mail', MailData)
end)

registerExport('SendNewMailOffline', function(PlayerId, MailData)
    if type(MailData) ~= 'table' then return end
    if PlayerId ~= nil and PlayerId ~= selfInfo().phoneId then
        warnOnce('SendNewMailOffline', 'SendNewMailOffline can only reach your own mailbox from the client on sd-phone; call the SERVER export exports.gksphone:SendNewMailOffline(citizenID, MailData) to mail somebody else')
        return
    end
    TriggerServerEvent('sd-phone:server:compat:gks:mail', MailData)
end)

local function report(message, photo, job, anonymous)
    TriggerServerEvent('sd-phone:server:compat:gks:report', {
        message = message, photo = photo, job = job, anonymous = anonymous == true,
    })
end

registerExport('SendReport', report)
registerExport('SendDispatch', report)

registerExport('JobDispatch', function(message, image, job, anonymous)
    local target = job
    if type(job) == 'string' and job:find('%[') then
        local ok, decoded = pcall(json.decode, job)
        if ok and type(decoded) == 'table' and decoded[1] then
            if decoded[2] then
                warnOnce('JobDispatch.job', 'JobDispatch was given several companies; sd-phone files a report against one inbox, so only the first was used')
            end
            target = decoded[1]
        end
    end
    report(message, image ~= '' and image or nil, target, anonymous)
end)

registerExport('GetPhoneBattery', function() return sd:getBattery() end)
registerExport('IsPhoneBatteryDead', function() return (sd:getBattery() or 100) <= 0 end)

stubExport('SetPhoneBattery', nil,
    'has no sd-phone equivalent: the battery is a cosmetic drain counter, not a stored charge')
stubExport('SavePhoneBattery', nil,
    'has no sd-phone equivalent: the battery is a cosmetic drain counter with nothing to persist')
stubExport('ToggleCharging', nil, 'has no sd-phone equivalent: sd-phone models no charging')
stubExport('IsPhoneCharging', false, 'has no sd-phone equivalent: sd-phone models no charging')

stubExport('GetScreenHealth', 100, 'has no sd-phone equivalent: the phone models no screen damage')
stubExport('GetScreenSeverity', 'none', 'has no sd-phone equivalent: the phone models no screen damage')
stubExport('IsPhoneWaterDamaged', false, 'has no sd-phone equivalent: the phone models no water damage')
stubExport('GetScreenCondition', { health = 100, severity = 'none', waterDamage = false, damaged = false },
    'has no sd-phone equivalent: the phone models no screen damage, so every handset reads as intact')
stubExport('RepairPhoneScreen', nil,
    'has no sd-phone equivalent: a screen is never damaged, so there is nothing to repair and no gksphone:client:screenRepairResult follows')
stubExport('RefreshScreenHealth', nil, 'has no sd-phone equivalent: the phone models no screen damage')
stubExport('GetBatteryHealth', 100, 'has no sd-phone equivalent: the battery carries no wear')
stubExport('GetBatteryCondition', 'good', 'has no sd-phone equivalent: the battery carries no wear')
stubExport('GetPhoneHealth', { batteryHealth = 100, batteryCondition = 'good', chargeCycles = 0 },
    'has no sd-phone equivalent: the battery carries no wear, so every cell reads as new')
stubExport('GetBatteryDrainMultiplier', 1.0, 'has no sd-phone equivalent: the battery carries no wear to scale drain by')
registerExport('GetBatteryDrainInterval', function(baseMs)
    warnOnce('GetBatteryDrainInterval', 'GetBatteryDrainInterval has no sd-phone equivalent: the battery carries no wear, so the base interval came straight back')
    return tonumber(baseMs) or 0
end)
stubExport('ReplacePhoneBattery', nil,
    'has no sd-phone equivalent: a battery never wears, so there is nothing to replace and no gksphone:client:batteryReplaceResult follows')
stubExport('RefreshBatteryHealth', nil, 'has no sd-phone equivalent: the battery carries no wear')

local ACTIVITY_WHY = 'has no drop-in sd-phone equivalent: lock-screen cards belong to the resource that registered their app, so declare a lockscreenWidget on your addCustomApp and drive it with showLockscreenWidget / hideLockscreenWidget'

stubExport('StartLiveActivity', false, ACTIVITY_WHY)
stubExport('UpdateLiveActivity', nil, ACTIVITY_WHY)
stubExport('EndLiveActivity', nil, ACTIVITY_WHY)
stubExport('GetLiveActivity', nil, ACTIVITY_WHY)
stubExport('ClearLiveActivities', nil, ACTIVITY_WHY)
stubExport('ResyncLiveActivities', nil, ACTIVITY_WHY)

local appOwners = {}

local function slug(name)
    return (name:lower():gsub('[^%w]+', '-'):gsub('^%-+', ''):gsub('%-+$', ''))
end

registerExport('AddCustomApp', function(appData)
    if type(appData) ~= 'table' then return false, 'app data must be a table' end
    if type(appData.name) ~= 'string' or appData.name == '' then
        return false, 'name is required and must be a non-empty string'
    end

    local resource = GetInvokingResource()
    if not resource or resource == '' then return false, 'could not determine the calling resource' end

    if appData.blockedjobs or appData.signal or appData.labelLangs then
        warnOnce('AddCustomApp.extras', 'AddCustomApp blockedjobs, signal and labelLangs have no sd-phone counterpart and were dropped; allowjob became the app job gate and the app label is the name you gave')
    end

    local identifier = slug(appData.name)
    local ok, err = customApps.add({
        identifier  = identifier,
        name        = appData.name,
        ui          = appData.appurl,
        icon        = type(appData.icons) == 'string' and appData.icons or nil,
        description = appData.description,
        defaultApp  = appData.startapp == true,
        job         = appData.allowjob,
        onOpen      = appData.onOpen,
        onClose     = appData.onClose,
    }, resource)

    if ok then appOwners[resource] = identifier end
    return ok, err
end)

registerExport('NuiSendMessage', function(payload)
    local resource = GetInvokingResource()
    local identifier = resource and appOwners[resource]
    if not identifier then
        warnOnce('NuiSendMessage', 'NuiSendMessage could not tell which app to message: register the app with AddCustomApp from the same resource first')
        return false
    end
    return customApps.sendMessage(identifier, payload, resource)
end)

stubExport('AddCustomWidget', false,
    "has no standalone form on sd-phone: declare the widget in the `widgets` array of your addCustomApp definition instead, where it inherits the app's owner and gates")
stubExport('RemoveCustomWidget', nil,
    'has no standalone form on sd-phone: a widget is removed with the app that declared it, through removeCustomApp')

stubExport('ToggleFocus', nil,
    "is not supported: sd-phone owns NUI focus for the whole shell, so a custom app's inputs already take focus without being asked")
stubExport('ToogleFocus', nil,
    "is not supported: sd-phone owns NUI focus for the whole shell, so a custom app's inputs already take focus without being asked. (This is gksphone's own misspelling of ToggleFocus, registered because its docs heading uses it)")
stubExport('InputChange', nil,
    'is not supported: sd-phone already stops the character moving while its shell holds focus, so there is no per-field toggle to flip')

local function usePhoneItem()
    sd:open()
end

registerExport('UsePhoneItem', usePhoneItem)
RegisterNetEvent('gksphone:client:usePhone')
AddEventHandler('gksphone:client:usePhone', usePhoneItem)

local function rescanHandset()
    clearSelfCache()
    TriggerServerEvent('sd-phone:server:sim:requestPush')
end

RegisterNetEvent('gksphone:client:ItemAdded')
AddEventHandler('gksphone:client:ItemAdded', rescanHandset)
RegisterNetEvent('gksphone:client:ItemRemoved')
AddEventHandler('gksphone:client:ItemRemoved', rescanHandset)

stubExport('addSignal', nil,
    'has no sd-phone equivalent: coverage comes from the masts in configs/celltowers.lua, with no runtime zone to add')
stubExport('destroySignal', nil,
    'has no sd-phone equivalent: coverage comes from the masts in configs/celltowers.lua, with no runtime zone to remove')

registerExport('heavyJammer', function(status, message, phoneUniqueId)
    if phoneUniqueId ~= nil and phoneUniqueId ~= selfInfo().phoneId then
        warnOnce('heavyJammer.target', 'heavyJammer can only jam your own phone from the client on sd-phone; call the SERVER export exports.gksphone:heavyJammerByPhone(phoneUniqueId, status, message) to jam somebody else')
        return
    end
    if message then
        warnOnce('heavyJammer.message', 'heavyJammer shows no jam message on sd-phone; the phone was locked out without one')
    end
    TriggerServerEvent('sd-phone:server:compat:gks:jam', status == true)
end)

registerExport('AddMapLocation', function(data)
    TriggerServerEvent('sd-phone:server:compat:gks:map', 'add', data)
end)

registerExport('RemoveMapLocation', function(id)
    TriggerServerEvent('sd-phone:server:compat:gks:map', 'remove', id)
end)

registerExport('UpdateMapLocation', function(id, patch)
    TriggerServerEvent('sd-phone:server:compat:gks:map', 'update', id, patch)
end)

registerExport('IsGroupLeader', function()
    local group = sd:getActiveGroup()
    if type(group) ~= 'table' or not group.leaderCitizenid then return false end

    local mySource = GetPlayerServerId(PlayerId())
    for _, member in ipairs(group.members or {}) do
        if member.source == mySource then
            return member.citizenid == group.leaderCitizenid
        end
    end
    return false
end)

local TASK_WHY = 'has no sd-phone equivalent: sd-phone groups carry no job task list, so there is no task state to read or advance'

stubExport('IsTaskStatus', false, TASK_WHY)
stubExport('TaskUpdate', nil, TASK_WHY)
stubExport('TaskListUpdate', nil, TASK_WHY)
stubExport('TaskList', {}, TASK_WHY)

local function publish(key, value)
    TriggerServerEvent('sd-phone:server:statebags:compat', key, value)
end

local function reportUp(open)
    TriggerServerEvent('sd-phone:server:statebags:report', {
        open    = open,
        soft    = sd:isCompanionOpen() == true,
        battery = sd:getBattery(),
    })
end

local function publishAll(number)
    if number then publish('phoneNumber', number) end
    publish('phoneOpen', sd:isOpen() == true)
    publish('phoneBattery', sd:getBattery())
    publish('phoneSignal', sd:hasService('data') ~= true)
end

AddEventHandler('sd-phone:client:openState', function(open)
    publish('phoneOpen', open == true)
    publish('phoneSignal', sd:hasService('data') ~= true)
    if selfCache.number then publish('phoneNumber', selfCache.number) end
    reportUp(open == true)
end)

AddEventHandler('sd-phone:client:battery', function(level)
    publish('phoneBattery', level)
    TriggerServerEvent('sd-phone:server:statebags:report', { battery = level })
end)

CreateThread(function()
    Wait(5000)
    publishAll(selfInfo().number)
    reportUp(sd:isOpen() == true)
end)

RegisterCommand('phone', function() sd:open() end, false)
RegisterCommand('endPhoneCall', function() TriggerServerEvent('sd-phone:server:compat:gks:endCall') end, false)

RegisterCommand('answerPhoneCall', function()
    if LocalPlayer.state.inCall ~= true then return end
    warnOnce('answerPhoneCall', 'answerPhoneCall has no sd-phone equivalent: a call is answered on the phone itself, so the phone was opened for you instead')
    sd:open()
end, false)

RegisterCommand('togglePhoneCursor', function()
    warnOnce('togglePhoneCursor', 'togglePhoneCursor has no sd-phone equivalent: the shell owns its own cursor and the phone is driven with the mouse whenever it is open')
end, false)

RegisterCommand('delphone', function()
    warnOnce('delphone', 'delphone has no sd-phone equivalent: sd-phone rebuilds the phone prop from its hold pose every time, so a stuck prop clears itself on the next open or close')
end, false)
