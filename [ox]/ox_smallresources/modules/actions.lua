local actions = {}
local current
local loading = false
local blockedControls = { 24, 25, 37, 44, 140, 141, 142, 257 }

function actions.allowed()
    local ped = cache.ped
    local state = LocalPlayer.state
    return not (state.dead or state.isDead or state.cuffed or state.isCuffed or state.invBusy
        or state.invOpen or lib.progressActive() or IsPauseMenuActive()
        or IsEntityDead(ped) or IsPedCuffed(ped) or IsPedRagdoll(ped)
        or IsPedFalling(ped) or IsPedSwimming(ped) or IsPedInAnyVehicle(ped, true))
end

function actions.active(name)
    return current and current.name == name
end

function actions.stop()
    if not current then return end
    local action = current
    current = nil
    action.stop(action.ped)
end

function actions.toggle(action)
    if loading then return end
    if current then
        local same = current == action
        actions.stop()
        if same then return end
    end
    if not actions.allowed() then return end
    action.ped = cache.ped
    current = action
    loading = true
    local ok, err = pcall(action.start, action.ped)
    loading = false
    if not ok then
        if current == action then actions.stop() end
        print(('^1%s: %s^7'):format(action.name, err))
        return
    end
    if current ~= action then return end
    CreateThread(function()
        Wait(0)
        while current == action do
            if cache.ped ~= action.ped or not actions.allowed() then
                actions.stop()
                break
            end
            DisablePlayerFiring(cache.playerId, true)
            for _, control in ipairs(blockedControls) do
                DisableControlAction(0, control, true)
            end
            action.tick(action.ped)
            Wait(0)
        end
    end)
end

AddEventHandler('onClientResourceStop', function(resource)
    if resource == GetCurrentResourceName() then actions.stop() end
end)

return actions
