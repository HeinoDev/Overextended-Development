fx_version 'cerulean'
game 'gta5'
description 'Character selection and creation for Ox Core'
dependencies { 'ox_core', 'ox_lib' }
shared_script '@ox_lib/init.lua'
client_scripts { 'scenes/*.lua', 'scene.lua', 'client.lua' }
server_script 'server.lua'

ui_page 'web/index.html'
files { 'web/index.html', 'web/style.css', 'web/app.js', 'web/Roboto-Regular.ttf', 'web/Roboto-Bold.ttf' }
