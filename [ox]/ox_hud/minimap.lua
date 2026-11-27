local dictionary = 'heino_roundedmap'
local graphics = 'platform:/textures/graphics'
local movie
local screenKey
local mapRect
local layout = {
    minimap = { x = 0.0, y = -0.035, w = 0.1638, h = 0.183 },
    minimap_mask = { x = 0.0, y = 0.012, w = 0.128, h = 0.20 },
    minimap_blur = { x = -0.01, y = 0.040, w = 0.262, h = 0.300 },
}

local function setBars(mode)
    if movie and HasScaleformMovieLoaded(movie) and BeginScaleformMovieMethod(movie, 'SETUP_HEALTH_ARMOUR') then
        ScaleformMovieMethodAddParamInt(mode)
        EndScaleformMovieMethod()
    end
end

local function positionMap()
    local width, height = GetActiveScreenResolution()
    if width <= 0 or height <= 0 then return end
    local aspect = GetAspectRatio(false)
    if aspect <= 0 then aspect = width / height end
    local key = ('%d|%d|%.4f|%.4f'):format(width, height, aspect, GetSafeZoneSize())
    if key == screenKey or IsPauseMenuActive() or IsPlayerSwitchInProgress() then return end
    local nativeXToScreen = (2.5 / (16 / 9)) * (5 / 4) / aspect
    local w = 0.162 * (16 / 9) / aspect
    local h = 0.178
    local scaleX = w / (0.1638 * nativeXToScreen)
    SetScriptGfxAlign(76, 66)
    local safeX, safeBottom = GetScriptGfxPosition(0.0, 0.0)
    ResetScriptGfxAlign()
    local x = math.max(0, math.min(safeX, 1 - w))
    local bottom = math.max(h, math.min(safeBottom - 0.035, 1 - math.max(0.045, 52 / height)))
    local nativeX = (x - safeX) / nativeXToScreen
    local nativeY = bottom - safeBottom
    local origin = layout.minimap
    for name, component in pairs(layout) do
        SetMinimapComponentPosition(name, 'L', 'B',
            nativeX + (component.x - origin.x) * scaleX,
            nativeY + component.y - origin.y,
            component.w * scaleX, component.h)
    end
    SetMinimapClipType(0)
    SetBigmapActive(false, false)
    screenKey = key
    mapRect = { x = x, y = bottom - h, w = w, h = h }
    SendNUIMessage({ action = 'ox_hud:map', data = mapRect })
end

RegisterNUICallback('map', function(_, cb)
    cb(mapRect or false)
end)

CreateThread(function()
    RequestStreamedTextureDict(dictionary, false)
    local deadline = GetGameTimer() + 5000
    while not HasStreamedTextureDictLoaded(dictionary) and GetGameTimer() < deadline do Wait(0) end
    if HasStreamedTextureDictLoaded(dictionary) then
        AddReplaceTexture(graphics, 'radarmasksm', dictionary, 'radarmasksm')
        AddReplaceTexture(graphics, 'radarmask1g', dictionary, 'radarmasksm')
    end
    movie = RequestScaleformMovie('minimap')
    while not HasScaleformMovieLoaded(movie) do Wait(0) end
    CreateThread(function()
        while true do
            positionMap()
            Wait(1000)
        end
    end)
    while true do
        if not IsPauseMenuActive() then
            DisableControlAction(0, 20, true)
            if IsBigmapActive() then SetBigmapActive(false, false) end
        end
        setBars(3)
        Wait(IsRadarHidden() and 500 or 0)
    end
end)

AddEventHandler('onClientResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    RemoveReplaceTexture(graphics, 'radarmasksm')
    RemoveReplaceTexture(graphics, 'radarmask1g')
    SetStreamedTextureDictAsNoLongerNeeded(dictionary)
    SetMinimapClipType(0)
    SetBigmapActive(false, false)
    setBars(0)
    if movie then SetScaleformMovieAsNoLongerNeeded(movie) end
end)
