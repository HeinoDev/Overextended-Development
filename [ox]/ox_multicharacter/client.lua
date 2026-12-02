local characters = {}
local selecting = false
local busy = false
local creating = false
local spawn = NewspaperScene.spawn
local spawning = false
local relogging = false
local selectedSlot = 1
local showCharacters
local receivedSelection = false
local function buildScene()
    local count = #characters
    if count < GetConvarInt('ox:characterSlots', 4) then count = count + 1 end
    MulticharacterScene:Build(math.max(1, count), characters)
end
local function loadSpawn(coords)
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, true)
    RequestCollisionAtCoord(coords.x, coords.y, coords.z)
    SetEntityCoordsNoOffset(ped, coords.x, coords.y, coords.z, false, false, false)
    SetEntityHeading(ped, coords.w)
    local interior = GetInteriorAtCoords(coords.x, coords.y, coords.z)
    if interior ~= 0 then
        PinInteriorInMemory(interior)
        RefreshInterior(interior)
    end
    local deadline = GetGameTimer() + 10000
    while GetGameTimer() < deadline do
        RequestCollisionAtCoord(coords.x, coords.y, coords.z)
        if HasCollisionLoadedAroundEntity(ped) and (interior == 0 or IsInteriorReady(interior)) then break end
        Wait(0)
    end
    if interior ~= 0 then UnpinInterior(interior) end
end
local function hideCharacters()
    SendNUIMessage({ action = 'characters:hide' })
    SetNuiFocus(false, false)
end
local function focus(slot)
    if type(slot) ~= 'number' or slot % 1 ~= 0 then return false end
    local count = #characters + (#characters < GetConvarInt('ox:characterSlots', 4) and 1 or 0)
    if slot < 1 or slot > count then return false end
    if not MulticharacterScene.slots[slot] then return false end
    selectedSlot = slot
    MulticharacterScene:Focus(slot)
    return true
end
local function submit(data)
    if busy then return end
    busy = true
    hideCharacters()
    DoScreenFadeOut(200)
    while not IsScreenFadedOut() do Wait(0) end
    local character = type(data) == 'table' and data or characters[selectedSlot]
    local model = lib.requestModel(character and character.gender == 'female' and 'mp_f_freemode_01' or 'mp_m_freemode_01')
    SetPlayerModel(cache.playerId, model)
    SetPedDefaultComponentVariation(PlayerPedId())
    SetModelAsNoLongerNeeded(model)
    local ok, result = pcall(lib.callback.await, 'ox_multicharacter:select', false, data)
    busy = false
    if not ok or not result then
        if not next(MulticharacterScene.cams) then
            buildScene()
        end
        DoScreenFadeIn(200)
        lib.notify({ type = 'error', description = 'Kunne ikke indlæse karakteren. Kontrollér dine oplysninger og prøv igen.' })
        showCharacters()
    end
end
local function createCharacter()
    creating = true
    hideCharacters()
    MulticharacterScene:Destroy()
    local input = lib.inputDialog('Opret karakter', {
        { type = 'input', label = 'Fornavn', required = true, min = 2, max = 32 },
        { type = 'input', label = 'Efternavn', required = true, min = 2, max = 32 },
        { type = 'select', label = 'Køn', required = true, options = {
            { value = 'male', label = 'Mand' }, { value = 'female', label = 'Kvinde' }, { value = 'non_binary', label = 'Nonbinær' },
        } },
        { type = 'date', label = 'Fødselsdato', required = true, format = 'YYYY-MM-DD', returnString = true, min = '1900-01-01' },
    })
    creating = false
    if not input then
        buildScene()
        return showCharacters()
    end
    submit({ firstName = input[1], lastName = input[2], gender = input[3], date = input[4] })
end
showCharacters = function()
    if not selecting or busy or creating then return end
    local cards = {}
    for slot, character in ipairs(characters) do
        cards[#cards + 1] = { slot = slot, name = character.firstName .. ' ' .. character.lastName }
    end
    if #characters < GetConvarInt('ox:characterSlots', 4) then
        cards[#cards + 1] = { slot = #characters + 1, name = 'Opret karakter', empty = true }
    end
    focus(math.min(selectedSlot, #cards))
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'characters:show', characters = cards, selected = selectedSlot })
end
RegisterNUICallback('ready', function(_, cb)
    cb({})
    showCharacters()
end)
RegisterNUICallback('focus', function(data, cb)
    cb({ success = selecting and not busy and not creating and type(data) == 'table' and focus(data.slot) or false })
end)
RegisterNUICallback('play', function(data, cb)
    if not selecting or busy or creating or type(data) ~= 'table' or not focus(data.slot) then
        cb({ success = false })
        return
    end
    cb({ success = true })
    local character = characters[selectedSlot]
    CreateThread(function()
        if character then submit(character.charId) else createCharacter() end
    end)
end)
RegisterNetEvent('ox_multicharacter:relog', function()
    if source ~= '' then relogging = true end
end)
local function startSelection(values)
    receivedSelection = true
    characters = values or {}
    selecting = true
    busy = false
    creating = false
    selectedSlot = 1
    spawning = false
    if relogging and not IsPlayerSwitchInProgress() then
        DoScreenFadeIn(0)
        SwitchToMultiFirstpart(PlayerPedId(), 0, 1)
        Wait(5000)
    end
    SetFocusPosAndVel(spawn.x, spawn.y, spawn.z, 0.0, 0.0, 0.0)
    RequestCollisionAtCoord(spawn.x, spawn.y, spawn.z)
    if relogging and IsPlayerSwitchInProgress() then
        SwitchToMultiSecondpart(PlayerPedId())
        local deadline = GetGameTimer() + 15000
        while IsPlayerSwitchInProgress() and GetGameTimer() < deadline do Wait(0) end
        if IsPlayerSwitchInProgress() then StopPlayerSwitch() end
    end
    relogging = false
    buildScene()
    ShutdownLoadingScreen()
    ShutdownLoadingScreenNui()
    BusyspinnerOff()
    showCharacters()
    DoScreenFadeIn(200)
end
AddEventHandler('ox_multicharacter:select', startSelection)
CreateThread(function()
    local player = exports.ox_core:GetPlayer()
    if not player or not player.userId or receivedSelection then return end
    local ok, values = pcall(lib.callback.await, 'ox_multicharacter:resume', false)
    if ok and values and not receivedSelection then startSelection(values) end
end)
RegisterNetEvent('ox:setActiveCharacter', function(character)
    if source == '' or not selecting then return end
    local x, y, z = tonumber(character.x), tonumber(character.y), tonumber(character.z)
    local coords = not character.isNew and x and y and z and vector4(x, y, z, tonumber(character.heading) or 0.0) or spawn
    spawning = true
    selecting = false
    hideCharacters()
    MulticharacterScene:Destroy()
    loadSpawn(coords)
    BusyspinnerOff()
    DoScreenFadeIn(200)
end)
AddEventHandler('ox:playerLoaded', function()
    if not spawning then return end
    spawning = false
    BusyspinnerOff()
end)
AddEventHandler('onClientResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    MulticharacterScene:Destroy()
    if creating then lib.closeInputDialog() end
    if not selecting and not spawning then return end
    hideCharacters()
    if relogging and IsPlayerSwitchInProgress() then StopPlayerSwitch() end
    if spawning then FreezeEntityPosition(PlayerPedId(), false) end
    DoScreenFadeIn(0)
end)
