local characters = {}
local selecting = false
local busy = false
local creating = false
local sceneOrder = { 'observatory' }
local spawnIndex = GetResourceKvpInt('spawnIndex') % #sceneOrder + 1
local spawn
local pendingSpawn
local selectedSlot = 1
local showCharacters
local function buildScene()
    local count = #characters
    if count < GetConvarInt('ox:characterSlots', 4) then count = count + 1 end
    MulticharacterScene:Build(sceneOrder[spawnIndex], math.max(1, count), characters)
end
local function loadSpawn(coords)
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, true)
    RequestCollisionAtCoord(coords[1], coords[2], coords[3])
    SetEntityCoordsNoOffset(ped, coords[1], coords[2], coords[3], false, false, false)
    SetEntityHeading(ped, coords[4])
    local interior = GetInteriorAtCoords(coords[1], coords[2], coords[3])
    if interior ~= 0 then
        PinInteriorInMemory(interior)
        RefreshInterior(interior)
    end
    local deadline = GetGameTimer() + 10000
    while GetGameTimer() < deadline do
        RequestCollisionAtCoord(coords[1], coords[2], coords[3])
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
    local definition = MulticharacterScene.slots[slot]
    if not definition then return false end
    selectedSlot = slot
    MulticharacterScene:Focus(slot)
    local coords = definition.ped
    spawn = { coords.x, coords.y, coords.z, coords.w }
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
    loadSpawn(spawn)
    local ok, result = pcall(lib.callback.await, 'ox_multicharacter:select', false, data)
    busy = false
    if ok and result then
        SetResourceKvpInt('spawnIndex', spawnIndex)
    end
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
AddEventHandler('ox_multicharacter:select', function(values)
    characters = values or {}
    selecting = true
    busy = false
    creating = false
    selectedSlot = 1
    pendingSpawn = nil
    spawnIndex = GetResourceKvpInt('spawnIndex') % #sceneOrder + 1
    local first = OxCharacterScenes[sceneOrder[spawnIndex]]
    local coords = first.slots and first.slots[1].ped or vector4(-425.5, 1123.5, 325.9, 345.0)
    loadSpawn({ coords.x, coords.y, coords.z, coords.w })
    buildScene()
    showCharacters()
    DoScreenFadeIn(200)
end)
RegisterNetEvent('ox:setActiveCharacter', function(character)
    if source == '' or not selecting then return end
    local x, y, z = tonumber(character.x), tonumber(character.y), tonumber(character.z)
    local coords = x and y and z and { x, y, z, tonumber(character.heading) or 0.0 } or spawn
    pendingSpawn = coords
    selecting = false
    hideCharacters()
    MulticharacterScene:Destroy()
    loadSpawn(coords)
    CreateThread(function()
        while pendingSpawn do
            BusyspinnerOff()
            DrawRect(0.5, 0.5, 1.0, 1.0, 0, 0, 0, 255)
            Wait(0)
        end
    end)
    DoScreenFadeIn(300)
end)
AddEventHandler('ox:playerLoaded', function()
    if not pendingSpawn then return end
    DoScreenFadeOut(0)
    BusyspinnerOff()
    local coords = pendingSpawn
    pendingSpawn = nil
    loadSpawn(coords)
    FreezeEntityPosition(PlayerPedId(), false)
    ExecuteCommand('wakeup')
end)
AddEventHandler('onClientResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    MulticharacterScene:Destroy()
    if not selecting then return end
    hideCharacters()
    SetNuiFocus(false, false)
    FreezeEntityPosition(cache.ped, false)
    DoScreenFadeIn(0)
end)
