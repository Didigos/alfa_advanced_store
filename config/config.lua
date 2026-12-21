Config = {}

-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · configuração
-- Lojas, produtos, preços, locais, donos, caixa, entregas e roubo são feitos no painel da staff (/lojasadmin) e ficam no banco.
-- Aqui ficam as integrações com a sua base e os valores de fábrica.
-----------------------------------------------------------------------------------------------------------------------------------------
Config.Framework = "auto"   -- "auto" | "vrp" | "qbcore" | "qbox" | "esx" | "custom" (base própria: preencha bridge/custom.lua)
Config.Inventory = "auto"   -- "auto" (usa ox_inventory se estiver ligado) | "ox_inventory" | "framework"
Config.Locale = "pt-BR"     -- arquivo de locales/ (pt-BR, en)
Config.Currency = "R$"      -- símbolo do dinheiro nas telas

-- nome e logo que aparecem no tablet. Logo: caminho de uma imagem (ex: "nui://alfa_advanced_store/logo/claro.png").
-- Sem logo, aparece o nome. "light" = tema claro, "dark" = tema escuro.
Config.Brand = { name = "Lojas da cidade", logo = { light = "", dark = "" } }

-----------------------------------------------------------------------------------------------------------------------------------------
-- COMANDOS E TECLAS
-----------------------------------------------------------------------------------------------------------------------------------------
Config.AdminCommand = "lojasadmin"     -- painel da staff
Config.ManageCommand = "minhaloja"     -- tablet do dono e dos funcionários
Config.InteractKey = 38                -- E: abrir a loja, caixa, entregar caixa, roubar
Config.InteractDistance = 2.0
Config.DrawDistance = 25.0             -- distância para criar o NPC e mostrar o aviso

-- quem abre o painel da staff: qualquer um com a ace abaixo, ou o grupo de staff da sua base
Config.Admin = {
    ace = "alfa_advanced_store.admin",   -- add_ace group.admin alfa_advanced_store.admin allow
    vrpGroup = "Admin", vrpLevel = 2,     -- vRP
    qbPermissions = { "admin", "god" },   -- QBCore / Qbox
    esxGroups = { "admin", "superadmin" },-- ESX
}

-----------------------------------------------------------------------------------------------------------------------------------------
-- DINHEIRO
-----------------------------------------------------------------------------------------------------------------------------------------
Config.VrpMoneyItem = "dollars"        -- vRP: dinheiro na mochila
Config.VrpDirtyItem = "dollarsz"       -- vRP: dinheiro sujo (recompensa de roubo). nil = dinheiro limpo
Config.DirtyAccount = "black_money"    -- ESX: conta do dinheiro sujo. QBCore/Qbox: item "markedbills" (abaixo)
Config.QbDirtyItem = "markedbills"
Config.CardItem = "creditcard"         -- pagamento "Cartão": exige este item na mochila e cobra do banco. nil = não exige

-- para onde vai o imposto de cada venda das lojas de jogador. Padrão: some da economia (sumidouro).
-- Troque para mandar para o cofre do governo, por exemplo: exports.alfa_orgs:AddBalance("Governo", amount, "Imposto")
function Config.PayTax(amount, shop)
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- POLÍCIA (roubo)
-----------------------------------------------------------------------------------------------------------------------------------------
-- grupos que contam como polícia em serviço (vRP: HasService; QBCore/Qbox: job + onduty; ESX: job)
Config.PoliceGroups = { "Police" }
Config.PoliceJobs = { "police", "sheriff" }

-- alerta de roubo. Padrão: NotifyPush (o evento que os scripts de roubo antigos usam) para os policiais em serviço.
-- Use o seu dispatch aqui, se tiver um. coords = vector3, shop = { id, name }, kind = "register" | "safe"
function Config.PoliceAlert(coords, shop, kind, sources)
    local text = (kind == "safe" and "Cofre arrombado" or "Caixa registradora") .. " · " .. shop.name
    for _, source in ipairs(sources) do
        TriggerClientEvent("NotifyPush", source, { code = 31, title = "Roubo à loja", text = text, x = coords.x, y = coords.y, z = coords.z, time = "Agora", blipColor = 1 })
    end
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- ATACADISTA (de onde sai a missão de entrega)
-----------------------------------------------------------------------------------------------------------------------------------------
Config.Wholesale = {
    label = "Atacadista",
    coords = vector4(812.45, -2985.22, 6.02, 87.0),        -- ponto do fornecedor no GPS (no carregamento rápido, pare o veículo aqui)
    blip = { sprite = 478, color = 5 },
    loadTime = 8,                                           -- só no carregamento rápido: segundos da barra
    manualLoad = true,                                      -- true = pega as caixas da pilha e põe no veículo uma a uma; false = barra rápida
    pile = vector4(815.20, -2981.60, 6.02, 87.0),           -- onde ficam as caixas empilhadas para pegar
}

-- marker no chão dos pontos da entrega (fornecedor, pilha de caixas, porta-malas do veículo, doca)
Config.DeliveryMarker = { type = 1, size = 1.2, color = { 45, 127, 197, 140 } }
Config.DeliveryCancelKey = "F7"     -- tecla padrão para desistir da entrega (cada jogador pode trocar em Configurações > Teclas > FiveM)


-- animações da entrega (dicionário, animação, duração em ms). Troque à vontade.
Config.DeliveryAnims = {
    pickupGround = { dict = "pickup_object", clip = "pickup_low", time = 1100 },        -- pegar a caixa da pilha
    putVehicle   = { dict = "mp_common", clip = "givetake1_a", time = 1200 },          -- colocar a caixa no veículo
    takeVehicle  = { dict = "mp_common", clip = "givetake1_b", time = 1200 },          -- tirar a caixa do veículo
    putGround    = { dict = "pickup_object", clip = "putdown_low", time = 1100 },       -- colocar a caixa na doca
    carry        = { dict = "anim@heists@box_carry@", clip = "idle" },                 -- andando com a caixa
}

-- veículos que levam as caixas (o funcionário usa o próprio veículo)
--   models vazio = aceita qualquer carro, e quantas caixas cabem vem da classe abaixo (0 = não aceita)
--   models preenchido = só esses modelos, com quantas caixas cabem em cada, ex.: { speedo = 20, burrito = 15, rumpo = 15 }
-- Se o pedido não couber, o funcionário leva o que cabe e volta ao fornecedor para buscar o resto.
Config.DeliveryVehicles = {
    models = {},
    classes = {
        [0] = 4,    -- compactos
        [1] = 6,    -- sedãs
        [2] = 10,   -- SUVs
        [3] = 4,    -- cupês
        [4] = 4,    -- muscle
        [5] = 3,    -- esportivos clássicos
        [6] = 3,    -- esportivos
        [7] = 2,    -- super
        [8] = 0,    -- motos
        [9] = 8,    -- off-road
        [10] = 30,  -- industriais
        [11] = 12,  -- utilitários
        [12] = 20,  -- vans
        [13] = 0,   -- bicicletas
        [14] = 0,   -- barcos
        [15] = 0,   -- helicópteros
        [16] = 0,   -- aviões
        [17] = 10,  -- serviço
        [18] = 6,   -- emergência
        [19] = 10,  -- militares
        [20] = 30,  -- comerciais (caminhões)
        [21] = 0,   -- trens
    },
}
Config.CrateProp = "prop_cs_cardbox_01"
Config.ItemsPerCrate = 20          -- unidades de produto por caixa (padrão de cada loja; o admin muda por loja)
Config.MissionTime = 30            -- minutos para terminar a entrega

-----------------------------------------------------------------------------------------------------------------------------------------
-- MODELOS DE LOJA (o admin escolhe um ao criar a loja; departamentos e produtos de exemplo vêm daqui)
-- item = nome do item no seu inventário. price = preço de venda, cost = preço de custo no atacadista.
-- Itens que não existem no seu inventário são ignorados ao criar a loja.
-----------------------------------------------------------------------------------------------------------------------------------------
Config.Models = {
    convenience = {
        label = "Conveniência", icon = "store", blip = { sprite = 52, color = 2 }, npc = "mp_m_shopkeep_01",
        departments = { { id = "drinks", name = "Bebidas" }, { id = "food", name = "Lanches" }, { id = "misc", name = "Utilidades" } },
        products = {
            { item = "water", dept = "drinks", price = 4, cost = 2 },
            { item = "cola", dept = "drinks", price = 6, cost = 3 },
            { item = "coffee", dept = "drinks", price = 9, cost = 4 },
            { item = "sandwich", dept = "food", price = 14, cost = 7 },
            { item = "donut", dept = "food", price = 8, cost = 3 },
            { item = "chocolate", dept = "food", price = 6, cost = 2 },
            { item = "cellphone", dept = "misc", price = 600, cost = 400 },
            { item = "radio", dept = "misc", price = 900, cost = 600 },
        },
    },
    market = {
        label = "Mercado", icon = "shopping-cart", blip = { sprite = 52, color = 2 }, npc = "mp_m_shopkeep_01",
        departments = { { id = "drinks", name = "Bebidas" }, { id = "food", name = "Mercearia" }, { id = "hygiene", name = "Higiene" } },
        products = {},
    },
    tools = {
        label = "Ferramentas", icon = "wrench", blip = { sprite = 566, color = 47 }, npc = "s_m_m_lathandy_01",
        departments = { { id = "tools", name = "Ferramentas" }, { id = "repair", name = "Reparo" } },
        products = {},
    },
    pharmacy = {
        label = "Farmácia", icon = "pill", blip = { sprite = 51, color = 1 }, npc = "s_m_m_doctor_01",
        departments = { { id = "meds", name = "Remédios" }, { id = "care", name = "Cuidados" } },
        products = {},
    },
    electronics = {
        label = "Eletrônicos", icon = "smartphone", blip = { sprite = 459, color = 3 }, npc = "a_m_y_business_02",
        departments = { { id = "phones", name = "Celulares" }, { id = "acc", name = "Acessórios" } },
        products = {},
    },
    weapons = {
        label = "Armas", icon = "crosshair", blip = { sprite = 110, color = 1 }, npc = "s_m_y_ammucity_01",
        departments = { { id = "guns", name = "Armas" }, { id = "ammo", name = "Munição" } },
        products = {},
    },
    fishing = {
        label = "Pesca", icon = "fish", blip = { sprite = 68, color = 3 }, npc = "a_m_m_hillbilly_01",
        departments = { { id = "gear", name = "Equipamento" }, { id = "bait", name = "Iscas" } },
        products = {},
    },
    illegal = {
        label = "Ilegal", icon = "skull", blip = false, npc = "g_m_y_mexgoon_01",
        departments = { { id = "goods", name = "Mercadorias" } },
        products = {},
    },
}

-----------------------------------------------------------------------------------------------------------------------------------------
-- VALORES DE FÁBRICA DE UMA LOJA NOVA (o admin muda tudo no painel, loja por loja)
-----------------------------------------------------------------------------------------------------------------------------------------
Config.ShopDefaults = {
    payments = { cash = true, bank = true, card = false },
    purchasable = { enabled = false, price = 100000, tax = 5, priceMin = 30, priceMax = 50, commissionMax = 10, lostAfterDays = 7, inactiveDays = 14, orgAllowed = true, cityFallback = true, refund = 50, teamRadius = 150 },
    pos = { enabled = true, selfCheckout = true, queueLimit = 4, cashierDiscount = 10, managerDiscount = 20 },
    restock = { auto = true, autoMinutes = 20, freight = 80, mission = true, perCrate = 15, itemsPerCrate = 20, cityRestock = true },
    robbery = { enabled = true, minPolice = 3, cooldown = 45, registerTime = 20, safeTime = 60, register = { 200, 600 }, safe = { 1000, 3000 }, alert = true, takeVault = false,
        alarm = { enabled = true, sound = "loja", duration = 60, range = 50 } },   -- alarme que toca na loja quando a polícia é acionada
}

-- ALARMES que a staff pode escolher no painel (/lojasadmin > loja > Roubo), com botão para testar.
--   Som do GTA: name/ref = nome do som e do conjunto de sons. bank = banco de áudio (opcional).
--   Arquivo próprio: file = arquivo .ogg/.mp3 em web/sounds/ (ou um link https://). Toca pela interface,
--   com volume que diminui com a distância. volume = 0.0 a 1.0.
-- Os sons curtos repetem sozinhos até acabar o tempo do alarme. Para tirar um som da lista, apague a linha.
-- Muitos sons do jogo base (sinos, buzinas) não tocam fora das missões; os de DLC abaixo tocam direto.
Config.Alarms = {
    { id = "loja",      label = "Campainha de loja",             file = "store_bell.ogg",       volume = 0.6 },
    { id = "seguranca", label = "Sirene de segurança",           file = "security_twotone.ogg", volume = 0.45 },
    { id = "bipe",      label = "Bipe de alarme",                file = "alarm_beeps.ogg",      volume = 0.4 },
    { id = "interior",  label = "Alarme interno (FIB)",          name = "Alarm_Interior",        ref = "DLC_H3_FM_FIB_Raid_Sounds" },
    { id = "exterior",  label = "Alarme externo (FIB)",          name = "Alarm_Exterior",        ref = "DLC_H3_FM_FIB_Raid_Sounds" },
    { id = "bunker",    label = "Alarme de bunker",              name = "Bunker_Alarm_Interior", ref = "dlc_ch_armoured_equipment_sounds" },
    -- a testar: confira com o botão "Testar som" e apague os que não tocarem
    { id = "bunker2",   label = "Alarme de bunker externo (a testar)", name = "Bunker_Alarm_Exterior",    ref = "dlc_ch_armoured_equipment_sounds" },
    { id = "fazenda",   label = "Alarme da fazenda (a testar)",   name = "alarm_loop",               ref = "dlc_xm_farm_sounds" },
    { id = "silo",      label = "Alarme do silo (a testar)",      name = "silo_alarm_loop",          ref = "dlc_xm_silo_finale_sounds" },
    { id = "submarino", label = "Alarme do submarino (a testar)", name = "alarm_loop",               ref = "dlc_xm_submarine_sounds" },
    { id = "escolta",   label = "Alarme de escolta (a testar)",   name = "alarm_loop",               ref = "DLC_SM_Escort_Sounds" },
    { id = "carga",     label = "Alarme do avião de carga (a testar)", name = "cargo_alarm_loop",    ref = "DLC_SM_Cargo_Plane_Sounds" },
    { id = "portao",    label = "Alarme do portão da ilha (a testar)", name = "Alarm_Interior_Gate_Loop", ref = "DLC_H4_Island_Alarms_Sounds" },
    { id = "aviao",     label = "Alarme de avião (a testar)",     name = "Plane_Alarm_Loop",         ref = "DLC_GR_WVM_Oppressor2_Sounds" },
    { id = "scanner",   label = "Alarme de scanner (a testar)",   name = "scanner_alarm_os",         ref = "dlc_xm_iaa_player_facility_sounds" },
}

-- cargos da loja e o que cada um pode fazer (o Dono muda no tablet). discount = desconto máximo no caixa (%).
Config.Roles = {
    { id = "owner", label = "Dono", perms = { sell = true, restock = true, order = true, delivery = true, prices = true, staff = true, withdraw = true }, discount = 100 },
    { id = "manager", label = "Gerente", perms = { sell = true, restock = true, order = true, delivery = true, prices = true, staff = true, withdraw = false }, discount = 20 },
    { id = "stock", label = "Estoquista", perms = { sell = false, restock = true, order = true, delivery = true, prices = false, staff = false, withdraw = false }, discount = 0 },
    { id = "cashier", label = "Caixa", perms = { sell = true, restock = false, order = false, delivery = true, prices = false, staff = false, withdraw = false }, discount = 10 },
}

-- organização dona da loja: quem da org manda nela. vRP: nível do grupo (1 = topo). Com alfa_orgs, o líder da org é sempre Dono.
Config.OrgOwnerLevel = 1      -- nível do grupo que vira Dono
Config.OrgManagerLevel = 2    -- nível do grupo que vira Gerente (0 = nenhum)

-----------------------------------------------------------------------------------------------------------------------------------------
-- NOTIFICAÇÃO (server). nil = a da sua base (vRP "Notify", QBCore:Notify, qbx_core, esx:showNotification).
-- kind = "success" | "error" | "info" | "warning"
-----------------------------------------------------------------------------------------------------------------------------------------
Config.Notify = nil
-- function Config.Notify(source, kind, text)
--     TriggerClientEvent("ox_lib:notify", source, { type = kind, description = text })
-- end

-- vRP: arquivo com a lista de itens (para nome, imagem e peso)
Config.VrpItemFile = "config/Item.lua"
-- IMAGENS DOS PRODUTOS
-- Config.ItemImage vazio = usa a pasta do seu inventário (Config.InventoryImages abaixo), sem configurar nada.
-- Preenchido = busca de lá (nuvem: Fivemanager, Cloudflare R2, Imgur... ou outra pasta local nui://).
--   {name}  = código do item (ex.: water)          {index} = nome da imagem que o inventário guarda no item
--   ex.: Config.ItemImage = "https://seu-cdn.com/itens/{name}.png"
-- Se a imagem não carregar, a tela tenta a pasta do inventário; se também não tiver, mostra um ícone de caixa.
-- A staff ainda pode colar um link de imagem só para um produto (/lojasadmin > Produtos), que vale antes de tudo.
Config.ItemImage = ""
Config.InventoryImages = {
    vrp    = "nui://inventory/web-side/images/{index}.png",   -- {index} = campo Index do item no vRP
    ox     = "nui://ox_inventory/web/images/{name}.png",
    qbcore = "nui://qb-inventory/html/images/{index}",         -- {index} = campo image do item (já vem com .png)
    esx    = "",                                              -- ESX puro não tem pasta padrão: use Config.ItemImage
}
