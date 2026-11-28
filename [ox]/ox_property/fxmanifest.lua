fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'ox_property'
description 'Ox housing and property components'
version '1.0.0'
shared_scripts { '@ox_lib/init.lua', '@ox_core/lib/init.lua', 'config.lua', 'shared.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', 'server.lua' }
client_script 'client.lua'
files { 'config.lua' }
dependencies { 'ox_lib', 'ox_core', 'oxmysql', 'ox_target', 'ox_inventory', '/onesync' }
