-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · painel da staff (/lojasadmin)
-----------------------------------------------------------------------------------------------------------------------------------------
Admin = {}

local function models()
    local list = {}
    for id, model in pairs(Config.Models) do list[#list + 1] = { id = id, label = model.label, icon = model.icon, departments = model.departments } end
    table.sort(list, function(a, b) return a.label < b.label end)
    return list
end

local function summary(shop, revenue)
    local owner = shop.owner or {}
    return {
        id = shop.id, name = shop.name, model = shop.model, active = shop.active, locations = #shop.locations,
        where = shop.locations[1] and shop.locations[1].label or nil,
        ownerKind = owner.kind or "city", ownerName = owner.name, forSale = shop.purchasable.enabled and S.isCity(shop), price = shop.purchasable.price,
        pos = shop.pos.enabled, mission = shop.restock.mission, robbery = shop.robbery.enabled, groups = shop.groups,
        revenue = revenue or 0, vault = shop.vault or 0, products = #shop.products,
    }
end

function Admin.list()
    local rows = MySQL.query.await("SELECT `shop_id`, SUM(`total`) AS `total` FROM `alfa_advanced_store_sales` WHERE `at` >= ? GROUP BY `shop_id`", { S.now() - 7 * 86400 }) or {}
    local revenue = {}
    for _, row in ipairs(rows) do revenue[row.shop_id] = tonumber(row.total) or 0 end
    local list = {}
    for _, shop in pairs(S.Shops) do list[#list + 1] = summary(shop, revenue[shop.id]) end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

function Admin.payload(id)
    return { shops = S.list(Admin.list()), models = S.list(models()), settings = S.Settings, items = S.list(Bridge.items()), currency = Config.Currency, brand = Config.Brand, roles = S.list(S.defaultRoles()), alarms = S.list(Config.Alarms or {}) }
end

function Admin.data(source, id) return S.ok({ data = Admin.payload(id) }) end

function Admin.shop(source, id, data)
    local shop = S.Shops[tonumber(data.id) or -1]
    if not shop then return S.fail(L("shop_not_found")) end
    local copy = S.copy(shop)
    copy.products = S.list(copy.products)
    copy.locations = S.list(copy.locations)
    copy.employees = S.list(copy.employees)
    copy.orders = nil
    for _, product in ipairs(copy.products) do product.price = product.basePrice or product.price end
    return S.ok({ shop = copy })
end

function Admin.save(source, id, data)
    local input = type(data.shop) == "table" and data.shop or {}
    local existing = input.id and S.Shops[tonumber(input.id)]
    if input.id and not existing then return S.fail(L("shop_not_found")) end
    for _, product in ipairs(type(input.products) == "table" and input.products or {}) do
        if product.item and not Bridge.itemExists(product.item) then return S.fail(L("item_missing", product.item)) end
    end
    local shop, err = S.cleanShop(input, existing)
    if not shop then return S.fail(err) end
    S.saveShop(shop)
    S.broadcastWorld()
    S.log(shop.id, "admin", id, S.playerName(id), L(existing and "log_admin_edit" or "log_admin_create", shop.name))
    return S.ok({ id = shop.id, shops = S.list(Admin.list()) })
end

function Admin.create(source, id, data)
    local base = S.fromModel(tostring(data.model or ""), S.text(data.name, 40))
    if not base then return S.fail(L("invalid_data")) end
    local me = S.coordsOf(source)
    if me then base.locations = { { id = 1, label = L("location_n", 1), npc = { x = me.x, y = me.y, z = me.z - 1.0, h = GetEntityHeading(GetPlayerPed(source)) } } } end
    local shop, err = S.cleanShop(base, nil)
    if not shop then return S.fail(err) end
    shop.active = false   -- nasce pausada: a staff revisa e liga
    S.saveShop(shop)
    S.log(shop.id, "admin", id, S.playerName(id), L("log_admin_create", shop.name))
    return S.ok({ id = shop.id, shops = S.list(Admin.list()) })
end

function Admin.delete(source, id, data)
    local shop = S.Shops[tonumber(data.id) or -1]
    local reason = S.text(data.reason, 120)
    if not shop then return S.fail(L("shop_not_found")) end
    if not reason then return S.fail(L("reason_required")) end
    for src, duty in pairs(S.Duty) do if duty.shop == shop.id then Shop.posClose(src) end end
    MySQL.update.await("DELETE FROM `alfa_advanced_store_shops` WHERE `id` = ?", { shop.id })
    S.Shops[shop.id] = nil
    S.Dirty[shop.id] = nil
    S.Queue[shop.id] = nil
    S.broadcastWorld()
    S.log(shop.id, "admin", id, S.playerName(id), L("log_admin_delete", shop.name, reason))
    return S.ok({ shops = S.list(Admin.list()) })
end

-- dono: volta para a cidade ou passa para um passaporte / organização
function Admin.setOwner(source, id, data)
    local shop = S.Shops[tonumber(data.id) or -1]
    local reason = S.text(data.reason, 120)
    if not shop then return S.fail(L("shop_not_found")) end
    if not reason then return S.fail(L("reason_required")) end
    if data.kind == "city" then
        Manage.toCity(shop)
    elseif data.kind == "player" then
        local target = S.trim(data.target)
        if tonumber(target) then target = tostring(tonumber(target)) end
        local name = target ~= "" and Bridge.name(target)
        if not name then return S.fail(L("player_not_found")) end
        Manage.toCity(shop)
        shop.owner = { kind = "player", id = target, name = name, since = S.now(), paid = 0 }
        shop.lastActive = S.now()
        S.saveShop(shop)
    elseif data.kind == "org" then
        local group = S.text(data.target, 40)
        if not group then return S.fail(L("invalid_data")) end
        Manage.toCity(shop)
        shop.owner = { kind = "org", group = group, name = Bridge.groupLabel(group), since = S.now(), paid = 0 }
        shop.lastActive = S.now()
        S.saveShop(shop)
    else
        return S.fail(L("invalid_data"))
    end
    S.log(shop.id, "owner", id, S.playerName(id), L("log_admin_owner", shop.owner.name or L("city"), reason))
    TriggerEvent("alfa_advanced_store:ownerChanged", { shop = shop.id, owner = shop.owner })
    return S.ok({ shops = S.list(Admin.list()) })
end

-- "Pegar minha posição" ao marcar os pontos da loja
function Admin.position(source)
    local ped = GetPlayerPed(source)
    local c = GetEntityCoords(ped)
    return S.ok({ pos = { x = c.x, y = c.y, z = c.z - 1.0, h = GetEntityHeading(ped) } })
end

-- staff: ir até a loja (atendente ou primeira registradora do local escolhido; sem local, o primeiro)
function Admin.teleport(source, id, data)
    local shop = S.Shops[tonumber(data.shopId) or -1]
    if not shop then return S.fail(L("shop_not_found")) end
    local wanted = tonumber(data.location)
    local target
    for _, loc in ipairs(shop.locations) do
        if not wanted or loc.id == wanted then
            target = S.anchor(loc) or loc.dock or loc.safe
            if target then break end
        end
    end
    if not target then return S.fail(L("no_location")) end
    S.log(shop.id, "admin", id, S.playerName(id), L("log_teleport"))
    TriggerClientEvent("alfa_advanced_store:teleport", source, { x = target.x, y = target.y, z = target.z, h = target.h or 0.0 })
    return S.ok()
end

function Admin.logs(source, id, data)
    local where, args = { "1 = 1" }, {}
    if tonumber(data.shopId) then where[#where + 1] = "`shop_id` = ?" args[#args + 1] = tonumber(data.shopId) end
    if type(data.kind) == "string" and data.kind ~= "" then where[#where + 1] = "`kind` = ?" args[#args + 1] = data.kind end
    if type(data.search) == "string" and S.trim(data.search) ~= "" then
        where[#where + 1] = "(`passport` = ? OR `author` LIKE ? OR `text` LIKE ?)"
        local q = S.trim(data.search):sub(1, 40)
        args[#args + 1] = q args[#args + 1] = "%" .. q .. "%" args[#args + 1] = "%" .. q .. "%"
    end
    local rows = MySQL.query.await("SELECT `id`, `shop_id`, `kind`, `passport`, `author`, `text`, `at` FROM `alfa_advanced_store_logs` WHERE " .. table.concat(where, " AND ") .. " ORDER BY `id` DESC LIMIT 200", args) or {}
    for _, row in ipairs(rows) do
        local shop = S.Shops[row.shop_id]
        row.shop = shop and shop.name or nil
    end
    return S.ok({ logs = S.list(rows) })
end

function Admin.saveSettings(source, id, data)
    local input = type(data.settings) == "table" and data.settings or {}
    S.Settings.maxShopsPerPlayer = S.int(input.maxShopsPerPlayer, 0, 50, S.Settings.maxShopsPerPlayer)
    S.Settings.maxShopsPerOrg = S.int(input.maxShopsPerOrg, 0, 50, S.Settings.maxShopsPerOrg)
    S.Settings.showBlips = S.bool(input.showBlips, S.Settings.showBlips)
    S.Settings.logDays = S.int(input.logDays, 1, 365, S.Settings.logDays)
    S.saveSettings()
    S.broadcastWorld()
    S.log(nil, "admin", id, S.playerName(id), L("log_settings"))
    return S.ok({ settings = S.Settings })
end

-- registros antigos saem sozinhos
CreateThread(function()
    while true do
        Wait(3600000)
        if S.Ready then
            local limit = S.now() - (S.Settings.logDays or 30) * 86400
            MySQL.update("DELETE FROM `alfa_advanced_store_logs` WHERE `at` < ?", { limit })
            MySQL.update("DELETE FROM `alfa_advanced_store_sales` WHERE `at` < ?", { math.min(limit, S.now() - 8 * 86400) })
        end
    end
end)
