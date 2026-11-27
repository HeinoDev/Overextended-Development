local characters = {}
local selecting = false
local busy = false
local spawn = json.decode(GetConvar('ox:spawnLocation', '[-258.211,-293.077,21.6132,206.0]'))
local showCharacters

local function submit(data, character)
    if busy then return end
    busy = true
    character = character or {}
    local coords = { x = character.x or spawn[1], y = character.y or spawn[2], z = character.z or spawn[3], heading = character.heading or spawn[4] }
    DoScreenFadeOut(200)
    while not IsScreenFadedOut() do Wait(0) end
    RequestCollisionAtCoord(coords.x, coords.y, coords.z)
    SetEntityCoordsNoOffset(cache.ped, coords.x, coords.y, coords.z, false, false, false)
    SetEntityHeading(cache.ped, coords.heading or 0)
    local ok, result = pcall(lib.callback.await, 'ox_multicharacter:select', false, data)
    busy = false
    if not ok or not result then
        DoScreenFadeIn(200)
        lib.notify({ type = 'error', description = 'Unable to load character. Check your details and try again.' })
        showCharacters()
    end
end

local function createCharacter()
    local input = lib.inputDialog('Create character', {
        { type = 'input', label = 'First name', required = true, min = 2, max = 32 },
        { type = 'input', label = 'Last name', required = true, min = 2, max = 32 },
        { type = 'select', label = 'Gender', required = true, options = {
            { value = 'male', label = 'Male' }, { value = 'female', label = 'Female' }, { value = 'non_binary', label = 'Non-binary' },
        } },
        { type = 'date', label = 'Date of birth', required = true, format = 'YYYY-MM-DD', returnString = true, min = '1900-01-01' },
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
            description = 'State ID ' .. tostring(character.stateId or character.charId),
            icon = 'user',
            onSelect = function() submit(character.charId, character) end,
        }
    end
    if #characters < GetConvarInt('ox:characterSlots', 4) then
        options[#options + 1] = { title = 'Create character', icon = 'plus', onSelect = createCharacter }
    end
    lib.registerContext({ id = 'ox_multicharacter', title = 'Your characters', canClose = false, options = options })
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
