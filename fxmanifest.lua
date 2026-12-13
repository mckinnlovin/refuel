fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'refuel'
author 'mckinnlovin'
description 'Custom fuel script for FiveM: real pump props, NUI pump menu, jerry cans, notifications.'
version '2.0.0'

ui_page 'html/index.html'

shared_script 'config.lua'

client_scripts {
    'client/functions.lua',
    'client/main.lua',
    'client/jerrycan.lua',
    'client/pumps.lua',
}

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/fonts/*.woff2',
}

exports {
    'GetFuel',
    'SetFuel',
}
