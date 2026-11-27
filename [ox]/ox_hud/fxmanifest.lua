fx_version 'cerulean'
game 'gta5'

description 'Compact player and vehicle HUD for Ox Core'

dependencies { 'ox_lib', 'ox_core' }

client_scripts {
    '@ox_lib/init.lua',
    'client.lua',
    'minimap.lua',
}

ui_page 'web/dist/index.html'
files { 'web/dist/*' }
