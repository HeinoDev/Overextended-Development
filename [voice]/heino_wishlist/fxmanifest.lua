fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'heino_wishlist'
author 'Heino'
version '1.0.0'
description 'Danish wishlists for sd-phone'
shared_script '@ox_lib/init.lua'
client_script 'client.lua'
server_scripts { '@oxmysql/lib/MySQL.lua', 'server.lua' }
ui_page 'ui/dist/index.html'
files { 'ui/dist/**/*' }
dependencies { 'sd-phone', 'ox_lib', 'oxmysql' }
