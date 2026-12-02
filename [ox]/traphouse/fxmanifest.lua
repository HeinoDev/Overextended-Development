fx_version 'cerulean'
game 'gta5'
lua54 'yes'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client/main.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

files {
    'locales/*.json',
    'images/*.png',
    'stream/traphouse_shell.ytyp',
}

data_file 'DLC_ITYP_REQUEST' 'stream/traphouse_shell.ytyp'

ox_lib 'locale'

dependencies {
    '/onesync',
    'ox_core',
    'ox_lib',
    'oxmysql',
    'ox_inventory',
    'ox_target',
    'ox_doorlock',
}
