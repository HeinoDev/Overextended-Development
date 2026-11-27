local characters = {}
local selecting = false
local busy = false
local spawns = {
    {-909.45, -437.29, 120.2, 59.22},
    {998.65, -3170.12, -34.08, 6.44},
    {-1665.8, 494.66, 128.88, 359.54},
    {-75.0, -818.5, 326.2, 180.0},
}
local spawnIndex = GetResourceKvpInt('spawnIndex') % #spawns + 1
local spawn = spawns[spawnIndex]
local showCharacters

local function submit(data, character)
    if busy then return end
    busy = true
    character = character or {}
    local coords = { x = spawn[1], y = spawn[2], z = spawn[3], heading = spawn[4] }
    DoScreenFadeOut(200)
    while not IsScreenFadedOut() do Wait(0) end
    RequestCollisionAtCoord(coords.x, coords.y, coords.z)
    SetEntityCoordsNoOffset(cache.ped, coords.x, coords.y, coords.z, false, false, false)
    SetEntityHeading(cache.ped, coords.heading or 0)
    local ok, result = pcall(lib.callback.await, 'ox_multicharacter:select', false, data)
    busy = false
    if ok and result then
        SetResourceKvpInt('spawnIndex', spawnIndex)
        spawnIndex = spawnIndex % #spawns + 1
        spawn = spawns[spawnIndex]
    end
    if not ok or not result then
        DoScreenFadeIn(200)
        lib.notify({ type = 'error', description = 'Kunne ikke indlæse karakteren. Kontrollér dine oplysninger og prøv igen.' })
        showCharacters()
    end
end

local function createCharacter()
    local input = lib.inputDialog('Opret karakter', {
        { type = 'input', label = 'Fornavn', required = true, min = 2, max = 32 },
        { type = 'input', label = 'Efternavn', required = true, min = 2, max = 32 },
        { type = 'select', label = 'Køn', required = true, options = {
            { value = 'male', label = 'Mand' }, { value = 'female', label = 'Kvinde' }, { value = 'non_binary', label = 'Nonbinær' },
        } },
        { type = 'date', label = 'Fødselsdato', required = true, format = 'YYYY-MM-DD', returnString = true, min = '1900-01-01' },
    })
    if not input then return showCharacters() end
    submit({ firstName = input[1], lastName = input[2], gender = input[3], date = input[4] })
end

showCharacters = function()
    if not selecting then return end
    local options = {}
    for _, character in ipairs(characters) do
        options[#options + 1] = {
            title = character.firstName .. ' ' .. character.lastName,
            description = 'Karakter-ID ' .. tostring(character.stateId or character.charId),
            icon = 'user',
            onSelect = function() submit(character.charId, character) end,
        }
    end
    if #characters < GetConvarInt('ox:characterSlots', 4) then
        options[#options + 1] = { title = 'Opret karakter', icon = 'plus', onSelect = createCharacter }
    end
    lib.registerContext({ id = 'ox_multicharacter', title = 'Dine karakterer', canClose = false, options = options })
    lib.showContext('ox_multicharacter')
end

AddEventHandler('ox_multicharacter:select', function(values)
    characters = values or {}
    selecting = true
    busy = false
    FreezeEntityPosition(cache.ped, true)
    DoScreenFadeIn(200)
    showCharacters()
end)

RegisterNetEvent('ox:setActiveCharacter', function()
    if source == '' or not selecting then return end
    selecting = false
    lib.hideContext(false)
    DoScreenFadeIn(300)
end)

AddEventHandler('onClientResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() or not selecting then return end
    lib.hideContext(false)
    SetNuiFocus(false, false)
    FreezeEntityPosition(cache.ped, false)
    DoScreenFadeIn(0)
end)
