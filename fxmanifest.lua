fx_version 'cerulean'
game 'gta5'
version '1.0.8'
author 'im_hydra'
description 'Prism Advanced Garage'

ui_page 'web/build/index.html'

files {
    'web/build/*.*',
    'web/build/**/*.*',
    'web/build/**/**/*.*',
}

shared_scripts {
    '@ox_lib/init.lua',
    'locales/config_locale.lua',
    'config.lua',
}

server_scripts {
    'server/sv_customize.lua',
    'server/sv_functions.lua',
    'server/sv_keys.lua',
    'server/sv_insurance.lua',
    'server/sv_main.lua',
    'server/sv_callbacks.lua',
    'server/sv_impound.lua',
    'server/sv_parking.lua',
    'server/sv_commands.lua',
    'server/sv_exports.lua',
    'server/sv_housing.lua',
}

client_scripts {
    'client/cl_customize.lua',
    'client/cl_main.lua',
    'client/cl_nui.lua',
    'client/cl_shell.lua',
    'client/cl_keys.lua',
    'client/cl_impound.lua',
    'client/cl_parking.lua',
    'client/cl_exports.lua',
    'client/cl_housing.lua',
}

escrow_ignore {
    'config.lua',
    'locales/config_locale.lua',
    'client/cl_customize.lua',
    'server/sv_customize.lua',
    'client/cl_housing.lua',
    'server/sv_housing.lua',
}

lua54 'yes'
