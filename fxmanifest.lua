fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'hg-multicharacter'
author 'Hirogi Games'
description 'Multi-character system for hg-framework-core: per-character identifiers, selection screen, create/delete/switch'
version '0.1.0'

dependencies {
    'hg-lib',
    'hgpostgresql',
    'hg-framework-core',
}

shared_scripts {
    '@hg-lib/init.lua',
    'config.lua',
}

server_scripts {
    '@hgpostgresql/lib/PostgreSQL.lua',
    'server/main.lua',
}

client_script 'client/main.lua'
