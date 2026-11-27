 

local function detect()
    if GetResourceState('ND_Core') == 'started' then
        return { name = 'nd', qb = false }
    end
    if GetResourceState('qbx_core') == 'started' then
        return { name = 'qbx', qb = true, aicore = GetResourceState('ai-core') == 'started' }
    end
    if GetResourceState('ox_core') == 'started' then
        return { name = 'ox', qb = false }
    end
    if GetResourceState('qb-core') == 'started' then
        return { name = 'qb', qb = true, core = exports['qb-core']:GetCoreObject() }
    end
    if GetResourceState('es_extended') == 'started' then
        return { name = 'esx', qb = false, core = exports['es_extended']:getSharedObject() }
    end
    return nil
end

local info = detect()

if not info then
    error([[
        ^1CRITICAL ERROR: No supported framework detected!^0
        ^3This resource requires one of the following frameworks:^0
        - QBox (qbx_core)
        - ox_core
        - QBCore (qb-core)
        - ESX (es_extended)
        - ND (ND_Core)

        Please ensure your framework is started before this resource.
    ]])
end

print(('^2[SD-PHONE]^0 Framework detected: ^3%s^0'):format(info.aicore and 'ai-core (qbx bridge)' or info.name))

if info.aicore and IsDuplicityVersion() then
    print([[
^3[SD-PHONE] Running on AI Core.^0
^3Create the phone items and sim_card in the AI Core admin panel (Items): stack size 1, Can be used on.^0
^3AI Core routes its police alerts to the phone MDT. To keep ai-policealert's cards, set the panel's^0
^3dispatch choice to ai-policealert.^0
    ]])
end

if info.name == 'ox' then
    print([[
^3[SD-PHONE] Running on ox_core.^0
^3Set the group types the phone should treat as jobs and gangs in configs/framework.lua.^0
^3Identity, money, jobs, gangs, society balances and offline character name lookups are supported.^0
^3Jail features remain unavailable on ox_core.^0
^3Please report anything wrong at github.com/Samuels-Development/sd-phone/issues^0
    ]])
end

if info.name == 'nd' then
    print([[
^3[SD-PHONE] Running on ND_Core.^0
^3Nothing to configure: ND names its jobs and gangs itself, through the isJob flag on nd_groups.^0
^3Not wired, because ND_Core has no such concept: COMPANY BALANCES (the Services app keeps its^0
^3roster, hiring and boss actions but shows no shared account), ON-DUTY state, and jail features.^0
^3Identity, cash and bank, jobs, gangs, boss grades, the MDT people and vehicle search, Garages,^0
^3Homes and the admin panel all work.^0
^3Please report anything wrong at github.com/Samuels-Development/sd-phone/issues^0
    ]])
end

return info
