lib.addRadialItem({
    { id = 'ox_inventory', label = 'Inventory', icon = 'box-open', onSelect = function()
        if GetResourceState('ox_inventory') == 'started' then exports.ox_inventory:openInventory('player') end
    end },
    { id = 'ox_property', label = 'Property', icon = 'house', onSelect = function()
        if GetResourceState('ox_property') == 'started' then ExecuteCommand('property') end
    end },
    { id = 'ox_handsup', label = 'Hands up', icon = 'hands', onSelect = function() ExecuteCommand('handsup') end },
})
