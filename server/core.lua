-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · núcleo do servidor
-- Estado em memória, banco (oxmysql), validação de loja, cargos e utilitários. Os outros arquivos de server/ usam a tabela global S.
-----------------------------------------------------------------------------------------------------------------------------------------
S = {
    Shops = {},        -- [id] = loja
    Dirty = {},        -- [id] = true quando precisa salvar
    Duty = {},         -- [source] = { shop, location, id } funcionário no caixa
    Queue = {},        -- [shopId] = { { source, id, name, location, lines, total, at } }
    Pending = {},      -- [source] = cobrança do caixa esperando o cliente aceitar
    Missions = {},     -- [source] = missão de entrega em andamento
    Robbing = {},      -- [source] = roubo em andamento
    Cooldowns = {},    -- ["shopId:locationId:kind"] = os.time() liberado
    Settings = {},
    Ready = false,
}

S.DEFAULT_SETTINGS = { maxShopsPerPlayer = 2, maxShopsPerOrg = 3, showBlips = true, logDays = 30 }

S.Schema = {
    [[CREATE TABLE IF NOT EXISTS `alfa_advanced_store_shops` (`id` INT NOT NULL AUTO_INCREMENT, `data` LONGTEXT NOT NULL, PRIMARY KEY (`id`))]],
    [[CREATE TABLE IF NOT EXISTS `alfa_advanced_store_settings` (`id` INT NOT NULL, `data` LONGTEXT NOT NULL, PRIMARY KEY (`id`))]],
    [[CREATE TABLE IF NOT EXISTS `alfa_advanced_store_sales` (
        `id` INT NOT NULL AUTO_INCREMENT, `shop_id` INT NOT NULL, `tx` VARCHAR(12) NOT NULL, `passport` VARCHAR(64) NULL, `name` VARCHAR(80) NULL,
        `cashier` VARCHAR(80) NULL, `method` VARCHAR(10) NOT NULL, `total` INT NOT NULL, `items` TEXT NOT NULL, `at` INT NOT NULL,
        PRIMARY KEY (`id`), KEY `alfa_store_sales_shop` (`shop_id`, `at`), KEY `alfa_store_sales_tx` (`tx`))]],
    [[CREATE TABLE IF NOT EXISTS `alfa_advanced_store_logs` (
        `id` INT NOT NULL AUTO_INCREMENT, `shop_id` INT NULL, `kind` VARCHAR(20) NOT NULL, `passport` VARCHAR(64) NULL, `author` VARCHAR(80) NOT NULL,
        `text` VARCHAR(255) NOT NULL, `at` INT NOT NULL, PRIMARY KEY (`id`), KEY `alfa_store_logs_at` (`at`), KEY `alfa_store_logs_shop` (`shop_id`))]],
}

-----------------------------------------------------------------------------------------------------------------------------------------
-- UTILITÁRIOS
-----------------------------------------------------------------------------------------------------------------------------------------
function S.decode(text, default)
    if type(text) ~= "string" or text == "" then return default end
    local ok, value = pcall(json.decode, text)
    if ok and value ~= nil then return value end
    return default
end

function S.trim(text) return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
function S.fail(message) return { success = false, message = message } end
function S.ok(data)
    data = data or {}
    data.success = true
    return data
end

function S.int(value, low, high, default)
    local number = tonumber(value)
    if not number or number ~= number then return default end
    number = math.floor(number)
    if number < low then return low end
    if number > high then return high end
    return number
end

function S.num(value, low, high, default)
    local number = tonumber(value)
    if not number or number ~= number then return default end
    if number < low then return low + 0.0 end
    if number > high then return high + 0.0 end
    return number + 0.0
end

function S.text(value, maxLength)
    local text = S.trim(value)
    if text == "" then return nil end
    return text:sub(1, maxLength or 60)
end

function S.bool(value, default)
    if value == nil then return default end
    return value == true
end

function S.list(value)
    if type(value) ~= "table" or next(value) == nil then return setmetatable({}, { __jsontype = "array" }) end
    return value
end

function S.copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = S.copy(v) end
    return out
end

function S.now() return os.time() end

function S.money(value) return ("%s %s"):format(Config.Currency or "R$", tostring(math.floor(value or 0)):reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", "")) end

function S.notify(source, kind, text) if source then Bridge.notify(source, kind, text) end end

function S.isAdmin(source, id) return Bridge.isAdmin(source, id) == true end

function S.playerName(id)
    if not id then return "-" end
    local full = Bridge.name(id)
    return full and S.trim(full) ~= "" and S.trim(full) or L("player_fallback", tostring(id))
end

local TX = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
function S.txId(prefix)
    local out = {}
    for i = 1, 5 do
        local n = math.random(1, #TX)
        out[i] = TX:sub(n, n)
    end
    return (prefix or "ST") .. table.concat(out)
end

function S.vec(value)
    if type(value) ~= "table" then return nil end
    local x, y, z = tonumber(value.x), tonumber(value.y), tonumber(value.z)
    if not x or not y or not z then return nil end
    return { x = x + 0.0, y = y + 0.0, z = z + 0.0, h = S.num(value.h, -360, 360, 0.0) }
end

-- link de imagem aceito: https://, http:// ou nui://
function S.imageUrl(value)
    local url = S.text(value, 300)
    if not url then return nil end
    if url:match("^https?://") or url:match("^nui://") then return url end
    return nil
end

function S.dist(a, b)
    if not a or not b then return math.huge end
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- posição do jogador lida no servidor (OneSync)
function S.coordsOf(source)
    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return nil end
    local c = GetEntityCoords(ped)
    return { x = c.x, y = c.y, z = c.z }
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- REGISTROS
-----------------------------------------------------------------------------------------------------------------------------------------
function S.log(shopId, kind, id, author, text)
    MySQL.insert("INSERT INTO `alfa_advanced_store_logs` (`shop_id`, `kind`, `passport`, `author`, `text`, `at`) VALUES (?, ?, ?, ?, ?, ?)",
        { shopId, kind, id and tostring(id) or nil, tostring(author or "-"):sub(1, 80), tostring(text or ""):sub(1, 255), S.now() })
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- CARGOS
-----------------------------------------------------------------------------------------------------------------------------------------
S.PERMS = { "sell", "restock", "order", "delivery", "prices", "staff", "withdraw" }

function S.defaultRoles()
    local roles = {}
    for _, role in ipairs(Config.Roles) do roles[#roles + 1] = S.copy(role) end
    return roles
end

function S.roleDef(shop, roleId)
    for _, role in ipairs(shop.roles or {}) do
        if role.id == roleId then return role end
    end
    return nil
end

-- cargo do jogador na loja: "owner" | "manager" | ... | nil
function S.roleOf(shop, id, source)
    if not shop or not id then return nil end
    local owner = shop.owner or {}
    if owner.kind == "player" and tostring(owner.id) == tostring(id) then return "owner" end
    if owner.kind == "org" and owner.group then
        local role = Bridge.orgRole(id, source, owner.group)
        if role then return role end
    end
    for _, employee in ipairs(shop.employees or {}) do
        if tostring(employee.id) == tostring(id) then return employee.role end
    end
    return nil
end

function S.can(shop, id, source, perm)
    local role = S.roleDef(shop, S.roleOf(shop, id, source) or "")
    return role ~= nil and role.perms and role.perms[perm] == true
end

function S.employee(shop, id)
    for index, employee in ipairs(shop.employees or {}) do
        if tostring(employee.id) == tostring(id) then return employee, index end
    end
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- PREÇO
-----------------------------------------------------------------------------------------------------------------------------------------
function S.promoActive(product)
    local promo = product.promo
    return promo and (promo.percent or 0) > 0 and (promo["until"] or 0) > S.now()
end

function S.priceOf(product)
    if S.promoActive(product) then
        return math.max(1, math.floor(product.price * (100 - product.promo.percent) / 100 + 0.5))
    end
    return product.price
end

function S.product(shop, item)
    for index, product in ipairs(shop.products or {}) do
        if product.item == item then return product, index end
    end
end

-- faixa de preço que o dono pode praticar (base = preço definido pela staff)
function S.priceRange(shop, product)
    local base = product.basePrice or product.price
    local p = shop.purchasable or {}
    local low = math.max(1, math.floor(base * (100 - (p.priceMin or 0)) / 100))
    local high = math.max(low, math.ceil(base * (100 + (p.priceMax or 0)) / 100))
    return low, high
end

function S.isCity(shop) return not shop.owner or shop.owner.kind == "city" or not shop.owner.kind end

-----------------------------------------------------------------------------------------------------------------------------------------
-- VALIDAÇÃO DE UMA LOJA (painel da staff)
-----------------------------------------------------------------------------------------------------------------------------------------
local MAX_REGISTERS = 10

local function cleanLocation(input, index)
    if type(input) ~= "table" then return nil end
    -- registradoras: lista de pontos (compra, caixa do funcionário e roubo). Versões antigas tinham counter + register.
    local registers = {}
    local source = type(input.registers) == "table" and input.registers or {}
    if type(input.registers) ~= "table" then
        -- não usar { counter, register } direto: se counter for nil, o ipairs para e a registradora antiga se perde
        if input.counter then source[#source + 1] = input.counter end
        if input.register then source[#source + 1] = input.register end
    end
    for _, entry in ipairs(source) do
        local point = S.vec(entry)
        local duplicate = false
        for _, other in ipairs(registers) do
            if point and S.dist(point, other) < 1.0 then duplicate = true end
        end
        if point and not duplicate and #registers < MAX_REGISTERS then registers[#registers + 1] = point end
    end
    local loc = {
        id = S.int(input.id, 1, 9999, index),
        label = S.text(input.label, 40) or L("location_n", index),
        npc = S.vec(input.npc),
        registers = S.list(registers),
        safe = S.vec(input.safe),
        dock = S.vec(input.dock),
        npcModel = S.text(input.npcModel, 40),
    }
    if not loc.npc and #registers == 0 then return nil end
    return loc
end

-- ponto principal do local (blip, NPC, distância)
function S.anchor(loc) return loc.npc or (loc.registers and loc.registers[1]) end

-- registradora número n do local
function S.register(loc, n) return loc and loc.registers and loc.registers[tonumber(n) or -1] end

local function cleanProducts(input, departments, existing)
    local list, seen = {}, {}
    local depts = {}
    for _, d in ipairs(departments) do depts[d.id] = true end
    for _, entry in ipairs(type(input) == "table" and input or {}) do
        local item = type(entry) == "table" and S.text(entry.item, 64)
        if item and not seen[item] and #list < 300 then
            seen[item] = true
            local old = existing and S.product(existing, item)
            local price = S.int(entry.basePrice or entry.price, 1, 100000000, 1)
            local product = {
                item = item,
                dept = depts[entry.dept] and entry.dept or (departments[1] and departments[1].id or "all"),
                basePrice = price,
                price = old and old.price or price,
                cost = S.int(entry.cost, 0, 100000000, math.floor(price / 2)),
                max = S.int(entry.max, 0, 100000, 0),                     -- 0 = estoque infinito
                sell = S.int(entry.sell, 0, 100000000, 0),                -- quanto a loja paga (0 = não compra)
                groups = type(entry.groups) == "string" and S.text(entry.groups, 120) or nil,   -- "Police,Paramedic" (vazio = todos)
                image = S.imageUrl(entry.image),   -- imagem só deste produto (opcional, vale antes da config)
                stock = 0,
                promo = old and old.promo or nil,
            }
            if old and old.basePrice ~= price then product.price = price end   -- staff mudou o preço base: volta para ele
            product.stock = old and old.stock or product.max
            if product.max > 0 and product.stock > product.max then product.stock = product.max end
            list[#list + 1] = product
        end
    end
    return list
end

local function cleanDepartments(input)
    local list, seen = {}, {}
    for index, entry in ipairs(type(input) == "table" and input or {}) do
        local name = type(entry) == "table" and S.text(entry.name, 30)
        local id = type(entry) == "table" and S.text(entry.id, 30) or ("d" .. index)
        if name and not seen[id] and #list < 30 then
            seen[id] = true
            list[#list + 1] = { id = id:gsub("[^%w_%-]", ""), name = name }
        end
    end
    if #list == 0 then list[1] = { id = "all", name = L("dept_default") } end
    return list
end

local function range(value, default, cap)
    local low = S.int(type(value) == "table" and value[1], 0, cap, default[1])
    local high = S.int(type(value) == "table" and value[2], low, cap, math.max(low, default[2]))
    return { low, high }
end

function S.cleanShop(input, existing)
    if type(input) ~= "table" then return nil, L("invalid_data") end
    local name = S.text(input.name, 40)
    if not name then return nil, L("name_required") end
    local model = Config.Models[input.model] and input.model or (existing and existing.model) or "convenience"
    local defaults = Config.ShopDefaults
    local departments = cleanDepartments(input.departments)

    local locations = {}
    for index, entry in ipairs(type(input.locations) == "table" and input.locations or {}) do
        local loc = cleanLocation(entry, index)
        if loc and #locations < 10 then locations[#locations + 1] = loc end
    end

    local p = type(input.purchasable) == "table" and input.purchasable or {}
    local pos = type(input.pos) == "table" and input.pos or {}
    local r = type(input.restock) == "table" and input.restock or {}
    local rob = type(input.robbery) == "table" and input.robbery or {}
    local pay = type(input.payments) == "table" and input.payments or {}
    local hours = type(input.hours) == "table" and input.hours or {}
    local blip = type(input.blip) == "table" and input.blip or {}
    local modelDef = Config.Models[model] or {}
    local modelBlip = type(modelDef.blip) == "table" and modelDef.blip or { sprite = 52, color = 2 }

    local shop = {
        id = existing and existing.id or nil,
        name = name,
        model = model,
        active = S.bool(input.active, true),
        hours = { open = S.int(hours.open, 0, 23, 0), close = S.int(hours.close, 0, 24, 24) },
        blip = { show = S.bool(blip.show, modelDef.blip ~= false), sprite = S.int(blip.sprite, 1, 900, modelBlip.sprite), color = S.int(blip.color, 0, 85, modelBlip.color) },
        payments = { cash = S.bool(pay.cash, defaults.payments.cash), bank = S.bool(pay.bank, defaults.payments.bank), card = S.bool(pay.card, defaults.payments.card) },
        groups = S.text(input.groups, 120),   -- só esses grupos/jobs compram (vazio = todos)
        locations = locations,
        departments = departments,
        products = cleanProducts(input.products, departments, existing),
        purchasable = {
            enabled = S.bool(p.enabled, defaults.purchasable.enabled),
            price = S.int(p.price, 0, 1000000000, defaults.purchasable.price),
            tax = S.int(p.tax, 0, 90, defaults.purchasable.tax),
            priceMin = S.int(p.priceMin, 0, 90, defaults.purchasable.priceMin),
            priceMax = S.int(p.priceMax, 0, 500, defaults.purchasable.priceMax),
            commissionMax = S.int(p.commissionMax, 0, 50, defaults.purchasable.commissionMax),
            lostAfterDays = S.int(p.lostAfterDays, 0, 365, defaults.purchasable.lostAfterDays),
            inactiveDays = S.int(p.inactiveDays, 0, 365, defaults.purchasable.inactiveDays),
            orgAllowed = S.bool(p.orgAllowed, defaults.purchasable.orgAllowed),
            cityFallback = S.bool(p.cityFallback, defaults.purchasable.cityFallback),
            refund = S.int(p.refund, 0, 100, defaults.purchasable.refund),
            teamRadius = S.int(p.teamRadius, 0, 100000, defaults.purchasable.teamRadius or 0),   -- comissão da equipe: só quem está até N m (0 = qualquer lugar)
        },
        pos = {
            enabled = S.bool(pos.enabled, defaults.pos.enabled),
            selfCheckout = S.bool(pos.selfCheckout, defaults.pos.selfCheckout),
            queueLimit = S.int(pos.queueLimit, 1, 20, defaults.pos.queueLimit),
        },
        restock = {
            auto = S.bool(r.auto, defaults.restock.auto),
            autoMinutes = S.int(r.autoMinutes, 1, 600, defaults.restock.autoMinutes),
            freight = S.int(r.freight, 0, 1000000, defaults.restock.freight),
            mission = S.bool(r.mission, defaults.restock.mission),
            perCrate = S.int(r.perCrate, 0, 100000, defaults.restock.perCrate),
            itemsPerCrate = S.int(r.itemsPerCrate, 1, 1000, defaults.restock.itemsPerCrate),
            cityRestock = S.bool(r.cityRestock, defaults.restock.cityRestock),
        },
        robbery = {
            enabled = S.bool(rob.enabled, defaults.robbery.enabled),
            minPolice = S.int(rob.minPolice, 0, 50, defaults.robbery.minPolice),
            cooldown = S.int(rob.cooldown, 1, 1440, defaults.robbery.cooldown),
            registerTime = S.int(rob.registerTime, 3, 300, defaults.robbery.registerTime),
            safeTime = S.int(rob.safeTime, 3, 600, defaults.robbery.safeTime),
            register = range(rob.register, defaults.robbery.register, 10000000),
            safe = range(rob.safe, defaults.robbery.safe, 10000000),
            alert = S.bool(rob.alert, defaults.robbery.alert),
            takeVault = S.bool(rob.takeVault, defaults.robbery.takeVault),
            alarm = S.cleanAlarm(rob.alarm, existing and existing.robbery and existing.robbery.alarm),
        },
        -- estado do jogo: a staff não mexe por aqui (dono, cofre, funcionários, pedidos)
        owner = existing and existing.owner or { kind = "city" },
        vault = existing and existing.vault or 0,
        employees = existing and existing.employees or {},
        roles = existing and existing.roles or S.defaultRoles(),
        orders = existing and existing.orders or {},
        lastActive = existing and existing.lastActive or S.now(),
        emptySince = existing and existing.emptySince or nil,
        commission = existing and existing.commission or { mode = "cashier", percent = 0 },   -- o dono escolhe no tablet
        createdAt = existing and existing.createdAt or S.now(),
    }
    return shop
end

-- loja nova a partir de um modelo do config
function S.fromModel(model, name)
    local def = Config.Models[model]
    if not def then return nil end
    local products = {}
    for _, entry in ipairs(def.products or {}) do
        if Bridge.itemExists(entry.item) then
            products[#products + 1] = { item = entry.item, dept = entry.dept, price = entry.price, cost = entry.cost, max = 0, sell = 0 }
        end
    end
    return { name = name or def.label, model = model, departments = def.departments, products = products, locations = {} }
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- BANCO
-----------------------------------------------------------------------------------------------------------------------------------------
function S.saveShop(shop)
    local copy = S.copy(shop)
    copy.id = nil
    local data = json.encode(copy)
    if shop.id then
        MySQL.update.await("UPDATE `alfa_advanced_store_shops` SET `data` = ? WHERE `id` = ?", { data, shop.id })
    else
        shop.id = MySQL.insert.await("INSERT INTO `alfa_advanced_store_shops` (`data`) VALUES (?)", { data })
    end
    S.Shops[shop.id] = shop
    S.Dirty[shop.id] = nil
    return shop
end

-- vendas mudam estoque e cofre o tempo todo: salva em lote
function S.touch(shop) S.Dirty[shop.id] = true end

function S.flush()
    for id in pairs(S.Dirty) do
        local shop = S.Shops[id]
        if shop then S.saveShop(shop) end
        S.Dirty[id] = nil
    end
end

CreateThread(function()
    while true do
        Wait(15000)
        if S.Ready then S.flush() end
    end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource == GetCurrentResourceName() and S.Ready then S.flush() end
end)

function S.loadAll()
    local rows = MySQL.query.await("SELECT `id`, `data` FROM `alfa_advanced_store_shops`") or {}
    for _, row in ipairs(rows) do
        local shop = S.decode(row.data, nil)
        if type(shop) == "table" then
            shop.id = row.id
            shop.roles = shop.roles or S.defaultRoles()
            shop.employees = shop.employees or {}
            shop.orders = shop.orders or {}
            shop.vault = shop.vault or 0
            shop.commission = shop.commission or { mode = "cashier", percent = 0 }
            shop.purchasable = shop.purchasable or {}
            shop.purchasable.teamRadius = shop.purchasable.teamRadius or (Config.ShopDefaults.purchasable.teamRadius or 0)
            local locations = {}
            for index, loc in ipairs(shop.locations or {}) do
                local clean = cleanLocation(loc, index)
                if clean then locations[#locations + 1] = clean end
            end
            shop.locations = locations
            S.Shops[row.id] = shop
        end
    end
    local settings = MySQL.scalar.await("SELECT `data` FROM `alfa_advanced_store_settings` WHERE `id` = 1")
    S.Settings = S.decode(settings, {})
    for key, value in pairs(S.DEFAULT_SETTINGS) do
        if S.Settings[key] == nil then S.Settings[key] = value end
    end
end

function S.saveSettings()
    MySQL.insert.await("INSERT INTO `alfa_advanced_store_settings` (`id`, `data`) VALUES (1, ?) ON DUPLICATE KEY UPDATE `data` = VALUES(`data`)", { json.encode(S.Settings) })
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- DADOS QUE O CLIENT PRECISA PARA DESENHAR AS LOJAS NO MAPA
-- alarme do roubo: som da lista Config.Alarms, tempo (s) e distância (m)
function S.alarmById(id)
    for _, alarm in ipairs(Config.Alarms or {}) do
        if alarm.id == id then return alarm end
    end
end

function S.cleanAlarm(input, current)
    local defaults = (Config.ShopDefaults.robbery or {}).alarm or { enabled = true, sound = "burglar", duration = 60, range = 50 }
    local a = type(input) == "table" and input or (type(current) == "table" and current or {})
    local sound = type(a.sound) == "string" and S.alarmById(a.sound) and a.sound or defaults.sound
    if not S.alarmById(sound) then sound = (Config.Alarms and Config.Alarms[1] and Config.Alarms[1].id) or sound end
    return {
        enabled = S.bool(a.enabled, defaults.enabled),
        sound = sound,
        duration = S.int(a.duration, 5, 600, defaults.duration),
        range = S.int(a.range, 10, 300, defaults.range),
    }
end

-----------------------------------------------------------------------------------------------------------------------------------------
function S.worldData()
    local list = {}
    for _, shop in pairs(S.Shops) do
        if shop.active then
            local model = Config.Models[shop.model] or {}
            list[#list + 1] = {
                id = shop.id, name = shop.name, blip = S.Settings.showBlips and shop.blip.show and shop.blip or false,
                npcModel = model.npc or "mp_m_shopkeep_01", locations = shop.locations,
                robbery = shop.robbery.enabled, pos = shop.pos.enabled,
            }
        end
    end
    return list
end

function S.broadcastWorld(target)
    TriggerClientEvent("alfa_advanced_store:world", target or -1, S.worldData())
end

function S.isOpen(shop)
    local open, close = shop.hours.open or 0, shop.hours.close or 24
    if open == 0 and close >= 24 then return true end
    local hour = tonumber(os.date("%H"))
    if open <= close then return hour >= open and hour < close end
    return hour >= open or hour < close
end

function S.groupAllowed(groups, id, source)
    if not groups or groups == "" then return true end
    for group in groups:gmatch("[^,%s]+") do
        if Bridge.hasGroup(id, source, group) then return true end
    end
    return false
end
