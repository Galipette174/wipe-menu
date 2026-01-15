Five UI - By Galipette - .gg/fiveui
Pour un support merci de rejoindre ce discord : https://discord.gg/fiveui

# wipe_menu (ESX + ox_inventory)

✅ Menu wipe admin (ox_lib + oxmysql + ox_inventory) :
- Liste joueurs ONLINE (soft/hard wipe) + confirmation
- Recherche OFFLINE par nom RP (propose une liste) + confirmation
- Wipe OFFLINE par identifier
- Logs Discord détaillés (admin/cible/mode/tables/timestamp)

## Installation
1) Mets `wipe_menu` dans resources
2) Renseigne ton webhook dans `config.lua`
3) server.cfg :
   ensure ox_lib
   ensure oxmysql
   ensure ox_inventory
   ensure wipe_menu

## Utilisation
- /wipe ou F10

## Soft wipe ox_inventory
- ONLINE : exports.ox_inventory:ClearInventory(playerId) + kick
- OFFLINE : DELETE FROM ox_inventory WHERE owner = identifier
