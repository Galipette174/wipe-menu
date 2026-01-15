local ESX = exports['es_extended']:getSharedObject()

-- =========================
-- Helpers
-- =========================
local function isAdmin(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return false end
    local group = xPlayer.getGroup()
    return Config.AllowedGroups[group] == true
end

ESX.RegisterServerCallback('wipe:canOpen', function(source, cb)
    cb(isAdmin(source))
end)

local function nowISO()
    return os.date('!%Y-%m-%dT%H:%M:%SZ')
end

local function extractTables(queries)
    local t = {}
    for _, item in ipairs(queries) do
        local q = string.upper(item.q)
        local tbl = string.match(q, 'DELETE%s+FROM%s+([%w_]+)') or string.match(q, 'UPDATE%s+([%w_]+)%s+SET')
        if tbl then
            t[#t+1] = string.lower(tbl)
        end
    end
    return t
end

-- ========== Discord Log ==========
local function sendDiscordLog(title, fields)
    if not Config.DiscordWebhook or Config.DiscordWebhook == '' or Config.DiscordWebhook == 'TON_WEBHOOK_ICI' then
        return
    end

    local embed = {
        {
            title = title,
            color = Config.DiscordColor or 15158332,
            fields = fields,
            footer = { text = ('%s | %s'):format(os.date('%Y-%m-%d %H:%M:%S'), nowISO()) }
        }
    }

    PerformHttpRequest(Config.DiscordWebhook, function() end, 'POST',
        json.encode({
            username = Config.DiscordName or 'Wipe Logs',
            avatar_url = (Config.DiscordAvatar and Config.DiscordAvatar ~= '') and Config.DiscordAvatar or nil,
            embeds = embed
        }),
        { ['Content-Type'] = 'application/json' }
    )
end

-- =========================
-- Online players list
-- =========================
lib.callback.register('wipe:getOnlinePlayers', function(source)
    if not isAdmin(source) then return {} end

    local list = {}
    for _, id in ipairs(GetPlayers()) do
        local sid = tonumber(id)
        local x = ESX.GetPlayerFromId(sid)
        if x then
            list[#list+1] = {
                id = sid,
                name = GetPlayerName(id),
                identifier = x.identifier
            }
        end
    end
    table.sort(list, function(a,b) return a.id < b.id end)
    return list
end)

-- =========================
-- Offline search by RP name
-- =========================
local cachedNameMode = nil
local cachedUserCols = nil

local function getDbName()
    return MySQL.scalar('SELECT DATABASE()')
end

local function loadUserColumns()
    if cachedUserCols then return cachedUserCols end
    local db = getDbName()
    if not db then return {} end
    local cols = MySQL.query([[
        SELECT COLUMN_NAME
        FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = ? AND TABLE_NAME = 'users'
    ]], { db }) or {}
    local map = {}
    for _, row in ipairs(cols) do
        map[row.COLUMN_NAME] = true
    end
    cachedUserCols = map
    return map
end

local function detectNameMode()
    if cachedNameMode then return cachedNameMode end
    local cols = loadUserColumns()
    if cols.firstname and cols.lastname then
        cachedNameMode = 'firstname_lastname'
    elseif cols.name then
        cachedNameMode = 'name'
    else
        cachedNameMode = 'unknown'
    end
    return cachedNameMode
end

lib.callback.register('wipe:searchByRPName', function(source, rpName)
    if not isAdmin(source) then return {} end
    if type(rpName) ~= 'string' or #rpName < 2 then return {} end

    local mode = detectNameMode()
    local like = ('%%%s%%'):format(rpName)

    if mode == 'firstname_lastname' then
        return MySQL.query(([[
            SELECT identifier,
                   CONCAT(firstname, ' ', lastname) AS rpname
            FROM users
            WHERE CONCAT(firstname, ' ', lastname) LIKE ?
            LIMIT %d
        ]]):format(Config.SearchLimit or 10), { like }) or {}
    elseif mode == 'name' then
        return MySQL.query(([[
            SELECT identifier,
                   name AS rpname
            FROM users
            WHERE name LIKE ?
            LIMIT %d
        ]]):format(Config.SearchLimit or 10), { like }) or {}
    end

    return {}
end)

-- =========================
-- Wipe runners
-- =========================
local function runQueries(queries, identifier)
    for _, item in ipairs(queries) do
        MySQL.update(item.q, { identifier })
    end
end

local function buildSoftUserUpdate(identifier)
    local cols = loadUserColumns()
    local sets, params = {}, {}

    if cols.job then
        sets[#sets+1] = 'job = ?'
        params[#params+1] = Config.SoftResetJob.name
    end
    if cols.job_grade then
        sets[#sets+1] = 'job_grade = ?'
        params[#params+1] = Config.SoftResetJob.grade
    end

    if cols.loadout then
        sets[#sets+1] = 'loadout = ?'
        params[#params+1] = '[]'
    end
    if cols.position then
        sets[#sets+1] = 'position = ?'
        params[#params+1] = json.encode({ x = 0.0, y = 0.0, z = 72.0, heading = 0.0 })
    end

    if cols.money then
        sets[#sets+1] = 'money = ?'
        params[#params+1] = Config.DefaultAccounts.money or 0
    end
    if cols.accounts then
        local accounts = {
            bank = Config.DefaultAccounts.bank or 0,
            money = Config.DefaultAccounts.money or 0,
            black_money = Config.DefaultAccounts.black_money or 0
        }
        sets[#sets+1] = 'accounts = ?'
        params[#params+1] = json.encode(accounts)
    end

    if #sets == 0 then return nil, nil end
    local q = ('UPDATE users SET %s WHERE identifier = ?'):format(table.concat(sets, ', '))
    params[#params+1] = identifier
    return q, params
end

local function clearOxInventoryOnline(targetId)
    local ok = pcall(function()
        exports.ox_inventory:ClearInventory(targetId)
    end)
    return ok
end

local function softWipe(identifier, targetIdOnline)
    -- users reset
    local q, params = buildSoftUserUpdate(identifier)
    if q and params then
        MySQL.update(q, params)
    end

    -- ox_inventory
    if targetIdOnline then
        local cleared = clearOxInventoryOnline(targetIdOnline)
        if not cleared then
            MySQL.update('DELETE FROM ox_inventory WHERE owner = ?', { identifier })
        end
    else
        MySQL.update('DELETE FROM ox_inventory WHERE owner = ?', { identifier })
    end

    -- other tables (billing...)
    runQueries(Config.SoftWipeQueries, identifier)
end

local function hardWipe(identifier)
    runQueries(Config.HardWipeQueries, identifier)
end

local function userExists(identifier)
    return MySQL.single('SELECT identifier FROM users WHERE identifier = ? LIMIT 1', { identifier }) ~= nil
end

-- =========================
-- OFFLINE WIPE
-- =========================
RegisterNetEvent('wipe:offline', function(identifier, mode)
    local src = source
    if not isAdmin(src) then return end

    mode = (mode == 'soft' or mode == 'hard') and mode or 'hard'

    if type(identifier) ~= 'string' or #identifier < 10 then
        TriggerClientEvent('wipe:notify', src, 'error', 'Identifier invalide.')
        return
    end

    if not userExists(identifier) then
        TriggerClientEvent('wipe:notify', src, 'error', "Aucun utilisateur trouvé avec cet identifier.")
        return
    end

    local adminName = GetPlayerName(src) or 'Unknown'

    if mode == 'soft' then
        softWipe(identifier, nil)
    else
        hardWipe(identifier)
    end

    local tables = extractTables(mode == 'soft' and Config.SoftWipeQueries or Config.HardWipeQueries)
    if mode == 'soft' then
        tables[#tables+1] = 'users (update/reset)'
        tables[#tables+1] = 'ox_inventory (cleared)'
    end

    sendDiscordLog(('WIPE OFFLINE (%s)'):format(string.upper(mode)), {
        { name = 'Admin', value = ('%s (ID %s)'):format(adminName, src), inline = true },
        { name = 'Mode', value = mode, inline = true },
        { name = 'Identifier', value = identifier, inline = false },
        { name = 'Tables affectées', value = table.concat(tables, '\n'), inline = false },
        { name = 'Timestamp', value = os.date('%Y-%m-%d %H:%M:%S'), inline = true }
    })

    TriggerClientEvent('wipe:notify', src, 'success', ('Wipe OFFLINE %s effectué : %s'):format(mode, identifier))
end)

-- =========================
-- ONLINE WIPE
-- =========================
RegisterNetEvent('wipe:online', function(targetId, mode)
    local src = source
    if not isAdmin(src) then return end

    mode = (mode == 'soft' or mode == 'hard') and mode or 'hard'
    targetId = tonumber(targetId)
    if not targetId then
        TriggerClientEvent('wipe:notify', src, 'error', 'ID invalide.')
        return
    end

    local xTarget = ESX.GetPlayerFromId(targetId)
    if not xTarget then
        TriggerClientEvent('wipe:notify', src, 'error', 'Joueur introuvable / hors ligne.')
        return
    end

    local identifier = xTarget.identifier
    if not identifier then
        TriggerClientEvent('wipe:notify', src, 'error', 'Identifier introuvable.')
        return
    end

    local adminName = GetPlayerName(src) or 'Unknown'
    local targetName = GetPlayerName(targetId) or 'Unknown'

    if mode == 'soft' then
        softWipe(identifier, targetId)
    else
        hardWipe(identifier)
    end

    local tables = extractTables(mode == 'soft' and Config.SoftWipeQueries or Config.HardWipeQueries)
    if mode == 'soft' then
        tables[#tables+1] = 'users (update/reset)'
        tables[#tables+1] = 'ox_inventory (cleared)'
    end

    sendDiscordLog(('WIPE ONLINE (%s)'):format(string.upper(mode)), {
        { name = 'Admin', value = ('%s (ID %s)'):format(adminName, src), inline = true },
        { name = 'Cible', value = ('%s (ID %s)'):format(targetName, targetId), inline = true },
        { name = 'Mode', value = mode, inline = true },
        { name = 'Identifier', value = identifier, inline = false },
        { name = 'Tables affectées', value = table.concat(tables, '\n'), inline = false },
        { name = 'Timestamp', value = os.date('%Y-%m-%d %H:%M:%S'), inline = true }
    })

    DropPlayer(targetId, (Config.KickMessage or 'Ton personnage a été wipe (%s) par un administrateur.'):format(mode))
    TriggerClientEvent('wipe:notify', src, 'success', ('Wipe ONLINE %s effectué : %s (ID %s)'):format(mode, targetName, targetId))
end)
