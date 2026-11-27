 
local framework = require 'bridge.shared.framework'
 
local job       = require 'bridge.server.job'
 
local oxc       = framework.name == 'ox' and require 'bridge.shared.oxcore' or nil
 
local ndc       = framework.name == 'nd' and require 'bridge.shared.ndcore' or nil

local player    = require 'bridge.server.player'
 
local aicore    = framework.aicore and require 'bridge.server.aicore' or nil

local society = {}

local KNOWN = {
    'qb-banking', 'Renewed-Banking', 'qbx_management', 'qb-management',
    'esx_addonaccount', 'esx_society',
}

local resolved, providerName = false, nil

local function provider()
    if not resolved then
        for _, name in ipairs(KNOWN) do
            if GetResourceState(name) == 'started' then providerName = name; break end
        end
        resolved = true
        print(('^2[sd-phone:society]^0 society provider: ^3%s^0'):format(providerName or 'none'))
    end
    return providerName
end

local function try(fn)
    local ok, res = pcall(fn)
    if not ok then return false end
    return res ~= false
end

local function accName(jobName, override)
    return override or ('society_' .. jobName)
end

local function aiAccount(jobName, override)
    if override and exports['ai-core']:GetSharedMoney('job', override, 'bank') ~= nil then return override end
    return jobName
end

function society.available()
    if framework.aicore then return true end

    if framework.name == 'ox' then return true end

    if framework.name == 'nd' then return false end
    return provider() ~= nil
end

function society.getBalance(jobName, override)
    if framework.aicore then

        local balance = exports['ai-core']:GetSharedMoney('job', aiAccount(jobName, override), 'bank')
        return tonumber(balance) or 0
    end
    if framework.name == 'ox' then
        local acc = oxc.groupAccount(override or jobName)
        return (acc and tonumber(acc.balance)) or 0
    end

    local name = provider()
    local acc  = accName(jobName, override)

    if name == 'qb-banking' then
        for _, key in ipairs({ acc, jobName }) do
            local ok, bal = pcall(function() return exports['qb-banking']:GetAccountBalance(key) end)
            if ok and type(bal) == 'number' and bal ~= 0 then return bal end
        end
        local ok, bal = pcall(function() return exports['qb-banking']:GetAccountBalance(acc) end)
        if ok and type(bal) == 'number' then return bal end

    elseif name == 'Renewed-Banking' then
        for _, key in ipairs({ override or jobName, 'society_' .. jobName }) do
            local ok, bal = pcall(function() return exports['Renewed-Banking']:getAccountMoney(key) end)
            if ok and type(bal) == 'number' then return bal end
        end

    elseif name == 'qbx_management' or name == 'qb-management' then
        local ok, bal = pcall(function() return exports[name]:GetAccount(jobName) end)
        if ok and type(bal) == 'number' then return bal end

    elseif name == 'esx_addonaccount' or name == 'esx_society' then
        local bal
        pcall(function()
            TriggerEvent('esx_addonaccount:getSharedAccount', acc, function(account)
                bal = account and account.money or nil
            end)
        end)
        if type(bal) == 'number' then return bal end
    end

    return 0
end

function society.addMoney(jobName, amount, reason, override)
    if framework.aicore then
        return exports['ai-core']:AddSharedMoney('job', aiAccount(jobName, override), 'bank',
            math.floor(amount), reason or 'Phone society deposit') == true
    end
    if framework.name == 'ox' then
        local acc = oxc.groupAccount(override or jobName)
        if not acc then return false end
        return oxc.accountCall(acc.accountId, 'addBalance',
            { amount = amount, message = reason or 'Phone society deposit' }) ~= false
    end

    local name = provider()
    if not name then return false end
    local acc = accName(jobName, override)
    reason = reason or 'Phone society deposit'

    if name == 'qb-banking' then
        return try(function() return exports['qb-banking']:AddMoney(acc, amount, reason) end)
    elseif name == 'Renewed-Banking' then
        return try(function() return exports['Renewed-Banking']:addAccountMoney(override or jobName, amount) end)
    elseif name == 'qbx_management' or name == 'qb-management' then
        return try(function() return exports[name]:AddMoney(jobName, amount) end)
    elseif name == 'esx_addonaccount' or name == 'esx_society' then
        local done = false
        pcall(function()
            TriggerEvent('esx_addonaccount:getSharedAccount', acc, function(account)
                if account then account.addMoney(amount); done = true end
            end)
        end)
        return done
    end
    return false
end

function society.removeMoney(jobName, amount, reason, override)
    if framework.aicore then
        return exports['ai-core']:RemoveSharedMoney('job', aiAccount(jobName, override), 'bank',
            math.floor(amount), reason or 'Phone society withdrawal') == true
    end
    if framework.name == 'ox' then
        local acc = oxc.groupAccount(override or jobName)
        if not acc then return false end
         
        return oxc.accountCall(acc.accountId, 'removeBalance',
            { amount = amount, overdraw = false, message = reason or 'Phone society withdrawal' }) ~= false
    end

    local name = provider()
    if not name then return false end
    local acc = accName(jobName, override)
    reason = reason or 'Phone society withdrawal'

    if name == 'qb-banking' then
        return try(function() return exports['qb-banking']:RemoveMoney(acc, amount, reason) end)
    elseif name == 'Renewed-Banking' then
        return try(function() return exports['Renewed-Banking']:removeAccountMoney(override or jobName, amount) end)
    elseif name == 'qbx_management' or name == 'qb-management' then
        return try(function() return exports[name]:RemoveMoney(jobName, amount) end)
    elseif name == 'esx_addonaccount' or name == 'esx_society' then
        local done = false
        pcall(function()
            TriggerEvent('esx_addonaccount:getSharedAccount', acc, function(account)
                if account and (tonumber(account.money) or 0) >= amount then
                    account.removeMoney(amount)
                    done = true
                end
            end)
        end)
        return done
    end
    return false
end

function society.getGrades(jobName)
    local out = {}

    if framework.name == 'ox' then

        local def = oxc.group(jobName)
        local grades = def and def.grades
        if type(grades) == 'table' then
            for level, label in ipairs(grades) do
                out[#out + 1] = { level = level, label = label or ('Grade ' .. level) }
            end
        end
        return out
    end

    if framework.name == 'nd' then
         
        local def = ndc.group(jobName)
        local ranks = def and def.ranksData
        if type(ranks) == 'table' then
            for weight, rank in pairs(ranks) do
                local lvl = tonumber(weight) or 0
                out[#out + 1] = { level = lvl, label = (type(rank) == 'table' and rank.label) or ('Grade ' .. lvl) }
            end
        end
        table.sort(out, function(a, b) return a.level < b.level end)
        return out
    end

    if framework.qb then
        local def
        if framework.name == 'qbx' then
            pcall(function() def = exports.qbx_core:GetJob(jobName) end)
        end
        if not def and framework.core and framework.core.Shared and framework.core.Shared.Jobs then
            def = framework.core.Shared.Jobs[jobName]
        end
        if not def then
            pcall(function() def = exports.qbx_core:GetJob(jobName) end)
        end
        if def and type(def.grades) == 'table' then
            for level, g in pairs(def.grades) do
                local lvl = tonumber(level) or 0
                out[#out + 1] = { level = lvl, label = (type(g) == 'table' and g.name) or ('Grade ' .. lvl) }
            end
        end

    elseif framework.name == 'esx' then
        local ok, rows = pcall(function()
            return MySQL.query.await(
                'SELECT grade, label FROM job_grades WHERE job_name = ? ORDER BY grade ASC', { jobName })
        end)
        if ok and type(rows) == 'table' then
            for _, r in ipairs(rows) do
                out[#out + 1] = { level = tonumber(r.grade) or 0, label = r.label or ('Grade ' .. tostring(r.grade)) }
            end
        end
    end

    table.sort(out, function(a, b) return a.level < b.level end)
    return out
end

function society.gradeLabel(jobName, level)
    for _, g in ipairs(society.getGrades(jobName)) do
        if g.level == level then return g.label end
    end
    return 'Grade ' .. tostring(level or 0)
end

function society.listEmployees(jobName)
    local out = {}

    if framework.name == 'ox' then
        local ok, rows = pcall(function()
            return MySQL.query.await([[
                SELECT cg.charId, cg.grade, c.firstName, c.lastName
                FROM character_groups cg
                JOIN characters c ON c.charId = cg.charId
                WHERE cg.name = ? AND c.deleted IS NULL
            ]], { jobName })
        end)
        if ok and type(rows) == 'table' then
            for _, r in ipairs(rows) do
                out[#out + 1] = {
                    citizenid = tostring(r.charId),
                    name      = ('%s %s'):format(r.firstName or '', r.lastName or ''),
                    grade     = tonumber(r.grade) or 0,
                }
            end
        end
        return out
    end

    if framework.name == 'nd' then

        local ok, rows = pcall(function()
            return MySQL.query.await([[
                SELECT charid, firstname, lastname,
                       JSON_EXTRACT(`groups`, CONCAT('$."', ?, '".rank')) AS rank
                FROM nd_characters
                WHERE JSON_CONTAINS_PATH(`groups`, 'one', CONCAT('$."', ?, '"'))
                  AND deleted_at IS NULL
            ]], { jobName, jobName })
        end)
        if ok and type(rows) == 'table' then
            for _, r in ipairs(rows) do
                local cid  = tostring(r.charid)
                local name = ('%s %s'):format(r.firstname or '', r.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
                out[#out + 1] = {
                    citizenid = cid,
                    name      = name ~= '' and name or cid,
                    grade     = tonumber(r.rank) or 0,
                }
            end
        end
        return out
    end

    if aicore then
         
        for _, m in ipairs(aicore.jobMembers(jobName)) do
            local name = ('%s %s'):format(m.firstname or '', m.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
            out[#out + 1] = {
                citizenid = m.citizenid,
                name      = name ~= '' and name or m.citizenid,
                grade     = tonumber(m.grade) or 0,
            }
        end
        return out
    end

    if framework.qb then
        local ok, rows = pcall(function()
            return MySQL.query.await([[
                SELECT citizenid, charinfo, job FROM players
                WHERE JSON_UNQUOTE(JSON_EXTRACT(job, '$.name')) = ?
            ]], { jobName })
        end)
        if ok and type(rows) == 'table' then
            for _, r in ipairs(rows) do
                local name, grade = r.citizenid, 0
                local okc, ci = pcall(json.decode, r.charinfo)
                if okc and type(ci) == 'table' then
                    name = ('%s %s'):format(ci.firstname or '', ci.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
                end
                local okj, jb = pcall(json.decode, r.job)
                if okj and type(jb) == 'table' and jb.grade then grade = tonumber(jb.grade.level) or 0 end
                out[#out + 1] = { citizenid = r.citizenid, name = name ~= '' and name or r.citizenid, grade = grade }
            end
        end

    elseif framework.name == 'esx' then
        local ok, rows = pcall(function()
            return MySQL.query.await([[
                SELECT identifier, firstname, lastname, job_grade FROM users WHERE job = ?
            ]], { jobName })
        end)
        if ok and type(rows) == 'table' then
            for _, r in ipairs(rows) do
                local name = ('%s %s'):format(r.firstname or '', r.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
                out[#out + 1] = {
                    citizenid = r.identifier,
                    name      = name ~= '' and name or r.identifier,
                    grade     = tonumber(r.job_grade) or 0,
                }
            end
        end
    end

    return out
end

function society.namesByCids(cids)
    local out = {}
    if not cids or #cids == 0 then return out end
    if aicore then return aicore.names(cids) end
    if framework.name == 'ox' then
        local ok, names = pcall(require('bridge.server.records').namesFor, cids)
        return ok and names or out
    end

    local placeholders = {}
    for i = 1, #cids do placeholders[i] = '?' end
    local inClause = table.concat(placeholders, ',')

    if framework.qb then
        local ok, rows = pcall(function()
            return MySQL.query.await(('SELECT citizenid, charinfo FROM players WHERE citizenid IN (%s)'):format(inClause), cids)
        end)
        if ok and type(rows) == 'table' then
            for _, r in ipairs(rows) do
                local name = r.citizenid
                local okc, ci = pcall(json.decode, r.charinfo)
                if okc and type(ci) == 'table' then
                    local n = ('%s %s'):format(ci.firstname or '', ci.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
                    if n ~= '' then name = n end
                end
                out[r.citizenid] = name
            end
        end
    elseif framework.name == 'esx' then
        local ok, rows = pcall(function()
            return MySQL.query.await(('SELECT identifier, firstname, lastname FROM users WHERE identifier IN (%s)'):format(inClause), cids)
        end)
        if ok and type(rows) == 'table' then
            for _, r in ipairs(rows) do
                local n = ('%s %s'):format(r.firstname or '', r.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
                out[r.identifier] = n ~= '' and n or r.identifier
            end
        end
    elseif framework.name == 'nd' then
        local ids = {}
        for i = 1, #cids do ids[i] = tonumber(cids[i]) end
        local ok, rows = pcall(function()
            return MySQL.query.await(('SELECT charid, firstname, lastname FROM nd_characters WHERE charid IN (%s)'):format(inClause), ids)
        end)
        if ok and type(rows) == 'table' then
            for _, r in ipairs(rows) do
                local cid = tostring(r.charid)
                local n = ('%s %s'):format(r.firstname or '', r.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
                out[cid] = n ~= '' and n or cid
            end
        end
    end

    return out
end

function society.dropMembership(targetCid, jobName)
    if not aicore then return false end
    local charId = aicore.charId(targetCid)
    if not charId then return false end
    return aicore.succeeded(aicore.await('RemoveOfflineJob', charId, jobName))
end

function society.hire(jobName, targetCid, grade)
    local src = player.getSourceByRealIdentifier(targetCid)
    if not src then return false end
    return job.set(src, jobName, grade or 0) == true
end

function society.fire(targetCid, unemployedJob, fromJob)
    if framework.aicore then
        if not fromJob then return false end
        return society.dropMembership(targetCid, fromJob)
    end
    local src = player.getSourceByRealIdentifier(targetCid)
    if not src then return false end
    if framework.name == 'ox' or framework.name == 'nd' then
        if not fromJob then return false end
        return job.leave(src, fromJob) == true
    end
    return job.set(src, unemployedJob, 0) == true
end

return society
