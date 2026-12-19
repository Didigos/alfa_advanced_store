-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · compra do cliente, caixa (PDV) e compra da loja
-----------------------------------------------------------------------------------------------------------------------------------------
Shop = {}

local NEAR = 8.0      -- distância máxima do ponto para abrir a loja / o caixa (confere no servidor)

local function location(shop, locationId)
    for _, loc in ipairs(shop.locations or {}) do
        if loc.id == locationId then return loc end
    end
end

local function nearLocation(source, loc)
    local me = S.coordsOf(source)
    if not me then return true end
    if loc.npc and S.dist(me, loc.npc) <= NEAR then return true end
    for _, point in ipairs(loc.registers or {}) do
        if S.dist(me, point) <= NEAR then return true end
    end
    return false
end

-- funcionário no caixa desta registradora
function Shop.cashierAt(shopId, locationId, register)
    for source, duty in pairs(S.Duty) do
        if duty.shop == shopId and duty.location == locationId and duty.register == register then return source, duty end
    end
end

-- fila de uma registradora
function Shop.queueAt(shopId, locationId, register)
    local list = {}
    for _, entry in ipairs(S.Queue[shopId] or {}) do
        if entry.location == locationId and entry.register == register then list[#list + 1] = entry end
    end
    return list
end

-- cliente no atendente (sem registradora escolhida): a registradora com alguém no caixa e a menor fila
function Shop.bestRegister(shop, loc)
    local best, size
    for index in ipairs(loc.registers or {}) do
        if Shop.cashierAt(shop.id, loc.id, index) then
            local n = #Shop.queueAt(shop.id, loc.id, index)
            if not size or n < size then best, size = index, n end
        end
    end
    return best
end

local function removeFromQueue(source)
    for shopId, list in pairs(S.Queue) do
        for index = #list, 1, -1 do
            if list[index].source == source then
                local entry = table.remove(list, index)
                return shopId, entry
            end
        end
    end
end

-- manda a fila para o caixa deste local
function Shop.pushQueue(shopId, locationId, register)
    local cashier = Shop.cashierAt(shopId, locationId, register)
    if not cashier then return end
    local list = {}
    for _, entry in ipairs(Shop.queueAt(shopId, locationId, register)) do
        list[#list + 1] = { source = entry.source, name = entry.name, id = entry.id, lines = entry.lines, total = entry.total, at = entry.at, method = entry.method }
    end
    TriggerClientEvent("alfa_advanced_store:queue", cashier, S.list(list))
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- O QUE A TELA DA LOJA MOSTRA
-----------------------------------------------------------------------------------------------------------------------------------------
local function productView(shop, product)
    local entry = Bridge.catalog()[product.item] or {}
    local promo = S.promoActive(product)
    return {
        item = product.item, label = entry.name or product.item, image = product.image or entry.image, fallback = product.image and entry.image or entry.fallback, weight = entry.weight or 0,
        dept = product.dept, price = S.priceOf(product), oldPrice = promo and product.price or nil, promo = promo and product.promo.percent or nil,
        stock = product.max > 0 and product.stock or -1, sell = product.sell or 0,
    }
end

function Shop.view(shop, source, id, locationId, register)
    local products = {}
    for _, product in ipairs(shop.products) do
        if S.groupAllowed(product.groups, id, source) then products[#products + 1] = productView(shop, product) end
    end
    local loc = location(shop, locationId)
    if not S.register(loc, register) then register = loc and Shop.bestRegister(shop, loc) or nil end
    local cashierSource = register and Shop.cashierAt(shop.id, locationId, register)
    local role = S.roleOf(shop, id, source)
    local roleDef = role and S.roleDef(shop, role)
    local purchase
    if shop.purchasable.enabled and S.isCity(shop) then
        local orgs = shop.purchasable.orgAllowed and Bridge.ownedOrgs(id, source) or {}
        purchase = { price = shop.purchasable.price, orgs = S.list(orgs) }
    end
    local last = MySQL.scalar.await("SELECT `items` FROM `alfa_advanced_store_sales` WHERE `shop_id` = ? AND `passport` = ? ORDER BY `id` DESC LIMIT 1", { shop.id, tostring(id) })
    local owner = shop.owner or {}
    return {
        id = shop.id, location = locationId, register = register, name = shop.name, model = shop.model,
        ownerName = owner.kind == "player" and owner.name or owner.kind == "org" and owner.name or nil,
        departments = shop.departments, products = S.list(products), payments = shop.payments,
        cashier = cashierSource and { name = S.Duty[cashierSource].name } or nil,
        queue = register and #Shop.queueAt(shop.id, locationId, register) or 0,
        selfCheckout = Shop.selfAllowed(shop, locationId, register),
        purchase = purchase,
        role = roleDef and roleDef.label or nil,
        buysItems = (function() for _, p in ipairs(shop.products) do if (p.sell or 0) > 0 then return true end end return false end)(),
        lastPurchase = S.list(S.decode(last, {})),
        balance = { cash = Bridge.balance(id, source, "cash"), bank = Bridge.balance(id, source, "bank") },
    }
end

-- pode pagar sozinho? (sem caixa em serviço, fila grande ou PDV desligado)
function Shop.selfAllowed(shop, locationId, register)
    if not shop.pos.enabled then return true end
    if not register or not Shop.cashierAt(shop.id, locationId, register) then return shop.pos.selfCheckout end
    return #Shop.queueAt(shop.id, locationId, register) >= shop.pos.queueLimit and shop.pos.selfCheckout
end

function Shop.open(source, id, data)
    local shop = S.Shops[tonumber(data.shopId) or -1]
    if not shop or not shop.active then return S.fail(L("shop_not_found")) end
    local loc = location(shop, tonumber(data.location))
    if not loc then return S.fail(L("shop_not_found")) end
    if not nearLocation(source, loc) then return S.fail(L("too_far")) end
    if not S.isOpen(shop) then return S.fail(L("shop_closed", shop.hours.open, shop.hours.close)) end
    if not S.groupAllowed(shop.groups, id, source) then return S.fail(L("shop_restricted")) end
    return S.ok({ shop = Shop.view(shop, source, id, loc.id, tonumber(data.register)) })
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- CARRINHO
-----------------------------------------------------------------------------------------------------------------------------------------
-- confere o carrinho: { { item, amount } } -> linhas com preço, total
local function priceCart(shop, source, id, lines)
    local out, total, seen = {}, 0, {}
    if type(lines) ~= "table" then return nil, L("cart_empty") end
    for _, line in ipairs(lines) do
        local item = type(line) == "table" and tostring(line.item or "")
        local amount = S.int(type(line) == "table" and line.amount, 1, 1000, 0)
        local product = item and S.product(shop, item)
        if product and amount > 0 and not seen[item] and S.groupAllowed(product.groups, id, source) then
            seen[item] = true
            if product.max > 0 and product.stock < amount then return nil, L("no_stock", Bridge.itemLabel(item)) end
            local price = S.priceOf(product)
            out[#out + 1] = { item = item, label = Bridge.itemLabel(item), amount = amount, price = price, total = price * amount }
            total = total + price * amount
        end
    end
    if #out == 0 then return nil, L("cart_empty") end
    return out, total
end

local function paymentAllowed(shop, method)
    return (method == "cash" or method == "bank" or method == "card") and shop.payments[method] == true
end

local function allEmpty(shop)
    local any = false
    for _, product in ipairs(shop.products) do
        if product.max > 0 then
            any = true
            if product.stock > 0 then return false end
        end
    end
    return any
end

function Shop.updateEmpty(shop)
    if allEmpty(shop) then
        shop.emptySince = shop.emptySince or S.now()
    else
        shop.emptySince = nil
    end
end

-- funcionários online que recebem a comissão da equipe
function Shop.onlineTeam(shop)
    local radius = shop.purchasable.teamRadius or 0
    local team = {}
    for _, employee in ipairs(shop.employees or {}) do
        local src = Bridge.getSource(employee.id)
        if src then
            local near = radius <= 0
            if not near then
                local me = S.coordsOf(src)
                for _, loc in ipairs(shop.locations) do
                    if me and S.dist(me, S.anchor(loc)) <= radius then near = true break end
                end
            end
            if near then team[#team + 1] = { id = employee.id, source = src, name = employee.name } end
        end
    end
    return team
end

-- paga, entrega, baixa estoque, divide o dinheiro. cashier = { source, id, name, role } ou nil
function Shop.finalize(shop, source, id, lines, method, discount, cashier)
    local list, total = priceCart(shop, source, id, lines)
    if not list then return S.fail(total) end
    discount = S.int(discount, 0, 100, 0)
    local final = math.max(0, math.floor(total * (100 - discount) / 100 + 0.5))

    for _, hook in ipairs(Api.hooks.beforeBuy) do
        local ok, allowed, message = pcall(hook, { source = source, id = id, shop = shop.id, lines = list, total = final, method = method })
        if ok and allowed == false then return S.fail(message or L("blocked")) end
    end

    if method == "card" and not Bridge.hasCard(id, source) then return S.fail(L("no_card")) end
    if Bridge.balance(id, source, method == "cash" and "cash" or "bank") < final then return S.fail(L("no_money")) end
    local carry = {}
    for _, line in ipairs(list) do carry[#carry + 1] = { item = line.item, amount = line.amount } end
    if not Bridge.canCarry(id, source, carry) then return S.fail(L("no_space")) end
    if not Bridge.charge(id, source, method, final) then return S.fail(L("no_money")) end

    local delivered, refund = {}, 0
    for _, line in ipairs(list) do
        local product = S.product(shop, line.item)
        if Bridge.giveItem(id, source, line.item, line.amount) then
            if product and product.max > 0 then product.stock = math.max(0, product.stock - line.amount) end
            delivered[#delivered + 1] = { item = line.item, label = line.label, amount = line.amount, price = line.price }
        else
            refund = refund + math.floor(line.total * (100 - discount) / 100 + 0.5)
        end
    end
    if refund > 0 then Bridge.pay(id, source, refund, method == "cash" and "cash" or "bank") end
    final = final - refund
    if #delivered == 0 then return S.fail(L("no_space")) end

    -- dinheiro: loja da cidade some (sumidouro); loja de jogador vai para o cofre, menos imposto e comissão
    local tax, commission = 0, 0
    local payouts = {}   -- { { id, source, amount } }
    if not S.isCity(shop) then
        tax = math.floor(final * (shop.purchasable.tax or 0) / 100)
        local mode = shop.commission and shop.commission.mode or "cashier"
        if mode == "team" then
            -- equipe online: X% da venda dividido igual entre os funcionários online (perto da loja, se a staff ligou o raio)
            local percent = math.min(shop.commission.percent or 0, shop.purchasable.commissionMax or 0)
            local team = Shop.onlineTeam(shop)
            local pool = math.floor(final * percent / 100)
            if pool > 0 and #team > 0 then
                local each = math.floor(pool / #team)
                for _, member in ipairs(team) do
                    if each > 0 then payouts[#payouts + 1] = { id = member.id, source = member.source, amount = each } end
                end
            end
        elseif cashier then
            local employee = S.employee(shop, cashier.id)
            local percent = math.min(employee and employee.commission or 0, shop.purchasable.commissionMax or 0)
            local amount = math.floor(final * percent / 100)
            if amount > 0 then payouts[1] = { id = cashier.id, source = cashier.source, amount = amount } end
        end
        for _, payout in ipairs(payouts) do commission = commission + payout.amount end
        shop.vault = (shop.vault or 0) + final - tax - commission
        if tax > 0 then pcall(Config.PayTax, tax, { id = shop.id, name = shop.name }) end
        for _, payout in ipairs(payouts) do
            Bridge.pay(payout.id, payout.source, payout.amount, "bank")
            local employee = S.employee(shop, payout.id)
            if employee then employee.earned = (employee.earned or 0) + payout.amount end
        end
    end
    Shop.updateEmpty(shop)
    S.touch(shop)

    local tx = S.txId("ST")
    local buyerName = S.playerName(id)
    MySQL.insert("INSERT INTO `alfa_advanced_store_sales` (`shop_id`, `tx`, `passport`, `name`, `cashier`, `method`, `total`, `items`, `at`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
        { shop.id, tx, tostring(id), buyerName, cashier and cashier.name or nil, method, final, json.encode(delivered), S.now() })
    if cashier then
        local duty = S.Duty[cashier.source]
        if duty then
            duty.sales = (duty.sales or 0) + 1
            duty.total = (duty.total or 0) + final
            for _, payout in ipairs(payouts) do
                if tostring(payout.id) == tostring(cashier.id) then duty.commission = (duty.commission or 0) + payout.amount end
            end
        end
    end
    local event = { tx = tx, shop = shop.id, shopName = shop.name, source = source, id = id, items = delivered, total = final, method = method, discount = discount, cashier = cashier and cashier.id or nil, tax = tax, commission = commission }
    TriggerEvent("alfa_advanced_store:purchase", event)
    return S.ok({ tx = tx, total = final, items = S.list(delivered), discount = discount, balance = { cash = Bridge.balance(id, source, "cash"), bank = Bridge.balance(id, source, "bank") } })
end

-- cliente: pagar sozinho ou ir para a fila do caixa
function Shop.checkout(source, id, data)
    local shop = S.Shops[tonumber(data.shopId) or -1]
    if not shop or not shop.active then return S.fail(L("shop_not_found")) end
    local loc = location(shop, tonumber(data.location))
    if not loc or not nearLocation(source, loc) then return S.fail(L("too_far")) end
    if not S.isOpen(shop) then return S.fail(L("shop_closed", shop.hours.open, shop.hours.close)) end
    local method = tostring(data.method or "")
    if not paymentAllowed(shop, method) then return S.fail(L("payment_not_allowed")) end
    removeFromQueue(source)

    if data.mode == "cashier" then
        local register = S.register(loc, data.register) and tonumber(data.register) or Shop.bestRegister(shop, loc)
        local cashier = register and Shop.cashierAt(shop.id, loc.id, register)
        if not cashier then return S.fail(L("no_cashier")) end
        local list, total = priceCart(shop, source, id, data.lines)
        if not list then return S.fail(total) end
        S.Queue[shop.id] = S.Queue[shop.id] or {}
        table.insert(S.Queue[shop.id], { source = source, id = id, name = S.playerName(id), location = loc.id, register = register, lines = list, total = total, method = method, at = S.now() })
        Shop.pushQueue(shop.id, loc.id, register)
        S.notify(cashier, "info", L("new_customer", S.playerName(id)))
        return S.ok({ queued = true, position = #Shop.queueAt(shop.id, loc.id, register) })
    end

    local register = S.register(loc, data.register) and tonumber(data.register) or Shop.bestRegister(shop, loc)
    if not Shop.selfAllowed(shop, loc.id, register) then return S.fail(L("use_cashier")) end
    local result = Shop.finalize(shop, source, id, data.lines, method, 0, nil)
    if result.success then S.log(shop.id, "sale", id, S.playerName(id), L("log_sale", result.tx, S.money(result.total))) end
    return result
end

function Shop.leaveQueue(source)
    local shopId, entry = removeFromQueue(source)
    if shopId and entry then Shop.pushQueue(shopId, entry.location, entry.register) end
    S.Pending[source] = nil
    return S.ok()
end

-- cliente vende para a loja (penhores, sucata, pesca)
function Shop.sell(source, id, data)
    local shop = S.Shops[tonumber(data.shopId) or -1]
    if not shop or not shop.active then return S.fail(L("shop_not_found")) end
    local loc = location(shop, tonumber(data.location))
    if not loc or not nearLocation(source, loc) then return S.fail(L("too_far")) end
    local product = S.product(shop, tostring(data.item or ""))
    local amount = S.int(data.amount, 1, 1000, 0)
    if not product or (product.sell or 0) <= 0 or amount <= 0 then return S.fail(L("not_buying")) end
    if product.max > 0 then amount = math.min(amount, product.max - product.stock) end
    if amount <= 0 then return S.fail(L("shop_full")) end
    local value = product.sell * amount
    if not S.isCity(shop) and (shop.vault or 0) < value then return S.fail(L("shop_no_money")) end
    if Bridge.itemCount(id, source, product.item) < amount then return S.fail(L("no_item")) end
    if not Bridge.removeItem(id, source, product.item, amount) then return S.fail(L("no_item")) end
    if not S.isCity(shop) then shop.vault = shop.vault - value end
    if product.max > 0 then product.stock = product.stock + amount end
    Bridge.pay(id, source, value, "cash")
    Shop.updateEmpty(shop)
    S.touch(shop)
    S.log(shop.id, "buyback", id, S.playerName(id), L("log_buyback", amount, Bridge.itemLabel(product.item), S.money(value)))
    TriggerEvent("alfa_advanced_store:sold", { shop = shop.id, source = source, id = id, item = product.item, amount = amount, value = value })
    return S.ok({ value = value, balance = { cash = Bridge.balance(id, source, "cash"), bank = Bridge.balance(id, source, "bank") } })
end

-- comprar a loja (para si ou para a organização)
function Shop.buyShop(source, id, data)
    local shop = S.Shops[tonumber(data.shopId) or -1]
    if not shop or not shop.active or not shop.purchasable.enabled or not S.isCity(shop) then return S.fail(L("not_for_sale")) end
    local asOrg = type(data.org) == "string" and data.org ~= "" and data.org or nil
    local owner
    if asOrg then
        if not shop.purchasable.orgAllowed then return S.fail(L("org_not_allowed")) end
        if Bridge.orgRole(id, source, asOrg) ~= "owner" then return S.fail(L("no_permission")) end
        local count = 0
        for _, other in pairs(S.Shops) do
            if other.owner and other.owner.kind == "org" and other.owner.group == asOrg then count = count + 1 end
        end
        if count >= (S.Settings.maxShopsPerOrg or 3) then return S.fail(L("limit_reached")) end
        owner = { kind = "org", group = asOrg, name = Bridge.groupLabel(asOrg), since = S.now(), buyer = tostring(id), paid = shop.purchasable.price }
    else
        local count = 0
        for _, other in pairs(S.Shops) do
            if other.owner and other.owner.kind == "player" and tostring(other.owner.id) == tostring(id) then count = count + 1 end
        end
        if count >= (S.Settings.maxShopsPerPlayer or 2) then return S.fail(L("limit_reached")) end
        owner = { kind = "player", id = tostring(id), name = S.playerName(id), since = S.now(), paid = shop.purchasable.price }
    end
    if not Bridge.charge(id, source, "bank", shop.purchasable.price) then return S.fail(L("no_money")) end
    shop.owner = owner
    shop.vault = 0
    shop.employees = {}
    shop.roles = S.defaultRoles()
    shop.lastActive = S.now()
    -- produtos voltam ao preço base e a loja começa com o estoque que tinha
    for _, product in ipairs(shop.products) do product.price = product.basePrice or product.price product.promo = nil end
    S.saveShop(shop)
    S.log(shop.id, "owner", id, S.playerName(id), L("log_bought", owner.name, S.money(shop.purchasable.price)))
    TriggerEvent("alfa_advanced_store:ownerChanged", { shop = shop.id, owner = owner })
    return S.ok({ owner = owner.name })
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- CAIXA (PDV)
-----------------------------------------------------------------------------------------------------------------------------------------
local function dutyView(source)
    local duty = S.Duty[source]
    local shop = duty and S.Shops[duty.shop]
    if not shop then return nil end
    local role = S.roleDef(shop, S.roleOf(shop, duty.id, source) or "")
    local employee = S.employee(shop, duty.id)
    local list = {}
    for _, entry in ipairs(Shop.queueAt(shop.id, duty.location, duty.register)) do
        list[#list + 1] = { source = entry.source, name = entry.name, id = entry.id, lines = entry.lines, total = entry.total, at = entry.at, method = entry.method }
    end
    return {
        shopId = shop.id, location = duty.location, register = duty.register, shopName = shop.name, name = duty.name, role = role and role.label or "-",
        maxDiscount = role and role.discount or 0, payments = shop.payments,
        commission = math.min(employee and employee.commission or 0, shop.purchasable.commissionMax or 0),
        commissionMode = shop.commission and shop.commission.mode or "cashier",
        city = S.isCity(shop),
        stats = { sales = duty.sales or 0, total = duty.total or 0, commission = duty.commission or 0 },
        queue = S.list(list),
    }
end

function Shop.posOpen(source, id, data)
    local shop = S.Shops[tonumber(data.shopId) or -1]
    if not shop or not shop.active or not shop.pos.enabled then return S.fail(L("shop_not_found")) end
    local loc = location(shop, tonumber(data.location))
    local register = tonumber(data.register)
    local point = S.register(loc, register)
    if not point then return S.fail(L("shop_not_found")) end
    local me = S.coordsOf(source)
    if me and S.dist(me, point) > NEAR then return S.fail(L("too_far")) end
    if not S.can(shop, id, source, "sell") then return S.fail(L("no_permission")) end
    local other = Shop.cashierAt(shop.id, loc.id, register)
    if other and other ~= source then return S.fail(L("cashier_taken", S.Duty[other].name)) end
    local current = S.Duty[source]
    if current and (current.shop ~= shop.id or current.location ~= loc.id or current.register ~= register) then Shop.posClose(source) current = nil end
    S.Duty[source] = current or { shop = shop.id, location = loc.id, register = register, id = id, name = S.playerName(id), since = S.now() }
    shop.lastActive = S.now()
    return S.ok({ pos = dutyView(source) })
end

function Shop.posClose(source)
    local duty = S.Duty[source]
    if not duty then return S.ok() end
    S.Duty[source] = nil
    for _, entry in ipairs(Shop.queueAt(duty.shop, duty.location, duty.register)) do S.notify(entry.source, "info", L("cashier_left")) end
    return S.ok()
end

function Shop.posCharge(source, id, data)
    local duty = S.Duty[source]
    local shop = duty and S.Shops[duty.shop]
    if not shop then return S.fail(L("not_on_duty")) end
    local target = tonumber(data.customer)
    local entry
    for _, e in ipairs(Shop.queueAt(shop.id, duty.location, duty.register)) do
        if e.source == target then entry = e end
    end
    if not entry then return S.fail(L("customer_gone")) end
    local role = S.roleDef(shop, S.roleOf(shop, id, source) or "")
    local discount = S.int(data.discount, 0, 100, 0)
    if not role or discount > (role.discount or 0) then return S.fail(L("discount_too_high")) end
    local method = tostring(data.method or entry.method)
    if not paymentAllowed(shop, method) then return S.fail(L("payment_not_allowed")) end
    local lines = type(data.lines) == "table" and data.lines or entry.lines
    local list, total = priceCart(shop, entry.source, entry.id, lines)
    if not list then return S.fail(total) end
    local final = math.max(0, math.floor(total * (100 - discount) / 100 + 0.5))
    S.Pending[entry.source] = { shop = shop.id, cashier = source, lines = list, method = method, discount = discount, total = final, at = S.now() }
    TriggerClientEvent("alfa_advanced_store:paymentRequest", entry.source, {
        shopName = shop.name, cashier = duty.name, lines = S.list(list), subtotal = total, discount = discount, total = final, method = method,
    })
    return S.ok({ waiting = true })
end

function Shop.paymentRespond(source, id, data)
    local pending = S.Pending[source]
    S.Pending[source] = nil
    if not pending then return S.fail(L("no_payment")) end
    local shop = S.Shops[pending.shop]
    local duty = S.Duty[pending.cashier]
    if not shop or not duty then return S.fail(L("cashier_left")) end
    if data.accept ~= true then
        S.notify(pending.cashier, "warning", L("customer_refused", S.playerName(id)))
        return S.ok({ refused = true })
    end
    local cashier = { source = pending.cashier, id = duty.id, name = duty.name }
    local result = Shop.finalize(shop, source, id, pending.lines, pending.method, pending.discount, cashier)
    if result.success then
        removeFromQueue(source)
        S.log(shop.id, "sale", id, S.playerName(id), L("log_sale_cashier", result.tx, S.money(result.total), duty.name))
        S.notify(pending.cashier, "success", L("charged", S.money(result.total)))
        TriggerClientEvent("alfa_advanced_store:posUpdate", pending.cashier, dutyView(pending.cashier))
    else
        S.notify(pending.cashier, "error", result.message or L("server_error"))
    end
    return result
end

-- o caixa manda o cliente pagar sozinho
function Shop.posRelease(source, id, data)
    local duty = S.Duty[source]
    if not duty then return S.fail(L("not_on_duty")) end
    local target = tonumber(data.customer)
    local shopId, entry = removeFromQueue(target)
    if entry then S.notify(target, "info", L("go_self_checkout")) end
    return S.ok({ pos = dutyView(source) })
end

function Shop.posData(source)
    return S.ok({ pos = dutyView(source) })
end

-- quem largou o caixa: sai de serviço; quem saiu do servidor: sai da fila
CreateThread(function()
    while true do
        Wait(5000)
        for source, duty in pairs(S.Duty) do
            local shop = S.Shops[duty.shop]
            local loc = shop and location(shop, duty.location)
            local me = S.coordsOf(source)
            if not loc or (me and S.dist(me, S.register(loc, duty.register) or S.anchor(loc)) > 15.0) then
                Shop.posClose(source)
                S.notify(source, "info", L("left_register"))
                TriggerClientEvent("alfa_advanced_store:posClosed", source)
            end
        end
        for shopId, list in pairs(S.Queue) do
            for index = #list, 1, -1 do
                local entry = list[index]
                local shop = S.Shops[shopId]
                local loc = shop and location(shop, entry.location)
                local me = S.coordsOf(entry.source)
                if not loc or not me or S.dist(me, S.register(loc, entry.register) or S.anchor(loc)) > 25.0 or S.now() - entry.at > 600 then
                    table.remove(list, index)
                    Shop.pushQueue(shopId, entry.location, entry.register)
                end
            end
        end
    end
end)

function Shop.dropped(source)
    Shop.posClose(source)
    Shop.leaveQueue(source)
end
