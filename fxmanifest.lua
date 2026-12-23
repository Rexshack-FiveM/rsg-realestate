fx_version 'cerulean'
game 'gta5'
name 'rsg-realestate'
author 'RexShack'
version '1.1.0'
repository 'https://github.com/Rexshack-FiveM/rsg-realestate'
description 'RSG estate agent job for FiveM for GTA V Enhanced: show homes of rsg-housing to players and AI clients, agree a price and earn commission'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua' }
client_scripts { 'client/main.lua', 'client/viewing.lua', 'client/page.lua' }
server_scripts { '@rsg-core/shared/economy.lua', '@rsg-core/shared/employment.lua', 'server/main.lua', 'server/buyers.lua', 'server/viewings.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core', 'rsg-housing' }
