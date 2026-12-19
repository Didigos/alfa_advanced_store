-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · tablet do dono e dos funcionários
-----------------------------------------------------------------------------------------------------------------------------------------
Manage = {}

local DAY = 86400

local function myShop(source, id, data, perm)
    local shop = S.Shops[tonumber(data.shopId) or -1]
    if not shop or S.isCity(shop) then return nil, L("shop_not_found") end
    local role = S.roleOf(shop, id, source)
    if not role then return nil, L("no_permission") end
    if perm and not S.can(shop, id, source, perm) then return nil, L("no_permission") end
    shop.lastActive = S.now()
    return shop, role
end

-- lojas em que o jogador trabalha
function Manage.list(source, id)
    local list = {}
    for _, shop in pairs(S.Shops) do
        local role = not S.isCity(shop) and S.roleOf(shop, id, source)
        if role then
            local def = S.roleDef(shop, role)
            list[#list + 1] = { id = shop.id, name = shop.name, role = def and def.label or role, owner = shop.owner.name, model = shop.model }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

local function sinceDays(days) return S.now() - days * DAY end

local function dayKey(at) return os.date("%Y-%m-%d", at) end

-- painel: números, estoque, pedidos, equipe
function Manage.data(source, id, data)
    local shop, role = myShop(source, id, data)
    if not shop then return S.fail(role) end
    local roleDef = S.roleDef(shop, role) or { perms = {} }

    local sales = MySQL.query.await("SELECT `tx`, `name`, `cashier`, `method`, `total`, `items`, `at` FROM `alfa_advanced_store_sales` WHERE `shop_id` = ? AND `at` >= ? ORDER BY `id` DESC", { shop.id, sinceDays(7) }) or {}
    local today, week, cost = dayKey(S.now()), 0, 0
    local perDay, sold, recent = {}, {}, {}
    for i = 6, 0, -1 do perDay[#perDay + 1] = { day = dayKey(S.now() - i * DAY), at = S.now() - i * DAY, total = 0 } end
    local index = {}
    for i, entry in ipairs(perDay) do index[entry.day] = i end
    local todayTotal, yesterdayTotal = 0, 0
    for i, sale in ipairs(sales) do
        week = week + sale.total
        local key = dayKey(sale.at)
        if index[key] then perDay[index[key]].total = perDay[index[key]].total + sale.total end
        if key == today then todayTotal = todayTotal + sale.total end
        if key == dayKey(S.now() - DAY) then yesterdayTotal = yesterdayTotal + sale.total end
        for _, line in ipairs(S.decode(sale.items, {})) do
            sold[line.item] = (sold[line.item] or 0) + (line.amount or 0)
            local product = S.product(shop, line.item)
            cost = cost + (product and product.cost or 0) * (line.amount or 0)
        end
        if i <= 12 then recent[#recent + 1] = { tx = sale.tx, name = sale.name, cashier = sale.cashier, method = sale.method, total = sale.total, at = sale.at } end
    end

    local products, low = {}, {}
    for _, product in ipairs(shop.products) do
        local entry = Bridge.catalog()[product.item] or {}
        local lo, hi = S.priceRange(shop, product)
        products[#products + 1] = {
            item = product.item, label = entry.name or product.item, image = product.image or entry.image, fallback = product.image and entry.image or entry.fallback, dept = product.dept,
            stock = product.stock, max = product.max, cost = product.cost, price = product.price, basePrice = product.basePrice or product.price,
            min = lo, maxPrice = hi, sold = sold[product.item] or 0,
            promo = S.promoActive(product) and product.promo or nil,
        }
        if product.max > 0 and product.stock <= math.max(1, math.floor(product.max * 0.1)) then low[#low + 1] = { item = product.item, label = entry.name or product.item, stock = product.stock } end
    end
    local top = {}
    for item, amount in pairs(sold) do top[#top + 1] = { item = item, label = Bridge.itemLabel(item), amount = amount } end
    table.sort(top, function(a, b) return a.amount > b.amount end)
    while #top > 5 do table.remove(top) end

    local employees = {}
    for _, employee in ipairs(shop.employees) do
        local online = Bridge.getSource(employee.id)
        local duty = online and S.Duty[online]
        local mission = online and S.Missions[online]
        employees[#employees + 1] = {
            id = employee.id, name = employee.name, role = employee.role, commission = employee.commission or 0, earned = employee.earned or 0,
            status = (duty and duty.shop == shop.id) and "register" or (mission and mission.shop == shop.id) and "delivery" or online and "online" or "offline",
        }
    end

    local cashiers = {}
    for src, duty in pairs(S.Duty) do
        if duty.shop == shop.id then cashiers[#cashiers + 1] = duty.name end
    end

    local orders = {}
    for _, order in ipairs(shop.orders) do
        orders[#orders + 1] = { id = order.id, units = order.units, crates = order.crates, mode = order.mode, status = order.status, eta = order.eta, cost = order.cost, by = order.byName, driver = order.driverName, at = order.at, lines = order.lines }
    end

    local owner = shop.owner
    local p = shop.purchasable
    return S.ok({ data = {
        shop = { id = shop.id, name = shop.name, model = shop.model, open = S.isOpen(shop), ownerName = owner.name, ownerKind = owner.kind, since = owner.since,
                 vault = shop.vault or 0, tax = p.tax, commissionMax = p.commissionMax, lostAfterDays = p.lostAfterDays, emptySince = shop.emptySince,
                 refund = math.floor((owner.paid or p.price) * (p.refund or 0) / 100), selfCheckout = shop.pos.selfCheckout, queueLimit = shop.pos.queueLimit,
                 commission = { mode = shop.commission and shop.commission.mode or "cashier", percent = shop.commission and shop.commission.percent or 0, radius = p.teamRadius or 0, online = #Shop.onlineTeam(shop) },
                 restock = { auto = shop.restock.auto, autoMinutes = shop.restock.autoMinutes, freight = shop.restock.freight, mission = shop.restock.mission, perCrate = shop.restock.perCrate, itemsPerCrate = shop.restock.itemsPerCrate } },
        me = { id = id, role = role, label = roleDef.label, perms = roleDef.perms, discount = roleDef.discount },
        stats = { today = todayTotal, yesterday = yesterdayTotal, week = week, profit = week - cost - math.floor(week * (p.tax or 0) / 100), perDay = perDay },
        products = S.list(products), low = S.list(low), top = S.list(top), recent = S.list(recent),
        employees = S.list(employees), roles = shop.roles, cashiers = S.list(cashiers), orders = S.list(orders),
    } })
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- PREÇOS E PROMOÇÕES
-----------------------------------------------------------------------------------------------------------------------------------------
function Manage.setPrice(source, id, data)
    local shop, err = myShop(source, id, data, "prices")
    if not shop then return S.fail(err) end
    local product = S.product(shop, tostring(data.item or ""))
    if not product then return S.fail(L("invalid_data")) end
    local low, high = S.priceRange(shop, product)
    local price = S.int(data.price, 1, 100000000, product.price)
    if price < low or price > high then return S.fail(L("price_range", S.money(low), S.money(high))) end
    product.price = price
    S.touch(shop)
    S.log(shop.id, "price", id, S.playerName(id), L("log_price", Bridge.itemLabel(product.item), S.money(price)))
    return S.ok()
end

function Manage.setPromo(source, id, data)
    local shop, err = myShop(source, id, data, "prices")
    if not shop then return S.fail(err) end
    local product = S.product(shop, tostring(data.item or ""))
    if not product then return S.fail(L("invalid_data")) end
    local percent = S.int(data.percent, 0, 90, 0)
    if percent <= 0 then
        product.promo = nil
    else
        local low = S.priceRange(shop, product)
        if math.floor(product.price * (100 - percent) / 100) < math.min(low, product.cost) then return S.fail(L("promo_too_low")) end
        product.promo = { percent = percent, ["until"] = S.now() + S.int(data.hours, 1, 720, 24) * 3600 }
    end
    S.touch(shop)
    S.log(shop.id, "price", id, S.playerName(id), L("log_promo", Bridge.itemLabel(product.item), percent))
    return S.ok()
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- PEDIDOS AO ATACADISTA
-----------------------------------------------------------------------------------------------------------------------------------------
function Manage.order(source, id, data)
    local shop, err = myShop(source, id, data, "order")
    if not shop then return S.fail(err) end
    local mode = data.mode == "mission" and "mission" or "auto"
    if mode == "mission" and not shop.restock.mission then return S.fail(L("mode_off")) end
    if mode == "auto" and not shop.restock.auto then return S.fail(L("mode_off")) end
    local lines, units, cost = {}, 0, 0
    for _, line in ipairs(type(data.lines) == "table" and data.lines or {}) do
        local product = S.product(shop, tostring(line.item or ""))
        local amount = S.int(line.amount, 0, 100000, 0)
        if product and product.max > 0 and amount > 0 then
            local pendingUnits = 0
            for _, order in ipairs(shop.orders) do
                for _, l in ipairs(order.lines) do if l.item == product.item then pendingUnits = pendingUnits + l.amount end end
            end
            amount = math.min(amount, product.max - product.stock - pendingUnits)
            if amount > 0 then
                lines[#lines + 1] = { item = product.item, label = Bridge.itemLabel(product.item), amount = amount, cost = product.cost }
                units = units + amount
                cost = cost + product.cost * amount
            end
        end
    end
    if #lines == 0 then return S.fail(L("order_empty")) end
    if #shop.orders >= 5 then return S.fail(L("too_many_orders")) end
    local crates = math.max(1, math.ceil(units / shop.restock.itemsPerCrate))
    local freight = mode == "auto" and shop.restock.freight or 0
    local total = cost + freight
    if (shop.vault or 0) < total then return S.fail(L("vault_low", S.money(total))) end
    shop.vault = shop.vault - total
    local order = {
        id = S.txId("PD"), lines = lines, units = units, crates = crates, mode = mode, cost = total, by = tostring(id), byName = S.playerName(id), at = S.now(),
        status = mode == "auto" and "transit" or "waiting", eta = mode == "auto" and (S.now() + shop.restock.autoMinutes * 60) or nil,
    }
    shop.orders[#shop.orders + 1] = order
    S.touch(shop)
    S.log(shop.id, "order", id, S.playerName(id), L("log_order", order.id, units, S.money(total)))
    if mode == "mission" then
        for _, employee in ipairs(shop.employees) do
            local src = Bridge.getSource(employee.id)
            local def = S.roleDef(shop, employee.role)
            if src and def and def.perms.delivery then S.notify(src, "info", L("delivery_available", shop.name)) end
        end
    end
    return S.ok({ order = order.id })
end

function Manage.cancelOrder(source, id, data)
    local shop, err = myShop(source, id, data, "order")
    if not shop then return S.fail(err) end
    for index, order in ipairs(shop.orders) do
        if order.id == data.orderId then
            if order.status ~= "waiting" then return S.fail(L("order_in_route")) end
            table.remove(shop.orders, index)
            shop.vault = shop.vault + order.cost
            S.touch(shop)
            S.log(shop.id, "order", id, S.playerName(id), L("log_order_cancel", order.id))
            return S.ok()
        end
    end
    return S.fail(L("invalid_data"))
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- EQUIPE
-----------------------------------------------------------------------------------------------------------------------------------------
local function rank(role) return ({ owner = 4, manager = 3 })[role] or 1 end

local function validRole(shop, roleId) return roleId ~= "owner" and S.roleDef(shop, roleId) ~= nil end

function Manage.hire(source, id, data)
    local shop, myRole = myShop(source, id, data, "staff")
    if not shop then return S.fail(myRole) end
    local target = S.trim(data.id)
    if target == "" then return S.fail(L("invalid_player")) end
    if tonumber(target) then target = tostring(tonumber(target)) end
    if S.employee(shop, target) or (shop.owner.kind == "player" and tostring(shop.owner.id) == target) then return S.fail(L("already_employee")) end
    if not validRole(shop, data.role) or rank(data.role) >= rank(myRole) then return S.fail(L("no_permission")) end
    if #shop.employees >= 30 then return S.fail(L("limit_reached")) end
    local name = Bridge.name(target)
    if not name then return S.fail(L("player_not_found")) end
    local commission = S.int(data.commission, 0, shop.purchasable.commissionMax or 0, 0)
    shop.employees[#shop.employees + 1] = { id = target, name = name, role = data.role, commission = commission, since = S.now() }
    S.touch(shop)
    S.log(shop.id, "staff", id, S.playerName(id), L("log_hire", name, target, data.role))
    local src = Bridge.getSource(target)
    if src then S.notify(src, "success", L("you_were_hired", shop.name)) end
    return S.ok()
end

function Manage.updateEmployee(source, id, data)
    local shop, myRole = myShop(source, id, data, "staff")
    if not shop then return S.fail(myRole) end
    local employee = S.employee(shop, tostring(data.id or ""))
    if not employee then return S.fail(L("invalid_player")) end
    if rank(employee.role) >= rank(myRole) and myRole ~= "owner" then return S.fail(L("no_permission")) end
    if data.role then
        if not validRole(shop, data.role) or (rank(data.role) >= rank(myRole) and myRole ~= "owner") then return S.fail(L("no_permission")) end
        employee.role = data.role
    end
    if data.commission ~= nil then employee.commission = S.int(data.commission, 0, shop.purchasable.commissionMax or 0, employee.commission or 0) end
    S.touch(shop)
    S.log(shop.id, "staff", id, S.playerName(id), L("log_staff_edit", employee.name, employee.role, employee.commission or 0))
    return S.ok()
end

function Manage.fire(source, id, data)
    local shop, myRole = myShop(source, id, data, "staff")
    if not shop then return S.fail(myRole) end
    local employee, index = S.employee(shop, tostring(data.id or ""))
    if not employee then return S.fail(L("invalid_player")) end
    if rank(employee.role) >= rank(myRole) and myRole ~= "owner" then return S.fail(L("no_permission")) end
    table.remove(shop.employees, index)
    local src = Bridge.getSource(employee.id)
    if src and S.Duty[src] and S.Duty[src].shop == shop.id then Shop.posClose(src) TriggerClientEvent("alfa_advanced_store:posClosed", src) end
    S.touch(shop)
    S.log(shop.id, "staff", id, S.playerName(id), L("log_fire", employee.name))
    return S.ok()
end

-- comissão: só quem está no caixa (cada um com a sua %) ou a equipe online (X% dividido igual). Só o Dono escolhe.
function Manage.setCommission(source, id, data)
    local shop, myRole = myShop(source, id, data)
    if not shop then return S.fail(myRole) end
    if myRole ~= "owner" then return S.fail(L("no_permission")) end
    local mode = data.mode == "team" and "team" or "cashier"
    local percent = S.int(data.percent, 0, shop.purchasable.commissionMax or 0, 0)
    shop.commission = { mode = mode, percent = percent }
    S.touch(shop)
    S.log(shop.id, "staff", id, S.playerName(id), L(mode == "team" and "log_commission_team" or "log_commission_cashier", percent))
    return S.ok()
end

-- só o Dono muda o que cada cargo pode fazer (o cargo Dono não muda)
function Manage.saveRoles(source, id, data)
    local shop, myRole = myShop(source, id, data)
    if not shop then return S.fail(myRole) end
    if myRole ~= "owner" then return S.fail(L("no_permission")) end
    for _, input in ipairs(type(data.roles) == "table" and data.roles or {}) do
        local role = S.roleDef(shop, input.id)
        if role and role.id ~= "owner" and type(input.perms) == "table" then
            for _, perm in ipairs(S.PERMS) do role.perms[perm] = input.perms[perm] == true end
            role.discount = S.int(input.discount, 0, 100, role.discount or 0)
        end
    end
    S.touch(shop)
    S.log(shop.id, "staff", id, S.playerName(id), L("log_roles"))
    return S.ok()
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- COFRE E DEVOLUÇÃO
-----------------------------------------------------------------------------------------------------------------------------------------
function Manage.vault(source, id, data)
    local shop, myRole = myShop(source, id, data)
    if not shop then return S.fail(myRole) end
    local amount = S.int(data.amount, 1, 1000000000, 0)
    if amount <= 0 then return S.fail(L("invalid_amount")) end
    if data.action == "withdraw" then
        if not S.can(shop, id, source, "withdraw") then return S.fail(L("no_permission")) end
        if (shop.vault or 0) < amount then return S.fail(L("vault_low", S.money(amount))) end
        shop.vault = shop.vault - amount
        Bridge.pay(id, source, amount, "bank")
        S.log(shop.id, "vault", id, S.playerName(id), L("log_withdraw", S.money(amount)))
    else
        if rank(myRole) < 3 then return S.fail(L("no_permission")) end
        if not Bridge.charge(id, source, "bank", amount) then return S.fail(L("no_money")) end
        shop.vault = (shop.vault or 0) + amount
        S.log(shop.id, "vault", id, S.playerName(id), L("log_deposit", S.money(amount)))
    end
    S.touch(shop)
    return S.ok({ vault = shop.vault })
end

function Manage.giveBack(source, id, data)
    local shop, myRole = myShop(source, id, data)
    if not shop then return S.fail(myRole) end
    if myRole ~= "owner" then return S.fail(L("no_permission")) end
    local refund = math.floor((shop.owner.paid or shop.purchasable.price) * (shop.purchasable.refund or 0) / 100) + (shop.vault or 0)
    Bridge.pay(id, source, refund, "bank")
    S.log(shop.id, "owner", id, S.playerName(id), L("log_giveback", S.money(refund)))
    Manage.toCity(shop)
    return S.ok({ refund = refund })
end

-- loja volta para a cidade (devolução, abandono, staff)
function Manage.toCity(shop)
    for src, duty in pairs(S.Duty) do
        if duty.shop == shop.id then Shop.posClose(src) TriggerClientEvent("alfa_advanced_store:posClosed", src) end
    end
    shop.owner = { kind = "city" }
    shop.vault = 0
    shop.employees = {}
    shop.roles = S.defaultRoles()
    shop.orders = {}
    shop.emptySince = nil
    for _, product in ipairs(shop.products) do product.price = product.basePrice or product.price product.promo = nil end
    S.saveShop(shop)
    TriggerEvent("alfa_advanced_store:ownerChanged", { shop = shop.id, owner = shop.owner })
end

-- histórico de vendas e do cofre (aba Financeiro)
function Manage.finance(source, id, data)
    local shop, myRole = myShop(source, id, data)
    if not shop then return S.fail(myRole) end
    if rank(myRole) < 3 then return S.fail(L("no_permission")) end
    local logs = MySQL.query.await("SELECT `kind`, `author`, `text`, `at` FROM `alfa_advanced_store_logs` WHERE `shop_id` = ? AND `kind` IN ('vault','order','owner','robbery','staff','price') ORDER BY `id` DESC LIMIT 60", { shop.id }) or {}
    local sales = MySQL.query.await("SELECT `tx`, `name`, `cashier`, `method`, `total`, `items`, `at` FROM `alfa_advanced_store_sales` WHERE `shop_id` = ? ORDER BY `id` DESC LIMIT 60", { shop.id }) or {}
    for _, sale in ipairs(sales) do sale.items = S.list(S.decode(sale.items, {})) end
    return S.ok({ logs = S.list(logs), sales = S.list(sales), vault = shop.vault or 0 })
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- ROTINAS: pedidos automáticos chegando, reposição das lojas da cidade e lojas abandonadas
-----------------------------------------------------------------------------------------------------------------------------------------
function Manage.deliver(shop, order)
    for _, line in ipairs(order.lines) do
        local product = S.product(shop, line.item)
        if product and product.max > 0 then product.stock = math.min(product.max, product.stock + line.amount) end
    end
    for index, o in ipairs(shop.orders) do
        if o.id == order.id then table.remove(shop.orders, index) break end
    end
    Shop.updateEmpty(shop)
    S.touch(shop)
    S.log(shop.id, "order", order.driver, order.driverName or "-", L("log_delivered", order.id, order.units))
    TriggerEvent("alfa_advanced_store:restocked", { shop = shop.id, order = order.id, lines = order.lines, mode = order.mode })
end

CreateThread(function()
    while true do
        Wait(30000)
        if S.Ready then
            local now = S.now()
            for _, shop in pairs(S.Shops) do
                -- pedidos automáticos
                for i = #shop.orders, 1, -1 do
                    local order = shop.orders[i]
                    if order and order.status == "transit" and order.eta and order.eta <= now then Manage.deliver(shop, order) end
                end
                -- loja da cidade repõe sozinha
                if S.isCity(shop) and shop.restock.cityRestock then
                    shop.lastCityRestock = shop.lastCityRestock or now
                    if now - shop.lastCityRestock >= shop.restock.autoMinutes * 60 then
                        shop.lastCityRestock = now
                        local changed = false
                        for _, product in ipairs(shop.products) do
                            if product.max > 0 and product.stock < product.max then product.stock = product.max changed = true end
                        end
                        if changed then Shop.updateEmpty(shop) S.touch(shop) end
                    end
                end
                -- abandono
                if not S.isCity(shop) then
                    local p = shop.purchasable
                    local empty = p.lostAfterDays > 0 and shop.emptySince and now - shop.emptySince > p.lostAfterDays * DAY
                    local idle = p.inactiveDays > 0 and shop.lastActive and now - shop.lastActive > p.inactiveDays * DAY
                    if empty or idle then
                        S.log(shop.id, "owner", nil, "-", L(empty and "log_lost_empty" or "log_lost_idle", shop.owner.name or "-"))
                        Manage.toCity(shop)
                    end
                end
            end
        end
    end
end)
