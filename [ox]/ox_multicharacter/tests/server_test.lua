local selectCharacter, received
local player, fail = {}, false
lib = {
    callback = { register = function(_, callback) selectCharacter = callback end },
    print = { error = function() end },
}
exports = { ox_core = {
    GetPlayer = function() return player end,
    CallPlayer = function(_, source, method, data)
        assert(source == 1 and method == 'setActiveCharacter')
        if fail then error('load failed') end
        received = data
        return { charId = 1 }
    end,
} }
function AddEventHandler() end
dofile('server.lua')
local function create(date)
    return selectCharacter(1, { firstName = ' Anna ', lastName = 'Jensen', gender = 'female', date = date })
end
assert(create('2000-02-29'))
assert(type(received.date) == 'number')
assert(os.date('!%Y-%m-%d', received.date / 1000) == '2000-02-29')
assert(received.firstName == 'Anna' and received.gender == 'female')
assert(not create('2001-02-29'))
assert(not create('2000-13-01'))
assert(not create('invalid'))
assert(not create('2999-01-01'))
assert(selectCharacter(1, 42) and received == 42)
assert(not selectCharacter(1, -1))
assert(not selectCharacter(1, 1.5))
player.charId = 42
assert(not selectCharacter(1, 42))
player.charId = nil
fail = true
assert(not selectCharacter(1, 42))
fail = false
assert(selectCharacter(1, 42))
print('Date conversion, validation, existing selection and failure recovery passed')
