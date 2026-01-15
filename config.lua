Config = {}

-- Groupes autorisés
Config.AllowedGroups = {
    superadmin = true,
    admin = true
}

-- Discord webhook (mets ton URL)
Config.DiscordWebhook = 'https://discord.com/api/webhooks/1461148900718022894/oOvw9leTVosT4o6WeWPZJGlIatGU9H7aKxvLruYXNU0yZ1X8rVJBLwuLj4-r5qFLRo8s'
Config.DiscordName = 'Wipe Logs'
Config.DiscordAvatar = '' -- optionnel
Config.DiscordColor = 15158332 -- rouge

-- Combien de résultats max pour la recherche offline par nom RP
Config.SearchLimit = 10

-- =========================
-- WIPE MODES
-- =========================
-- HARD = suppression complète (DELETE)
-- SOFT = reset (argent/job/inventaires...) sans supprimer la ligne users

-- HARD WIPE (supprime les lignes)
Config.HardWipeQueries = {
    { q = 'DELETE FROM users WHERE identifier = ?', param = 'identifier' },
    { q = 'DELETE FROM owned_vehicles WHERE owner = ?', param = 'identifier' },
    { q = 'DELETE FROM addon_inventory_items WHERE owner = ?', param = 'identifier' },
    { q = 'DELETE FROM datastore_data WHERE owner = ?', param = 'identifier' },
    { q = 'DELETE FROM billing WHERE identifier = ?', param = 'identifier' },
}

-- SOFT WIPE (reset)
-- ⚠️ Les schémas ESX varient. Ces requêtes couvrent ESX "classique/legacy" le plus courant.
-- Si ton serveur stocke différemment (ex: accounts, inventory, loadout), adapte ici.
Config.SoftWipeQueries = {
    -- Reset core users (argent/job/loadout/position selon colonnes existantes)
    -- On essaie d'être tolérant: les requêtes qui ciblent des colonnes absentes peuvent échouer.
    -- Pour éviter ça, on détecte les colonnes existantes dans server.lua et on construit la requête.
    -- (donc ici on ne met pas de UPDATE users fixe)

    -- Nettoyage des tables "inventaires/coffres"
    { q = 'DELETE FROM addon_inventory_items WHERE owner = ?', param = 'identifier' },
    { q = 'DELETE FROM datastore_data WHERE owner = ?', param = 'identifier' },

    -- Factures
    { q = 'DELETE FROM billing WHERE identifier = ?', param = 'identifier' },
}

-- Job de reset (souvent unemployed)
Config.SoftResetJob = { name = 'unemployed', grade = 0 }

-- Valeurs par défaut
Config.DefaultAccounts = {
    bank = 0,
    money = 0,
    black_money = 0
}
