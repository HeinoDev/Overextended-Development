fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ox_garage'
description 'Public garages for owned vehicles'
version '1.0.0'

shared_scripts { '@ox_lib/init.lua', 'config.lua' }
client_scripts { 'client.lua', 'creator.lua' }
files { 'locales/*.json' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@ox_core/lib/init.lua', 'server.lua' }
dependencies { 'ox_lib', 'ox_core', 'oxmysql', '/onesync' }
