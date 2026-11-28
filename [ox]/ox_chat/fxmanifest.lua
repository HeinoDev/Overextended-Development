fx_version 'cerulean'
game 'gta5'
description 'Minimal theme for FiveM chat'
dependency 'chat'
dependency 'ox_core'
client_script 'client.lua'
server_script 'server.lua'
files { 'chat.css', 'chat.js' }
chat_theme 'ox_chat' {
    styleSheet = 'chat.css',
    script = 'chat.js',
}
