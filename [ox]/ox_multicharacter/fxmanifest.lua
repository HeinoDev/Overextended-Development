fx_version 'cerulean'

game 'gta5'

description 'Character selection and creation for Ox Core'

dependencies { 'ox_core', 'ox_lib', 'oxmysql' }

shared_script '@ox_lib/init.lua'

client_scripts { 'scenes/newspaper.lua', 'scene.lua', 'client.lua' }

server_script 'server.lua'

ui_page 'web/dist/index.html'

files { 'web/dist/**/*' }
