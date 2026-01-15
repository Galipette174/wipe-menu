local ESX = exports['es_extended']:getSharedObject()

local function notify(t, msg)
    lib.notify({ type = t, description = msg })
end

local function confirmDialog(title, content)
    local res = lib.alertDialog({
        header = title,
        content = content,
        centered = true,
        cancel = true,
        labels = { confirm = 'Oui', cancel = 'Annuler' }
    })
    return res == 'confirm'
end

local function showOnlinePlayersMenu()
    local players = lib.callback.await('wipe:getOnlinePlayers', false)
    if not players or #players == 0 then
        notify('error', "Aucun joueur en ligne.")
        return
    end

    local options = {}
    for _, p in ipairs(players) do
        options[#options+1] = {
            title = ("[%s] %s"):format(p.id, p.name),
            description = p.identifier or "identifier inconnu",
            icon = 'user',
            onSelect = function()
                lib.registerContext({
                    id = 'wipe_online_actions_' .. p.id,
                    title = ('Actions ONLINE: [%s] %s'):format(p.id, p.name),
                    menu = 'wipe_online_list',
                    options = {
                        {
                            title = '🧠 Soft wipe (reset)',
                            description = 'Reset job/argent + ox_inventory + kick',
                            icon = 'broom',
                            onSelect = function()
                                local ok = confirmDialog(
                                    "⚠️ Confirmation SOFT wipe ONLINE",
                                    ("Tu vas SOFT wipe + kick :\n\nID: %s\nNom: %s\nIdentifier: %s\n\nAction irréversible. Continuer ?")
                                        :format(p.id, p.name, p.identifier or "N/A")
                                )
                                if not ok then return end
                                TriggerServerEvent('wipe:online', p.id, 'soft')
                            end
                        },
                        {
                            title = '🗑️ Hard wipe (delete)',
                            description = 'Suppression complète (DELETE) + kick',
                            icon = 'trash',
                            onSelect = function()
                                local ok = confirmDialog(
                                    "⚠️ Confirmation HARD wipe ONLINE",
                                    ("Tu vas HARD wipe (DELETE) + kick :\n\nID: %s\nNom: %s\nIdentifier: %s\n\nAction irréversible. Continuer ?")
                                        :format(p.id, p.name, p.identifier or "N/A")
                                )
                                if not ok then return end
                                TriggerServerEvent('wipe:online', p.id, 'hard')
                            end
                        }
                    }
                })
                lib.showContext('wipe_online_actions_' .. p.id)
            end
        }
    end

    lib.registerContext({
        id = 'wipe_online_list',
        title = '🟢 Joueurs en ligne',
        menu = 'wipe_admin_menu',
        options = options
    })
    lib.showContext('wipe_online_list')
end

local function showOfflineIdentifierMenu()
    local input = lib.inputDialog('Wipe OFFLINE (identifier)', {
        {
            type = 'input',
            label = 'Identifier',
            placeholder = 'license:xxxx / steam:xxxx',
            required = true
        }
    })
    if not input then return end
    local identifier = input[1]

    lib.registerContext({
        id = 'wipe_offline_id_actions',
        title = 'Actions OFFLINE (identifier)',
        menu = 'wipe_admin_menu',
        options = {
            {
                title = '🧠 Soft wipe (reset)',
                description = 'Reset sans supprimer users',
                icon = 'broom',
                onSelect = function()
                    local ok = confirmDialog(
                        "⚠️ Confirmation SOFT wipe OFFLINE",
                        ("Tu vas SOFT wipe OFFLINE :\n\n%s\n\nAction irréversible. Continuer ?"):format(identifier)
                    )
                    if not ok then return end
                    TriggerServerEvent('wipe:offline', identifier, 'soft')
                end
            },
            {
                title = '🗑️ Hard wipe (delete)',
                description = 'Suppression complète (DELETE)',
                icon = 'trash',
                onSelect = function()
                    local ok = confirmDialog(
                        "⚠️ Confirmation HARD wipe OFFLINE",
                        ("Tu vas HARD wipe (DELETE) OFFLINE :\n\n%s\n\nAction irréversible. Continuer ?"):format(identifier)
                    )
                    if not ok then return end
                    TriggerServerEvent('wipe:offline', identifier, 'hard')
                end
            }
        }
    })
    lib.showContext('wipe_offline_id_actions')
end

local function showOfflineSearchByRPNameMenu()
    local input = lib.inputDialog('Recherche OFFLINE (nom RP)', {
        {
            type = 'input',
            label = 'Nom RP (ex: John Doe)',
            placeholder = 'Tape un nom/prénom (partiel OK)',
            required = true
        }
    })
    if not input then return end
    local rp = input[1]

    local results = lib.callback.await('wipe:searchByRPName', false, rp)
    if not results or #results == 0 then
        notify('error', "Aucun résultat pour ce nom RP.")
        return
    end

    local options = {}
    for _, r in ipairs(results) do
        options[#options+1] = {
            title = r.rpname or '(Nom inconnu)',
            description = ("Identifier: %s"):format(r.identifier),
            icon = 'id-card',
            onSelect = function()
                lib.registerContext({
                    id = 'wipe_offline_search_actions_' .. tostring(r.identifier),
                    title = 'Actions OFFLINE: ' .. (r.rpname or '(Nom inconnu)'),
                    menu = 'wipe_offline_search_results',
                    options = {
                        {
                            title = '🧠 Soft wipe (reset)',
                            description = 'Reset sans supprimer users',
                            icon = 'broom',
                            onSelect = function()
                                local ok = confirmDialog(
                                    "⚠️ Confirmation SOFT wipe OFFLINE",
                                    ("Tu vas SOFT wipe OFFLINE :\n\nNom RP: %s\nIdentifier: %s\n\nAction irréversible. Continuer ?")
                                        :format(r.rpname or "N/A", r.identifier)
                                )
                                if not ok then return end
                                TriggerServerEvent('wipe:offline', r.identifier, 'soft')
                            end
                        },
                        {
                            title = '🗑️ Hard wipe (delete)',
                            description = 'Suppression complète (DELETE)',
                            icon = 'trash',
                            onSelect = function()
                                local ok = confirmDialog(
                                    "⚠️ Confirmation HARD wipe OFFLINE",
                                    ("Tu vas HARD wipe (DELETE) OFFLINE :\n\nNom RP: %s\nIdentifier: %s\n\nAction irréversible. Continuer ?")
                                        :format(r.rpname or "N/A", r.identifier)
                                )
                                if not ok then return end
                                TriggerServerEvent('wipe:offline', r.identifier, 'hard')
                            end
                        }
                    }
                })
                lib.showContext('wipe_offline_search_actions_' .. tostring(r.identifier))
            end
        }
    end

    lib.registerContext({
        id = 'wipe_offline_search_results',
        title = '📌 Résultats recherche',
        menu = 'wipe_admin_menu',
        options = options
    })
    lib.showContext('wipe_offline_search_results')
end

local function openWipeMenu()
    lib.registerContext({
        id = 'wipe_admin_menu',
        title = '🧹 Menu Wipe Admin',
        options = {
            {
                title = '🟢 Liste joueurs ONLINE',
                description = "Choisis un joueur (soft/hard wipe + kick)",
                icon = 'users',
                onSelect = showOnlinePlayersMenu
            },
            {
                title = '🔎 Recherche OFFLINE par nom RP',
                description = "Tape un nom RP → liste de correspondances",
                icon = 'magnifying-glass',
                onSelect = showOfflineSearchByRPNameMenu
            },
            {
                title = '🧾 Wipe OFFLINE par identifier',
                description = "Si tu as déjà license:/steam:",
                icon = 'id-card-clip',
                onSelect = showOfflineIdentifierMenu
            }
        }
    })

    lib.showContext('wipe_admin_menu')
end

RegisterCommand('wipe', function()
    ESX.TriggerServerCallback('wipe:canOpen', function(ok)
        if ok then
            openWipeMenu()
        else
            notify('error', 'Accès refusé (admin uniquement).')
        end
    end)
end)

RegisterKeyMapping('wipe', 'Ouvrir le menu wipe admin', 'keyboard', 'F10')

RegisterNetEvent('wipe:notify', function(t, msg)
    notify(t, msg)
end)
