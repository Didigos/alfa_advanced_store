fx_version "cerulean"
game "gta5"
lua54 "yes"

name "alfa_advanced_store"
author "Alfacore"
description "Lojas de departamento: lojas da cidade e de jogadores, caixa com funcionário, estoque, entregas, roubo e painel da staff. vRP, QBCore, Qbox e ESX."
version "1.0.0"

ui_page "web/index.html"

shared_scripts {
    "config/config.lua",
    "shared/locale.lua",
    "locales/*.lua",
}

client_scripts {
    "client/main.lua",
    "client/world.lua",
    "client/shop.lua",
    "client/delivery.lua",
    "client/robbery.lua",
    "client/alarm.lua",
    "client/admin.lua",
}

server_scripts {
    "@oxmysql/lib/MySQL.lua",
    "bridge/custom.lua",
    "bridge/server.lua",
    "server/core.lua",
    "server/shop.lua",
    "server/manage.lua",
    "server/delivery.lua",
    "server/robbery.lua",
    "server/admin.lua",
    "server/api.lua",
    "server/main.lua",
}

files {
    "web/index.html",
    "web/**/*",
    "logo/*",
}

dependencies {
    "oxmysql",
}

-- Asset Escrow: o comprador pode editar estes arquivos
escrow_ignore {
    "config/config.lua",
    "locales/*.lua",
    "bridge/server.lua",
    "bridge/custom.lua",
    "install.sql",
}
