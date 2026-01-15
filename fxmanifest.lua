fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'wipe_menu'
description 'Admin Wipe Menu (ox_inventory + offline search + discord logs + online list + confirmation + soft/hard wipe)'
version '3.1.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua'
}

client_script 'client.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server.lua'
}
