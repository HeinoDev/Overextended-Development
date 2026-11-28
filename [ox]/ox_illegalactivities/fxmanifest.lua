fx_version 'cerulean'
game 'gta5'
description 'Garage theft and hands-on vehicle dismantling for Ox Core'
dependencies { 'ox_lib', 'ox_core', 'ox_inventory', 'ox_target' }
shared_scripts { '@ox_lib/init.lua', 'config.lua' }
client_script 'client.lua'
server_script 'server.lua'
ui_page 'web/index.html'
files { 'web/index.html', 'web/style.css', 'web/game.js' }
