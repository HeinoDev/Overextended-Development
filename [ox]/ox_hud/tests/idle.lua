local threads, callbacks, messages = {}, {}, {}
local now, speed, fuelReads = 0, 0, 0
local function zero() return 0 end
local function no() return false end
GetResourceKvpInt = zero
GetResourceKvpString = function() end
GetConvar = function(_, value) return value end
GetConvarInt = GetConvar
LocalPlayer = { state = {} }
cache = { ped = 1, vehicle = 2, playerId = 1 }
exports = { ox_core = {
    GetPlayer = function() return { charId = 1 } end,
    CallPlayer = function() return {} end
} }
IsPauseMenuActive = no
IsScreenFadedOut = no
IsPlayerSwitchInProgress = no
NetworkIsInTutorialSession = no
IsEntityDead = no
MumbleIsPlayerTalking = no
NetworkIsPlayerTalking = no
IsWaypointActive = no
GetEntityHealth = function() return 200 end
GetEntityMaxHealth = GetEntityHealth
GetPedArmour = zero
GetEntitySpeed = function() return speed end
DoesVehicleUseFuel = function() return true end
GetVehicleFuelLevel = function() fuelReads = fuelReads + 1 return 80 end
GetSafeZoneSize = function() return 1 end
GetGameTimer = function() return now end
GetClockHours = function() return 12 end
GetClockMinutes = zero
GetClockDayOfMonth = function() return 1 end
GetClockMonth = zero
GetClockYear = function() return 2026 end
GetVehicleCurrentGear = function() return 1 end
DisplayRadar = function() end
SendNUIMessage = function(message) messages[#messages + 1] = message end
RegisterCommand = function() end
RegisterNUICallback = function(name, callback) callbacks[name] = callback end
AddEventHandler = function() end
CreateThread = function(callback) threads[#threads + 1] = callback end
Wait = coroutine.yield
json = { encode = function() error('No route should be encoded without a waypoint') end }
dofile('[ox]/ox_hud/client.lua')
callbacks.ready({}, function() end)
local loop = coroutine.create(threads[1])
local ok, wait = coroutine.resume(loop)
assert(ok and wait == 250)
assert(fuelReads == 1)
local messageCount = #messages
now = 250
ok, wait = coroutine.resume(loop)
assert(ok and wait == 250)
assert(fuelReads == 1 and #messages == messageCount)
speed = 10
now = 500
ok, wait = coroutine.resume(loop)
assert(ok and wait == 100)
assert(messages[#messages].data.speed == 36)
now = 1000
assert(coroutine.resume(loop))
assert(fuelReads == 2)
print('HUD idle sampling tests passed')
