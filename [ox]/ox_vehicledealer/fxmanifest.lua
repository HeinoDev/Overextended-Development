fx_version('cerulean')
use_experimental_fxv2_oal('yes')
lua54('yes')
game('gta5')

name('ox_vehicledealer')
version('0.7.2')
description('Vehicle Dealer')
license('GPL-3.0-or-later')
author('overextended')
repository('https://github.com/overextended/ox_vehicledealer')

dependencies({
    '/server:5104',
    '/onesync',
    'ox_core',
    'ox_lib',
    'oxmysql',
    'ox_property',
})

shared_scripts({
    '@ox_lib/init.lua',
    'shared.lua',
})

client_scripts({
    '@ox_core/lib/init.lua',
    'client/main.lua',
    'client/import.lua',
    'client/catalog.lua',
    'client/creator.lua',
    'client/showroom.lua',
    'client/vehicleYard.lua',
})

server_scripts({
    '@oxmysql/lib/MySQL.lua',
    '@ox_core/lib/init.lua',
    'server/main.lua',
    'server/import.lua',
    'server/showroom.lua',
    'server/vehicleYard.lua',
    'server/catalog.lua',
})

ui_page('web/build/index.html')

files({
    'web/build/index.html',
    'web/build/**/*',
    'locales/*.json',
    'data/**',
})

ox_property_data('/data/devin_weston_aircraft.lua')
ox_property_data('/data/mosley_auto_service.lua')
ox_property_data('/data/premium_deluxe_motorsport.lua')
ox_property_data('/data/puerto_del_sol_pegasus.lua')
ox_property_data('/data/terminal.lua')
