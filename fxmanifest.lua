fx_version 'cerulean'
games { 'gta5', 'gta5enhanced' }
lua54 'yes'
nui_callback_strict_mode 'true'

name 'rs-cargun'
author 'RealitySucksRP'
description 'RS Car Gun - Standalone vehicle launcher with a searchable vehicle selector.'
version '1.0.1'

shared_scripts {
    'config.lua',
}

client_scripts {
    'client/main.lua',
}

server_scripts {
    'server/main.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/rs-logo.webp',
    'html/style.css',
    'html/rs-uiscale.js',
    'html/script.js',
}
