fx_version 'cerulean'
game 'gta5'

description 'Synchronized dry weather with admin controls'

shared_scripts {
    '@ox_lib/init.lua',
    'shared.lua'
}

client_script 'client.lua'
server_script 'server.lua'

dependency 'ox_lib'
